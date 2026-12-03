extends Spatial

const Volume = preload("res://scripts/voxel/volume.gd")
const Greedy = preload("res://scripts/meshing/greedy.gd")
const Library = preload("res://scripts/voxel/library.gd")
const CLIPS = ["Ожидание","Ходьба","Бег","Прыжок","Атака","Урон","Победа"]
var joints = {}
var clips = {}
var surface = SpatialMaterial.new()

func vector(values, fallback = Vector3.ZERO):
	if typeof(values) != TYPE_ARRAY or values.size() != 3:
		return fallback
	return Vector3(float(values[0]),float(values[1]),float(values[2]))

func build(data,palette):
	surface.vertex_color_use_as_albedo = true
	surface.roughness = 1.0
	var rows = data.get("hero",[])
	var part_data = data.get("hero_parts",[])
	var setup = {}
	for part in part_data:
		if typeof(part) != TYPE_DICTIONARY or typeof(part.get("name")) != TYPE_STRING:
			continue
		var pivot = vector(part.get("pivot"))
		setup[part.name] = {"pivot":pivot,"volume":Volume.new()}
		setup[part.name].volume.limit = 128
	setup["Тело"] = {"pivot":Vector3.ZERO,"volume":Volume.new()}
	setup["Тело"].volume.limit = 128
	var default_model = rows.empty()
	if default_model:
		rows = []
		var sample = Library.new().model(0)
		setup["Шаг левая"] = {"pivot":Vector3(1,2,2),"volume":Volume.new()}
		setup["Шаг правая"] = {"pivot":Vector3(3,2,2),"volume":Volume.new()}
		setup["Голова"] = {"pivot":Vector3(2.5,5,2.5),"volume":Volume.new()}
		for cell in sample:
			rows.append([int(cell.x),int(cell.y),int(cell.z),sample[cell]])
	var owners = {}
	for part in part_data:
		if typeof(part) == TYPE_DICTIONARY and setup.has(part.get("name","")):
			for coords in part.get("cells",[]):
				owners[vector(coords)] = part.name
	var maximum = Vector3.ONE
	for item in rows:
		if typeof(item) != TYPE_ARRAY or item.size() != 4:
			continue
		var cell = Vector3(int(item[0]),int(item[1]),int(item[2]))
		var joint = owners.get(cell,"Тело")
		if default_model:
			if cell.y < 2:
				joint = "Шаг левая" if cell.x < 2 else "Шаг правая"
			elif cell.y > 4:
				joint = "Голова"
		setup[joint].volume.set_cell(cell,int(item[3]))
		maximum.x = max(maximum.x,cell.x+1)
		maximum.y = max(maximum.y,cell.y+1)
		maximum.z = max(maximum.z,cell.z+1)
	var ratio = min(0.82/max(maximum.x,maximum.z),1.52/maximum.y)
	scale = Vector3.ONE*ratio
	translation = Vector3(-maximum.x/2,0,-maximum.z/2)*ratio
	var mesher = Greedy.new()
	for name_key in setup:
		var data_part = setup[name_key]
		var joint = Spatial.new()
		joint.translation = data_part.pivot
		add_child(joint)
		joints[name_key] = {"node":joint,"pivot":data_part.pivot}
		for chunk in data_part.volume.chunks:
			var model = mesher.build(data_part.volume,chunk,palette)
			if model.quads == 0:
				continue
			var mesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,model.arrays)
			var instance = MeshInstance.new()
			instance.mesh = mesh
			instance.translation = -data_part.pivot
			instance.material_override = surface
			joint.add_child(instance)
	clips = data.get("animations",{})

func pose(action, time):
	var clip = clips.get(action,{})
	var tracks = clip.get("tracks",{}) if typeof(clip) == TYPE_DICTIONARY else {}
	var looped = clip.get("loop",true) if typeof(clip) == TYPE_DICTIONARY else true
	for name_key in joints:
		var joint = joints[name_key]
		var frames = tracks.get(name_key,[])
		joint.node.translation = joint.pivot
		joint.node.rotation_degrees = Vector3.ZERO
		joint.node.scale = Vector3.ONE
		if not frames.empty():
			apply_track(joint,frames,looped,time)
		elif name_key in ["Шаг левая","Шаг правая"] and action in ["Ходьба","Бег"]:
			var rotation = sin(time*(12 if action == "Бег" else 8))*31
			joint.node.rotation_degrees.x = rotation if name_key == "Шаг левая" else -rotation
		elif name_key == "Голова" and action == "Ожидание":
			joint.node.rotation_degrees.y = sin(time*1.6)*7

func apply_track(joint,frames,looped,time):
	var duration = 0.0
	for frame in frames:
		duration += clamp(frame.get("duration",0.5),0.05,30.0)
	var marker = fposmod(time,duration) if looped else min(time,duration)
	for i in range(frames.size()):
		var first = frames[i]
		var length = clamp(first.get("duration",0.5),0.05,30.0)
		if marker <= length or i == frames.size()-1:
			var second = frames[(i+1)%frames.size()] if looped else frames[min(i+1,frames.size()-1)]
			var weight = clamp(marker/length,0,1)
			match first.get("ease",0):
				1: weight = weight*weight*(3-2*weight)
				2: weight = 0
			joint.node.translation = joint.pivot+vector(first.get("p")).linear_interpolate(vector(second.get("p")),weight)
			joint.node.rotation_degrees = vector(first.get("r")).linear_interpolate(vector(second.get("r")),weight)
			joint.node.scale = vector(first.get("s"),Vector3.ONE).linear_interpolate(vector(second.get("s"),Vector3.ONE),weight)
			return
		marker -= length
