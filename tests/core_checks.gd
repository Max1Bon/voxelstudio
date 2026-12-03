extends SceneTree

const Volume = preload("res://scripts/voxel/volume.gd")
const Greedy = preload("res://scripts/meshing/greedy.gd")
const DDA = preload("res://scripts/raycasting/dda.gd")
const History = preload("res://scripts/core/history.gd")
const Editing = preload("res://scripts/ui/editing.gd")
const Store = preload("res://scripts/serialization/project_file.gd")
const Orbit = preload("res://scripts/camera/orbit.gd")
const Machine = preload("res://scripts/interpreter/voxel_program.gd")
const Arcade = preload("res://scripts/physics/arcade.gd")
const Catalog = preload("res://scripts/voxel/library.gd")
const Route = preload("res://scripts/npc/grid_path.gd")
const Octree = preload("res://scripts/voxel/octree.gd")
var failures = 0

func expect(value, title):
	if value:
		print("PASS | ",title)
	else:
		failures += 1
		printerr("FAIL | ",title)

func _init():
	call_deferred("run")

func run():
	var volume = Volume.new()
	var mesher = Greedy.new()
	var ray = DDA.new()
	var history = History.new()
	var editing = Editing.new()
	var palette = [Color.transparent,Color.white,Color.red]
	for z in range(16):
		for y in range(16):
			for x in range(16):
				volume.set_cell(Vector3(x,y,z),1)
	var result = mesher.build(volume,Vector3.ZERO,palette)
	print("Mesh values: ",volume.count," / ",result.faces," / ",result.quads)
	expect(volume.count == 4096 and result.faces == 1536 and result.quads == 6,"4096 voxels / 1536 exterior unit faces / 6 greedy quads")
	expect(mesher.build(volume,Vector3.ZERO,palette,false).quads == 1536,"unmerged exterior faces")
	var tree = Octree.new().summarize(volume)
	expect(tree.leaves == 1 and tree.collapsed_cells == 4095,"homogeneous octree folding")
	for delta in volume.DIRECTIONS:
		var hit = ray.trace(volume,Vector3(8.5,8.5,8.5)+delta*30,-delta)
		expect(not hit.empty() and hit.normal == delta and hit.material == 1,"DDA normal "+str(delta))
	volume.dirty.clear()
	volume.set_cell(Vector3(16,0,0),2)
	expect(volume.dirty.has(Vector3.ZERO) and volume.dirty.has(Vector3.RIGHT),"boundary invalidates adjacent chunk")
	expect(mesher.build(volume,Vector3.ZERO,palette).faces == 1535,"hidden face across chunk boundary")
	volume.set_cell(Vector3(16,0,0),0)
	expect(volume.chunks.size() == 1,"empty chunk released")
	for cell in editing.shapes.shape("box",Vector3(16,0,0),Vector3(31,15,15)):
		history.set_cell(volume,cell,1)
	history.commit()
	expect(volume.count == 8192,"large construction")
	history.undo(volume)
	expect(volume.count == 4096,"undo")
	history.redo(volume)
	expect(volume.count == 8192,"redo")
	volume.reset()
	editing.symmetry = [true,true,true]
	editing.paint(volume,history,[Vector3(1,2,3)],1)
	expect(volume.count == 8 and volume.get_cell(Vector3(30,29,28)) == 1,"combined XYZ symmetry")
	volume.reset()
	volume.set_cell(Vector3(1,0,2),1)
	volume.set_cell(Vector3(3,0,2),2)
	expect(editing.transform_cells(volume,History.new(),"mirror",Vector3.ZERO) and volume.get_cell(Vector3(1,0,2)) == 2,"mirror swaps material coordinates")
	var orbit = Orbit.new()
	var yaw = orbit.yaw
	var pitch = orbit.pitch
	orbit.turn(Vector2(15,9))
	var normal_yaw = orbit.yaw
	var normal_pitch = orbit.pitch
	orbit.yaw = yaw
	orbit.pitch = pitch
	orbit.options.invert_x = true
	orbit.options.invert_y = true
	orbit.turn(Vector2(15,9))
	expect(is_equal_approx(orbit.yaw-yaw,yaw-normal_yaw) and is_equal_approx(orbit.pitch-pitch,pitch-normal_pitch),"independent camera axis inversion")
	var distance = orbit.distance
	orbit.options.invert_zoom = true
	orbit.zoom(1)
	expect(orbit.distance > distance,"zoom inversion")
	var path = "user://automated-check.voxelproject"
	var storage = Store.new()
	expect(storage.write(path,{"format":"VoxelStudio","version":1,"size":32,"cells":volume.rows()}) == "","project save")
	var restored = Volume.new()
	restored.populate(storage.read(path).get("cells",[]))
	expect(restored.count == 2 and restored.get_cell(Vector3(1,0,2)) == 2,"project round-trip")
	check_layers_and_vox(storage,palette)
	var studio_scene = load("res://scenes/main/studio.tscn")
	if studio_scene != null:
		var studio = studio_scene.instance()
		if not studio.has_method("demo"):
			expect(false,"main script compilation")
			quit(1)
			return
		get_root().add_child(studio)
		studio.demo()
		for _frame in range(16):
			yield(self,"idle_frame")
		expect(studio.volume.count > 200 and not studio.workspace.meshes.empty(),"scene startup and rendering")
		expect(studio.tools["brush"].text == "Кисть","Cyrillic labels")
		studio.replace_content()
		studio.click({},Vector3(8,0,8),false)
		studio.commit()
		expect(studio.volume.count == 1,"workspace brush")
		studio.click({"cell":Vector3(8,0,8)},Vector3(8,1,8),true)
		studio.commit()
		expect(studio.volume.count == 0,"workspace erase")
		studio.show_dock("program")
		var program = studio.programmer
		var program_ready = program != null and program.pages.get_child_count() == 2
		expect(program_ready,"text and visual editor open")
		if program_ready:
			program.source.text = "cube(4, 0, 4, \"red\")"
			program.save_text()
			program.pages.current_tab = 1
			expect(program.source.text == studio.runtime_data.get("code",""),"text preserved when switching editor")
			program.add_from_picker()
			program.link("start",0,"block_1",0)
			expect(program.generate(true),"connected visual block compiles")
			var instruction = program.machine.instruction()
			expect(instruction.get("command") == "cube","visual command shares AST interpreter")
		studio.world_template(4)
		expect(studio.volume.count > 500 and studio.runtime_data.objects.size() >= 3,"world template and object hierarchy")
		studio.player.start()
		yield(self,"physics_frame")
		expect(studio.player.running and studio.workspace.playing,"playtest mode starts")
		expect(studio.player.rules.init("def on_coin_collected():\n    add_score(4)"),"game rules compile")
		studio.player.rules.emit("on_coin_collected")
		studio.player.rules.run_tick(studio.player)
		expect(studio.player.points == 4,"coin event runs typed action")
		studio.player.stop()
		expect(not studio.workspace.playing,"playtest returns to editor")
		studio.show_dock("library")
		expect(studio.library.entries.get_item_count() == 20,"built-in library entries")
		studio.show_dock("learn")
		expect(studio.lessons.module_picker.get_item_count() == 4,"four learning modules")
		studio.show_dock("character")
		var character = studio.character_panel
		character.add_frame()
		character.make_preview()
		expect(character.frame_list.get_item_count() == 1 and character.preview.joints.size() > 0,"character keyframe and rig preview")
		studio.show_dock("layers")
		expect(studio.layer_panel.list.get_item_count() > 0,"layer inspector opens")
		check_programming()
		check_physics()
	else:
		expect(false,"main scene load")
	print("FAILURES: ",failures)
	quit(1 if failures else 0)

