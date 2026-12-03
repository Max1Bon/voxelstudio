extends Node

const Arcade = preload("res://scripts/physics/arcade.gd")
const Rig = preload("res://scripts/animation/hero_rig.gd")
var rig
var clip_time = 0.0
var clip_name = ""
const Pathfinding = preload("res://scripts/npc/grid_path.gd")
const EventRules = preload("res://scripts/game/event_rules.gd")
var navigation = Pathfinding.new()
var rules = EventRules.new()
var remaining_paths = 0
var studio
var world
var player
var gameplay
var controller = Arcade.new()
var running = false
var camera_mode = 1
var position = Vector3.ZERO
var spawn = Vector3.ZERO
var heading = 0.0
var pitch = 0.3
var points = 0
var lives = 3
var keys = 0
var entries = []
var jump_ready = true
var camera_d = 6.5
var tick_time = 0.0

func start():
	if running:
		return
	world = studio.workspace
	camera_mode = int(clamp(studio.runtime_data.get("camera",1),0,2))
	controller.gravity = [22.0,7.0,42.0,0.0][int(clamp(studio.runtime_data.get("gravity",0),0,3))]
	controller.speed = clamp(studio.runtime_data.get("speed",5.0),1.0,12.0)
	controller.jump_height = clamp(studio.runtime_data.get("jump",1.25),0.2,5.0)
	controller.friction = clamp(studio.runtime_data.get("friction",27.0),0.0,80.0)
	controller.acceleration = clamp(studio.runtime_data.get("acceleration",22.0),1.0,80.0)
	controller.terminal = clamp(studio.runtime_data.get("terminal",35.0),4.0,75.0)
	controller.half_width = clamp(studio.runtime_data.get("half_width",0.29),0.15,0.85)
	controller.height = clamp(studio.runtime_data.get("height",1.55),0.5,2.8)
	camera_d = clamp(studio.runtime_data.get("camera_d",6.5),2.0,14.0)
	lives = int(clamp(studio.runtime_data.get("lives",3),1,10))
	keys = 0
	points = 0
	gameplay = Spatial.new()
	world.root.add_child(gameplay)
	player = Spatial.new()
	gameplay.add_child(player)
	make_player()
	var level_objects = studio.runtime_data.get("objects",[])
	var middle = studio.volume.limit/2
	spawn = Vector3(middle+0.5,studio.worlds.ground(studio.volume,middle,middle)+0.05,middle+0.5)
	for data in level_objects:
		if entries.size() >= 128:
			break
		if typeof(data) != TYPE_DICTIONARY or typeof(data.get("position")) != TYPE_ARRAY or data.position.size() != 3:
			continue
		var point = Vector3(float(data.position[0])+0.5,float(data.position[1]),float(data.position[2])+0.5)
		var kind = int(clamp(data.get("kind",0),0,7))
		if kind == 0:
			spawn = point+Vector3.UP*0.05
		else:
			var size = Vector3(0.55,0.65,0.55)
			if kind == 4:
				size = Vector3(0.9,1.8,0.9)
			elif kind in [1,6]:
				size = Vector3(0.9,0.15,0.9)
			var marker = make_box(gameplay,size,[Color.white,Color("38c9a0"),Color("f2b84b"),Color("76aaff"),Color("6847a7"),Color("ef6464"),Color("49bbff"),Color("da607d")][kind])
			marker.translation = point+Vector3.UP*size.y/2
			entries.append({"kind":kind,"node":marker,"point":point,"origin":point,"used":false,"state":"idle","path":[],"repath":0.0,"name":data.get("name","Объект"),"radius":clamp(data.get("radius",6.0),2.0,12.0),"behavior":int(data.get("behavior",0)),"handler":data.get("handler",""),"was_near":false})
	rebuild_obstacles()
	studio.mode_changed(true)
	heading = 0.0
	pitch = 0.3
	reset_position()
	world.playing = true
	running = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	var script_code = studio.preview_rules if not studio.preview_rules.empty() else String(studio.runtime_data.get("game_code",""))
	studio.preview_rules = ""
	tick_time = 0.0
	if rules.init(script_code):
		rules.emit("on_start")
		show_status()
	else:
		studio.tell(rules.error)

