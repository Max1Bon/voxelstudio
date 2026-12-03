extends ViewportContainer

signal clicked(hit, point, erase)
signal moved(hit, point)
signal drag_finished
signal stroke(hit,point,erase)

const Orbit = preload("res://scripts/camera/orbit.gd")
const DDA = preload("res://scripts/raycasting/dda.gd")
const Greedy = preload("res://scripts/meshing/greedy.gd")
var orbit = Orbit.new()
var raycast = DDA.new()
var mesher = Greedy.new()
var volume
var palette
var view
var camera
var root
var light
var grid
var ghost
var face
var outline
var symmetry_grid
var voxel_material
var meshes = {}
var stats = {}
var mesh_ms = 0.0
var layer = -1
var render_mode = 0
var current_buttons = 0
var alternate = 0
var last_point = []
var continuous = true
var dragging = false
var playing = false

func _ready():
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	view = Viewport.new()
	view.usage = Viewport.USAGE_3D
	view.own_world = true
	view.render_target_update_mode = Viewport.UPDATE_ALWAYS
	add_child(view)
	root = Spatial.new()
	view.add_child(root)
	var world_environment = WorldEnvironment.new()
	var environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("192534")
	environment.ambient_light_color = Color("c2d4eb")
	environment.ambient_light_energy = 0.79
	world_environment.environment = environment
	root.add_child(world_environment)
	light = DirectionalLight.new()
	light.rotation_degrees = Vector3(-55,-27,0)
	light.light_energy = 0.72
	root.add_child(light)
	camera = Camera.new()
	camera.current = true
	camera.far = 260
	camera.fov = 46
	root.add_child(camera)
	voxel_material = SpatialMaterial.new()
	voxel_material.vertex_color_use_as_albedo = true
	voxel_material.roughness = 1.0
	grid = ImmediateGeometry.new()
	symmetry_grid = ImmediateGeometry.new()
	outline = ImmediateGeometry.new()
	for geometry in [grid,symmetry_grid,outline]:
		var color_material = SpatialMaterial.new()
		color_material.flags_unshaded = true
		color_material.vertex_color_use_as_albedo = true
		geometry.material_override = color_material
		root.add_child(geometry)
	ghost = marker(Vector3.ONE * 1.008, Color(0.22,0.83,0.66,0.29))
	face = marker(Vector3.ONE * 0.97, Color(0.42,0.73,1.0,0.35))
	reset_grid()

func marker(size, color):
	var node = MeshInstance.new()
	var cube = CubeMesh.new()
	cube.size = size
	node.mesh = cube
	var translucent = SpatialMaterial.new()
	translucent.flags_transparent = true
	translucent.flags_unshaded = true
	translucent.albedo_color = color
	node.material_override = translucent
	node.hide()
	root.add_child(node)
	return node

func line(geometry, a, b, color):
	geometry.set_color(color)
	geometry.add_vertex(a)
	geometry.add_vertex(b)

func frame_box(geometry, low, high, color):
	for y in [low.y, high.y]:
		line(geometry,Vector3(low.x,y,low.z),Vector3(high.x,y,low.z),color)
		line(geometry,Vector3(low.x,y,high.z),Vector3(high.x,y,high.z),color)
		line(geometry,Vector3(low.x,y,low.z),Vector3(low.x,y,high.z),color)
		line(geometry,Vector3(high.x,y,low.z),Vector3(high.x,y,high.z),color)
	for x in [low.x, high.x]:
		for z in [low.z, high.z]:
			line(geometry,Vector3(x,low.y,z),Vector3(x,high.y,z),color)

func reset_grid():
	if grid == null or volume == null:
		return
	grid.clear()
	grid.begin(Mesh.PRIMITIVE_LINES)
	var n = volume.limit
	var y = max(-0.02, layer - 0.02)
	for i in range(n + 1):
		var color = Color("42556c") if i % 4 == 0 else Color("304157")
		line(grid,Vector3(i,y,0),Vector3(i,y,n),color)
		line(grid,Vector3(0,y,i),Vector3(n,y,i),color)
	frame_box(grid,Vector3.ZERO,Vector3.ONE*n,Color("3a4b61"))
	line(grid,Vector3.ZERO,Vector3(n,0,0),Color("e88080"))
	line(grid,Vector3.ZERO,Vector3(0,n,0),Color("56c8a9"))
	line(grid,Vector3.ZERO,Vector3(0,0,n),Color("76aaff"))
	grid.end()

func show_symmetry(enabled, pivots):
	symmetry_grid.clear()
	if not true in enabled:
		return
	symmetry_grid.begin(Mesh.PRIMITIVE_LINES)
	var n = volume.limit
	for axis in range(3):
		if enabled[axis]:
			var low = Vector3.ZERO
			var high = Vector3.ONE*n
			low[axis] = pivots[axis]
			high[axis] = pivots[axis]
			frame_box(symmetry_grid,low,high,[Color("ef8888"),Color("53d6ab"),Color("80abff")][axis])
	symmetry_grid.end()