func check_layers_and_vox(storage,palette):
	var volume = Volume.new()
	var edit = History.new()
	volume.set_cell(Vector3.ZERO,1)
	volume.layers.create("Слой теста")
	edit.set_cell(volume,Vector3.RIGHT,2)
	edit.commit()
	var active = volume.layers.current
	volume.layers.find_item(active).visible = false
	expect(volume.get_cell(Vector3.RIGHT) == 0 and volume.get_raw(Vector3.RIGHT) == 2,"hidden layer excludes cells from ray/mesh without deleting them")
	volume.layers.find_item(active).visible = true
	volume.layers.find_item(active).locked = true
	expect(not volume.set_cell(Vector3.RIGHT,1),"locked layer prevents editing")
	edit.undo(volume)
	edit.redo(volume)
	expect(volume.layers.id_at(Vector3.RIGHT) == active and volume.get_cell(Vector3.RIGHT) == 2,"undo and redo preserve layer ownership")
	var path = "user://automated-check.vox"
	var file = File.new()
	var saved = storage.vox(path,volume,palette)
	if saved and file.open(path,File.READ) == OK:
		var magic = file.get_buffer(4).get_string_from_ascii()
		var version = file.get_32()
		var main = file.get_buffer(4).get_string_from_ascii()
		file.get_32()
		var child_bytes = file.get_32()
		expect(magic == "VOX " and version == 150 and main == "MAIN" and child_bytes+20 == file.get_len(),"VOX version, chunks and length")
		file.close()
	else:
		expect(false,"VOX file export")