func make_box(parent, size, tint):
	var node = MeshInstance.new()
	var cube = CubeMesh.new()
	cube.size = size
	node.mesh = cube
	var surface = SpatialMaterial.new()
	surface.albedo_color = tint
	node.material_override = surface
	parent.add_child(node)
	return node

func make_player():
	rig = Rig.new()
	player.add_child(rig)
	rig.build(studio.runtime_data,studio.palette)
	clip_time = 0.0
	clip_name = ""

func reset_position():
	position = spawn
	controller.velocity = Vector3.ZERO

func stop():
	if not running:
		return
	running = false
	world.playing = false
	entries.clear()
	gameplay.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	studio.mode_changed(false)
	studio.tell("Тестирование завершено")

func _input(event):
	if not running:
		return
	if event is InputEventMouseMotion:
		var options = world.orbit.options
		heading -= event.relative.x*0.005*options.sensitivity*(-1 if options.invert_x else 1)
		pitch = clamp(pitch-event.relative.y*0.005*options.sensitivity*(-1 if options.invert_y else 1),-1.25,1.25)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.scancode == KEY_ESCAPE:
			stop()
		elif event.scancode in [KEY_1,KEY_2,KEY_3]:
			camera_mode = event.scancode-KEY_1
			show_status()
		rules.emit("on_key",[OS.get_scancode_string(event.scancode)])
		get_tree().set_input_as_handled()

func active(keys_to_check):
	for key in keys_to_check:
		if Input.is_physical_key_pressed(key):
			return true
	return false

func _physics_process(dt):
	if not running:
		return
	var forward = Vector3(-sin(heading),0,-cos(heading))
	var side = Vector3(cos(heading),0,-sin(heading))
	var wish = Vector3.ZERO
	if active([KEY_W,KEY_UP]):
		wish += forward
	if active([KEY_S,KEY_DOWN]):
		wish -= forward
	if active([KEY_A,KEY_LEFT]):
		wish -= side
	if active([KEY_D,KEY_RIGHT]):
		wish += side
	var jump = active([KEY_SPACE])
	if controller.gravity == 0:
		controller.velocity.y = 3.5 if jump else (-3.5 if active([KEY_SHIFT]) else 0.0)
	var falling_speed = -controller.velocity.y
	var was_grounded = controller.grounded
	position = controller.tick(studio.volume,position,wish.normalized(),jump and jump_ready,dt)
	if not was_grounded and controller.grounded and falling_speed > studio.runtime_data.get("fall_damage",80):
		damage()
		if not running:
			return
	jump_ready = not jump
	if position.y < -8:
		damage()
		if not running:
			return
	player.translation = position
	player.rotation.y = heading
	player.visible = camera_mode != 0
	tick_time += dt
	if tick_time >= 5.0:
		tick_time -= 5.0
		rules.emit("on_timer")
	remaining_paths = 2
	rules.run_tick(self)
	if not rules.error.empty():
		studio.tell(rules.error)
	if not running:
		return
	for entry in entries:
		if entry.used:
			continue
		var delta = entry.point-position
		if entry.kind == 7:
			update_npc(entry,dt)
			delta = entry.point-position
		var range_limit = 0.95 if entry.kind in [4,7] else 0.77
		var near = abs(delta.y) <= 1.25 and Vector2(delta.x,delta.z).length() <= range_limit
		if near and not entry.was_near:
			rules.emit("on_contact",[entry.name])
			if not entry.handler.empty():
				rules.emit(entry.handler)
		entry.was_near = near
		if not near:
			continue
		match entry.kind:
			1:
				finish()
				return
			2:
				points += 1
				consume(entry)
				rules.emit("on_coin_collected")
			3:
				keys += 1
				consume(entry)
				rules.emit("on_item",[entry.name])
			4:
				if keys > 0:
					keys -= 1
					consume(entry)
			5,7:
				damage()
				if not running:
					return
			6:
				spawn = entry.point+Vector3.UP*0.05
				consume(entry)