func show_bounds(a, b):
	outline.clear()
	if a.x < 0 or b.x < 0:
		return
	outline.begin(Mesh.PRIMITIVE_LINES)
	frame_box(outline,Vector3(min(a.x,b.x),min(a.y,b.y),min(a.z,b.z))-Vector3.ONE*0.02,Vector3(max(a.x,b.x),max(a.y,b.y),max(a.z,b.z))+Vector3.ONE*1.02,Color("56e5b7"))
	outline.end()

func focus_scene():
	var contents = volume.cells()
	var low = Vector3.ONE * volume.limit
	var high = Vector3.ZERO
	for cell in contents:
		for axis in range(3):
			low[axis] = min(low[axis],cell[axis])
			high[axis] = max(high[axis],cell[axis]+1)
	if contents.empty():
		orbit.center = Vector3(volume.limit/2,1,volume.limit/2)
		orbit.distance = volume.limit * 0.86
	else:
		orbit.center = (low + high) / 2.0
		orbit.distance = max(8,(high-low).length()*1.34)

func rebuild_all():
	for chunk in volume.chunks:
		volume.dirty[chunk] = true
	reset_grid()

func build_chunk(chunk):
	var start = OS.get_ticks_usec()
	if meshes.has(chunk):
		root.remove_child(meshes[chunk])
		meshes[chunk].queue_free()
		meshes.erase(chunk)
	stats.erase(chunk)
	if volume.chunks.has(chunk) and (layer < 0 or int(layer / 16) == int(chunk.y)):
		var data = mesher.build(volume,chunk,palette,render_mode != 2,layer)
		stats[chunk] = [data.faces,data.quads]
		if data.quads > 0:
			var model = MeshInstance.new()
			var mesh = ArrayMesh.new()
			if render_mode == 1:
				var points = data.arrays[Mesh.ARRAY_VERTEX]
				var lines = PoolVector3Array()
				var colors = PoolColorArray()
				for i in range(0,points.size(),6):
					for index in [0,1,1,2,2,5,5,0]:
						lines.append(points[i+index])
						colors.append(data.arrays[Mesh.ARRAY_COLOR][i])
				var arrays = []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = lines
				arrays[Mesh.ARRAY_COLOR] = colors
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
				var wire = voxel_material.duplicate()
				wire.flags_unshaded = true
				model.material_override = wire
			else:
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data.arrays)
				model.material_override = voxel_material
			model.mesh = mesh
			root.add_child(model)
			meshes[chunk] = model
	mesh_ms = (OS.get_ticks_usec()-start)/1000.0

func _process(delta):
	if volume == null:
		return
	if not playing:
		orbit.step(camera,delta)
	var started = OS.get_ticks_msec()
	for chunk in volume.dirty.keys():
		volume.dirty.erase(chunk)
		build_chunk(chunk)
		if OS.get_ticks_msec() - started >= 8:
			break

func hit_at(position):
	var origin = camera.project_ray_origin(position)
	var direction = camera.project_ray_normal(position)
	var hit = raycast.trace(volume,origin,direction,layer)
	var point = Vector3(-1,-1,-1)
	if not hit.empty():
		point = hit.adjacent if layer < 0 else hit.cell
	elif abs(direction.y) > 0.00001:
		var elevation = max(0,layer)
		var dist = (elevation-origin.y)/direction.y
		if dist > 0:
			point = (origin+direction*dist).floor()
			point.y = elevation
	return [hit,point]

func _gui_input(event):
	if volume == null or playing:
		return
	if event is InputEventMouseButton:
		grab_focus()
		if event.pressed and event.button_index in [BUTTON_WHEEL_UP,BUTTON_WHEEL_DOWN]:
			orbit.zoom(1 if event.button_index == BUTTON_WHEEL_UP else -1)
		elif event.button_index == BUTTON_LEFT and not event.pressed and dragging:
			dragging = false
			emit_signal("drag_finished")
		elif event.button_index == BUTTON_LEFT and event.pressed and alternate == 0:
			var info = hit_at(event.position)
			dragging = true
			last_point = info
			emit_signal("clicked",info[0],info[1],event.shift)
		accept_event()
	elif event is InputEventMouseMotion:
		current_buttons = event.button_mask
		if event.button_mask & BUTTON_MASK_RIGHT or (alternate == 1 and event.button_mask & BUTTON_MASK_LEFT):
			orbit.turn(event.relative)
		elif event.button_mask & BUTTON_MASK_MIDDLE or (alternate == 2 and event.button_mask & BUTTON_MASK_LEFT):
			orbit.pan(camera,event.relative)
		else:
			var info = hit_at(event.position)
			ghost.visible = volume.inside(info[1])
			ghost.translation = info[1] + Vector3.ONE*0.5
			face.visible = not info[0].empty()
			if face.visible:
				var normal = info[0].normal
				face.translation = info[0].cell + Vector3.ONE*0.5 + normal*0.503
				face.scale = Vector3.ONE - normal.abs()*0.99
			emit_signal("moved",info[0],info[1])
			if continuous and dragging and event.button_mask & BUTTON_MASK_LEFT and info != last_point:
				last_point = info
				emit_signal("stroke",info[0],info[1],event.shift)
		accept_event()

func _input(event):
	if dragging and event is InputEventMouseButton and event.button_index == BUTTON_LEFT and not event.pressed:
		dragging = false
		emit_signal("drag_finished")