func check_programming():
	var vm = Machine.new()
	var text = "score = 0\ndef draw(y):\n    global score\n    score += 1\n    cube(2, y, 2, \"red\")\nfor y in range(5):\n    draw(y)"
	expect(vm.parse(text),"Python subset parses functions and loops")
	vm.start()
	var cubes = 0
	while not vm.stack.empty() and vm.error.empty():
		var instruction = vm.instruction()
		if instruction.get("command","") == "cube":
			cubes += 1
	expect(cubes == 5 and vm.variables.get("score") == 5,"Python AST executes loop, parameters and globals")
	expect(not vm.parse("import os"),"Python rejects imports")
	expect(vm.parse("def f(x):\n    return x + 2\nn = f(3)"),"return syntax compiles")
	vm.start()
	while not vm.stack.empty() and vm.error.empty():
		vm.instruction()
	expect(vm.variables.get("n") == 5,"function return is assigned to caller")
	expect(vm.parse("n = 0\nwhile True:\n    n += 1"),"while syntax compiles")
	vm.start()
	for _instruction in range(Machine.MAX_STEPS+2):
		vm.instruction()
	expect(not vm.error.empty() and vm.stack.empty(),"infinite while stops at instruction budget")
	expect(vm.parse("for y in range(100000):\n    clear()"),"oversized loop syntax accepted")
	vm.start()
	vm.instruction()
	expect(not vm.error.empty() and vm.stack.empty(),"oversized execution stops at resource limit")
	expect(vm.parse("def f():\n    f()\nf()"),"recursive body parses")
	vm.start()
	for _instruction in range(35):
		vm.instruction()
	expect(not vm.error.empty() and vm.stack.empty(),"recursive execution stops at depth limit")
	var catalog = Catalog.new()
	var filled = true
	for i in range(20):
		filled = filled and not catalog.model(i).empty()
	expect(filled,"all 20 procedural models build")

func check_physics():
	var volume = Volume.new()
	for z in range(8):
		for x in range(8):
			volume.set_cell(Vector3(x,0,z),1)
	for y in range(1,5):
		volume.set_cell(Vector3(5,y,3),1)
	var body = Arcade.new()
	var position = Vector3(3.5,4,3.5)
	for _step in range(60):
		position = body.tick(volume,position,Vector3.ZERO,false,1.0/60)
	expect(body.grounded and abs(position.y-1.0) < 0.02,"gravity and stable floor contact")
	position = body.tick(volume,position,Vector3.ZERO,true,1.0/60)
	expect(position.y > 1.0 and body.velocity.y > 0,"jump from grounded position")
	for _step in range(100):
		position = body.tick(volume,position,Vector3.RIGHT,false,1.0/60)
	expect(position.x < 4.72 and not body.overlaps(volume,position),"swept movement stops at wall")
	var route = Route.new().find_path(volume,Vector3(3.5,1,3.5),Vector3(6.5,1,3.5))
	var valid = route.size() >= 3
	for point in route:
		valid = valid and not volume.get_cell(point.floor())
	expect(valid,"A* navigates around blocking voxel column")