func _process(dt):
	if not running:
		return
	var speed = Vector2(controller.velocity.x,controller.velocity.z).length()
	var pose_name = "Прыжок" if not controller.grounded else ("Бег" if speed > 6.0 else ("Ходьба" if speed > 0.4 else "Ожидание"))
	if clip_name != pose_name:
		clip_time = 0.0
		clip_name = pose_name
	clip_time += dt
	rig.pose(clip_name,clip_time)
	var target = position+Vector3.UP*clamp(controller.height*0.88,0.5,2.4)
	var camera = world.camera
	camera.projection = Camera.PROJECTION_ORTHOGONAL if camera_mode == 2 else Camera.PROJECTION_PERSPECTIVE
	camera.size = 13
	var forward = Vector3(-sin(heading)*cos(pitch),sin(pitch),-cos(heading)*cos(pitch))
	if camera_mode == 0:
		camera.look_at_from_position(target,target+forward,Vector3.UP)
		return
	var offset = Vector3(8,10,8) if camera_mode == 2 else -forward*camera_d+Vector3.UP*2.7
	var hit = world.raycast.trace(studio.volume,target,offset.normalized())
	if not hit.empty():
		var length = hit.point.distance_to(target)
		if length < offset.length():
			offset = offset.normalized()*max(0.25,length-0.18)
	var next = camera.global_transform.origin.linear_interpolate(target+offset,1.0-exp(-dt*13))
	if next.distance_to(target) > 0.05:
		camera.look_at_from_position(next,target,Vector3.UP)

func update_npc(entry,dt):
	var distance = entry.point.distance_to(position)
	var desired = "chase" if distance < entry.radius else ("return" if entry.point.distance_to(entry.origin) > 0.6 else "idle")
	if entry.behavior == 1 and distance >= entry.radius:
		desired = "patrol"
	elif entry.behavior == 2 and distance < entry.radius:
		desired = "retreat"
	if entry.state != desired:
		entry.state = desired
		entry.repath = 0
		entry.path.clear()
	if desired == "idle":
		return
	entry.repath -= dt
	if entry.repath <= 0 and remaining_paths > 0:
		remaining_paths -= 1
		entry.repath = 0.55
		var goal = entry.origin
		match desired:
			"chase": goal = position
			"patrol": goal += Vector3.RIGHT*(2 if int(OS.get_ticks_msec()/5000)%2 == 0 else -2)
			"retreat": goal = entry.point+(entry.point-position).normalized()*3
		entry.path = navigation.find_path(studio.volume,entry.point,goal)
		if entry.path.empty() and desired == "chase" and distance < 1.5:
			entry.path = [Vector3(position.x,entry.point.y,position.z)]
	if not entry.path.empty():
		var target = entry.path[0]
		var next = entry.point.move_toward(target,dt*1.6)
		if not controller.overlaps(studio.volume,next):
			entry.point = next
			entry.node.translation = next+Vector3.UP*0.33
		if entry.point.distance_to(target) < 0.13:
			entry.path.pop_front()

func finish():
	stop()
	studio.tell("Финиш · очки: %d" % points)

func rebuild_obstacles():
	controller.obstacles.clear()
	for entry in entries:
		if entry.kind == 4 and not entry.used:
			controller.obstacles.append(AABB(entry.point-Vector3(0.45,0,0.45),Vector3(0.9,1.8,0.9)))

func consume(entry):
	entry.used = true
	entry.node.hide()
	if entry.kind == 4:
		rebuild_obstacles()
	show_status()

func damage():
	lives -= 1
	if lives == 0:
		stop()
		studio.tell("Попытки закончились · очки: %d" % points)
	else:
		reset_position()
		show_status()

func show_status():
	studio.tell("Игра · %d жизней · %d очков · %d ключей  |  WASD, пробел, 1–3 камеры, Esc" % [lives,points,keys])
