extends "res://scripts/ui/studio.gd"

const Cube = preload("res://scripts/ui/navigation_cube.gd")
const Programming = preload("res://scripts/ui/programming.gd")
const Lessons = preload("res://scripts/ui/lesson_book.gd")
const LayersView = preload("res://scripts/ui/layers_view.gd")
const Characters = preload("res://scripts/ui/character_view.gd")
var character_panel
var physics_popup
var layer_panel
const LibraryView = preload("res://scripts/ui/library_view.gd")
const WorldTemplates = preload("res://scripts/game/worlds.gd")
const Playtest = preload("res://scripts/game/playtest.gd")
var worlds = WorldTemplates.new()
var player
var dock
var dock_body
var current_dock = ""
var programmer
var library
var lessons
var hierarchy
var object_kind
var object_name
var object_coordinates = []
var object_radius
var object_behavior
var object_handler
var editing_object = -1
var filling_object_form = false
var world_markers
var terrain_job = -1
var place_kind = -1
var play_button
var mode_bar
var runtime_only = false
var preview_rules = ""
var fullscreen_panels = true
var previous_layer = -1
var previous_render = 0
var navigation_widget

func _ready():
	player = Playtest.new()
	player.studio = self
	add_child(player)
	var layout = main_row.get_parent()
	mode_bar = panel(layout).get_parent()
	layout.move_child(mode_bar,1)
	var modes = row(mode_bar.get_child(0))
	menu(modes,"Модели",["Редактор","Слои","Диагностика геометрии"],"model_menu")
	menu(modes,"Персонажи",["Назначить текущую модель героем","Проверить героя","Части и анимация"],"character_menu")
	menu(modes,"Миры",["Иерархия объектов","Слабая гравитация","Обычная гравитация","Высокая гравитация","Нулевая гравитация","Сохранить игровой проект…","Физика и камеры…","Поднять поверхность","Понизить поверхность","Выровнять до среза"],"world_menu")
	menu(modes,"Шаблоны миров",worlds.NAMES,"world_template")
	button(modes,"Программирование","show_dock",["program"])
	button(modes,"Библиотека","show_dock",["library"])
	button(modes,"Обучение","show_dock",["learn"])
	var gap = Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	modes.add_child(gap)
	play_button = button(modes,"Играть","toggle_game",[],"Тестирование уровня · Esc для выхода")
	dock_body = panel(main_row,355)
	dock = dock_body.get_parent()
	dock.hide()
	var nav = Cube.new()
	navigation_widget = nav
	workspace.add_child(nav)
	nav.anchor_left = 1.0
	nav.anchor_right = 1.0
	nav.margin_left = -82
	nav.margin_right = -12
	nav.margin_top = 12
	nav.margin_bottom = 82
	nav.connect("view_selected",self,"set_view")
	world_markers = ImmediateGeometry.new()
	var wire = SpatialMaterial.new()
	wire.flags_unshaded = true
	wire.vertex_color_use_as_albedo = true
	world_markers.material_override = wire
	workspace.root.add_child(world_markers)
	refresh_objects()
	player.studio = self
	var args = OS.get_cmdline_args()
	var argument = args.find("--play")
	var adjacent = OS.get_executable_path().get_base_dir().plus_file("game.voxelproject")
	if argument >= 0 and args.size() > argument+1:
		adjacent = args[argument+1]
	if argument >= 0 or File.new().file_exists(adjacent):
		if load_file(adjacent,false):
			runtime_only = true
			print("RUNTIME START")
			player.start()
	if "--screen-program" in args:
		show_dock("program")
	if "--screen-game" in args:
		if load_file("res://examples/coin_circuit.voxelproject",false):
			runtime_data["camera"] = 2
			player.start()

func model_menu(index):
	match index:
		0: show_dock("")
		1: show_dock("layers")
		2: geometry_report()

func geometry_report():
	var result = preload("res://scripts/voxel/octree.gd").new().summarize(volume)
	var open = 0
	var quads = 0
	for entry in workspace.stats.values():
		open += entry[0]
		quads += entry[1]
	var dialog = AcceptDialog.new()
	dialog.window_title = "Геометрия и память"
	dialog.dialog_text = "До отсечения внутренних граней: %d\nОткрытые единичные грани: %d\nПрямоугольники текущего режима: %d\nУзлов Octree в активных чанках: %d\nСвёрнутых ячеек: %d\nМатериалы чанков: %.1f КиБ" % [volume.count*6,open,quads,result.nodes,result.collapsed_cells,volume.chunks.size()*4.0]
	add_child(dialog)
	dialog.connect("popup_hide",dialog,"queue_free")
	dialog.popup_centered()

func show_dock(name):
	if player.running:
		return
	if current_dock == "character" and character_panel != null:
		character_panel.hide()
	elif current_dock == "layers" and layer_panel != null:
		layer_panel.hide()
	elif current_dock == "program" and programmer != null:
		programmer.hide()
	elif current_dock == "library" and library != null:
		library.hide()
	elif current_dock == "learn" and lessons != null:
		lessons.hide()
	elif current_dock == "world" and hierarchy != null:
		hierarchy.hide()
	if current_dock == name:
		name = ""
	current_dock = name
	dock.visible = name != ""
	inspector.get_parent().visible = show_panels and name == ""
	if name == "character":
		if character_panel == null:
			character_panel = Characters.new()
			character_panel.studio = self
			character_panel.size_flags_vertical = SIZE_EXPAND_FILL
			dock_body.add_child(character_panel)
		else:
			character_panel.refresh_parts()
			character_panel.make_preview()
		character_panel.show()
	elif name == "layers":
		if layer_panel == null:
			layer_panel = LayersView.new()
			layer_panel.studio = self
			layer_panel.size_flags_vertical = SIZE_EXPAND_FILL
			dock_body.add_child(layer_panel)
		layer_panel.refresh()
		layer_panel.show()
	elif name == "program":
		if programmer == null:
			programmer = Programming.new()
			programmer.studio = self
			programmer.size_flags_vertical = SIZE_EXPAND_FILL
			dock_body.add_child(programmer)
		programmer.show()
	elif name == "library":
		if library == null:
			library = LibraryView.new()
			library.studio = self
			library.size_flags_vertical = SIZE_EXPAND_FILL
			dock_body.add_child(library)
		library.refresh()
		library.show()
	elif name == "learn":
		if lessons == null:
			lessons = Lessons.new()
			lessons.studio = self
			lessons.size_flags_vertical = SIZE_EXPAND_FILL
			dock_body.add_child(lessons)
		lessons.show()
	elif name == "world":
		if hierarchy == null:
			make_hierarchy()
		hierarchy.show()
		refresh_objects()

func make_hierarchy():
	hierarchy = VBoxContainer.new()
	hierarchy.size_flags_vertical = SIZE_EXPAND_FILL
	dock_body.add_child(hierarchy)
	label(hierarchy,"ОБЪЕКТЫ УРОВНЯ")
	var entries = ItemList.new()
	entries.name = "Objects"
	entries.size_flags_vertical = SIZE_EXPAND_FILL
	hierarchy.add_child(entries)
	var actions = row(hierarchy)
	object_kind = choice(actions,worlds.KINDS,"set_kind")
	button(actions,"Разместить","prepare_placement")
	button(actions,"Удалить","remove_object")
	object_name = LineEdit.new()
	object_name.placeholder_text = "Имя выбранного объекта"
	object_name.connect("text_entered",self,"rename_object")
	hierarchy.add_child(object_name)
	entries.connect("item_selected",self,"object_selected")
	var position_row = row(hierarchy)
	label(position_row,"XYZ")
	for axis in range(3):
		object_coordinates.append(slider(position_row,0,127,1,0,"set_object_coordinate",[axis]))
	var state_row = row(hierarchy)
	label(state_row,"NPC")
	object_behavior = choice(state_row,["Страж","Патруль","Осторожный"],"set_object_behavior")
	object_radius = slider(state_row,2,12,0.5,6,"set_object_radius")
	object_handler = LineEdit.new()
	object_handler.placeholder_text = "Имя обработчика контакта"
	object_handler.connect("text_entered",self,"set_object_handler")
	hierarchy.add_child(object_handler)

func set_object_coordinate(value,axis):
	if filling_object_form or editing_object < 0:
		return
	var objects = runtime_data.get("objects",[])
	if editing_object >= objects.size():
		return
	objects[editing_object].position[axis] = int(clamp(value,0,volume.limit-1))
	changed = true
	refresh_objects()
	hierarchy.get_node("Objects").select(editing_object)

func set_object_behavior(value):
	update_object("behavior",value)

func set_object_radius(value):
	update_object("radius",value)

func set_object_handler(value):
	var regex = RegEx.new()
	regex.compile("^[a-zA-Z_][a-zA-Z0-9_]*$")
	if not value.empty() and not regex.search(value):
		tell("Имя обработчика должно быть идентификатором Python")
		return
	update_object("handler",value)

func update_object(key,value):
	if filling_object_form or editing_object < 0:
		return
	var objects = runtime_data.get("objects",[])
	if editing_object < objects.size():
		objects[editing_object][key] = value
		changed = true

func set_kind(_index):
	pass

func prepare_placement():
	place_kind = object_kind.selected
	tell("Щёлкните в сцене, чтобы поставить объект «"+worlds.KINDS[place_kind]+"»")

func activate(id):
	terrain_job = -1
	.activate(id)

func stroke(hit,point,erase):
	if terrain_job < 0 and place_kind < 0:
		.stroke(hit,point,erase)

func click(hit, point, erase):
	if terrain_job >= 0 and not erase and volume.inside(point):
		var height = worlds.ground(volume,int(point.x),int(point.z))
		var goal = [height+1,max(0,height-1),max(0,int(slice.value))+1][terrain_job]
		var material_index = volume.get_cell(Vector3(point.x,max(0,height-1),point.z))
		material_index = editor.color if material_index == 0 else material_index
		for y in range(min(height,goal),max(height,goal)):
			history.set_cell(volume,Vector3(point.x,y,point.z),material_index if goal > height else 0)
		commit()
		return
	if place_kind >= 0 and not erase:
		if volume.inside(point):
			var objects = runtime_data.get("objects",[])
			if objects.size() >= 128:
				tell("На уровне допустимо до 128 объектов")
			else:
				objects.append({"kind":place_kind,"name":worlds.KINDS[place_kind],"position":[point.x,point.y,point.z]})
				runtime_data["objects"] = objects
				changed = true
				refresh_objects()
				tell("Объект добавлен")
		place_kind = -1
		return
	.click(hit,point,erase)

func refresh_objects():
	update_world_markers()
	if hierarchy == null:
		return
	var entries = hierarchy.get_node("Objects")
	entries.clear()
	for data in runtime_data.get("objects",[]):
		var pos = data.get("position",[0,0,0])
		entries.add_item("%s   ·   %d/%d/%d" % [data.get("name","Объект"),pos[0],pos[1],pos[2]])

func update_world_markers():
	if world_markers == null:
		return
	world_markers.clear()
	var objects = runtime_data.get("objects",[])
	if objects.empty():
		return
	world_markers.begin(Mesh.PRIMITIVE_LINES)
	var tints = [Color("81beff"),Color("38c9a0"),Color("f2b84b"),Color("9fb3ff"),Color("ba95ff"),Color("ef6464"),Color("49bbff"),Color("ed93ba")]
	for data in objects:
		if typeof(data) != TYPE_DICTIONARY or typeof(data.get("position")) != TYPE_ARRAY or data.position.size() != 3:
			continue
		var point = Vector3(data.position[0],data.position[1],data.position[2])
		var kind = int(clamp(data.get("kind",0),0,7))
		var high = 1.8 if kind in [0,4,7] else 0.62
		workspace.frame_box(world_markers,point+Vector3(0.1,0.02,0.1),point+Vector3(0.9,high,0.9),tints[kind])
	world_markers.end()

func object_selected(index):
	var data = runtime_data.get("objects",[])[index]
	editing_object = index
	filling_object_form = true
	object_name.text = data.name
	var pos = data.position
	for axis in range(3):
		object_coordinates[axis].value = pos[axis]
	object_behavior.select(int(data.get("behavior",0)))
	object_radius.value = data.get("radius",6.0)
	object_handler.text = data.get("handler","")
	filling_object_form = false
	var cell = Vector3(pos[0],pos[1],pos[2])
	workspace.show_bounds(cell,cell)

func rename_object(value):
	var selection = hierarchy.get_node("Objects").get_selected_items()
	if not selection.empty() and not value.strip_edges().empty():
		runtime_data.objects[selection[0]].name = value.strip_edges().substr(0,48)
		changed = true
		refresh_objects()

func remove_object():
	var selection = hierarchy.get_node("Objects").get_selected_items()
	if not selection.empty():
		runtime_data.objects.remove(selection[0])
		editing_object = -1
		changed = true
		refresh_objects()

func world_template(index):
	var persistent = runtime_data.duplicate(true)
	backup_before_new()
	replace_content()
	runtime_data = persistent
	runtime_data["objects"] = worlds.generate(volume,index)
	editing_object = -1
	changed = true
	focus_all()
	if current_dock != "world":
		show_dock("world")
	refresh_objects()
	tell("Мир · "+worlds.NAMES[index])

func world_menu(index):
	if index == 0:
		show_dock("world")
	elif index == 5:
		choose_file("game","*.voxelproject ; Игровой проект")
	elif index == 6:
		physics_settings()
	elif index >= 7:
		terrain_job = index-7
		place_kind = -1
		tell("Щёлкайте по столбцам ландшафта. Выбор инструмента завершает операцию.")
	else:
		runtime_data["gravity"] = [1,0,2,3][index-1]
		changed = true
		tell("Гравитация изменена")

func physics_settings():
	if is_instance_valid(physics_popup):
		physics_popup.queue_free()
	physics_popup = AcceptDialog.new()
	physics_popup.window_title = "Физика и игровые камеры"
	add_child(physics_popup)
	var form = panel(physics_popup)
	var camera_row = row(form)
	label(camera_row,"Камера при старте")
	choice(camera_row,["От первого лица","От третьего лица","Изометрия"],"game_camera").select(int(runtime_data.get("camera",1)))
	var controls = [["Скорость","speed",1,12,0.25,5.0],["Прыжок","jump",0.2,5,0.1,1.25],["Трение","friction",0,80,1,27.0],["Ускорение","acceleration",1,80,1,22.0],["Скорость падения","terminal",4,75,1,35.0],["Жизни","lives",1,10,1,3],["Порог урона при падении","fall_damage",8,80,1,80],["Полуширина коллизии","half_width",0.15,0.85,0.05,0.29],["Высота коллизии","height",0.5,2.8,0.05,1.55],["Дистанция камеры","camera_d",2,14,0.25,6.5]]
	for entry in controls:
		var setting = row(form)
		label(setting,entry[0]).size_flags_horizontal = SIZE_EXPAND_FILL
		slider(setting,entry[2],entry[3],entry[4],runtime_data.get(entry[1],entry[5]),"game_parameter",[entry[1]])
	physics_popup.popup_centered(Vector2(400,470))

func game_camera(value):
	game_parameter(value,"camera")

func game_parameter(value,key):
	runtime_data[key] = value
	changed = true

func file_selected(path):
	if file_action == "game":
		var destination = path if path.ends_with(".voxelproject") else path+".voxelproject"
		var error = storage.write(destination,snapshot())
		tell("Игровой проект сохранён" if error.empty() else error)
	else:
		.file_selected(path)

func character_menu(index):
	if index == 2:
		show_dock("character")
		return
	if index == 1:
		toggle_game()
		return
	var cells = editor.selected(volume)
	if cells.empty() or cells.size() > 4096:
		tell("Для героя выделите от 1 до 4096 вокселей")
		return
	var low = Vector3.ONE*volume.limit
	for cell in cells:
		for axis in range(3):
			low[axis] = min(cell[axis],low[axis])
	var hero = []
	for cell in cells:
		var local = cell-low
		hero.append([int(local.x),int(local.y),int(local.z),cells[cell]])
	runtime_data["hero"] = hero
	runtime_data["hero_origin"] = [int(low.x),int(low.y),int(low.z)]
	runtime_data["hero_parts"] = []
	if character_panel != null:
		character_panel.refresh_parts()
		character_panel.make_preview()
	changed = true
	tell("Герой сохранён · %d вокселей" % hero.size())

func toggle_game():
	if player.running:
		player.stop()
	else:
		player.start()

func mode_changed(playing):
	if runtime_only and not playing:
		get_tree().quit()
		return
	if playing:
		if programmer != null:
			programmer.stop()
		previous_layer = workspace.layer
		previous_render = workspace.render_mode
		workspace.layer = -1
		workspace.render_mode = 0
		workspace.rebuild_all()
	else:
		workspace.layer = previous_layer
		workspace.render_mode = previous_render
		workspace.rebuild_all()
	scene_controls.visible = not playing
	navigation_widget.visible = not playing
	diagnostics = not playing
	if playing:
		statistics.text = ""
	world_markers.visible = not playing
	workspace.grid.visible = not playing
	workspace.ghost.hide()
	workspace.face.hide()
	workspace.outline.visible = not playing
	workspace.symmetry_grid.visible = not playing
	sidebar.get_parent().visible = show_panels and not playing
	inspector.get_parent().visible = show_panels and current_dock == "" and not playing
	dock.visible = current_dock != "" and not playing
	toolbar.get_parent().get_parent().visible = not playing
	mode_bar.visible = not playing
	swatches.get_parent().get_parent().get_parent().visible = not playing

func replace_content(size = 32):
	editing_object = -1
	terrain_job = -1
	place_kind = -1
	.replace_content(size)
	if programmer != null:
		programmer.load_project()
	if layer_panel != null:
		layer_panel.refresh()
	refresh_objects()

func load_file(path, remember = true):
	var result = .load_file(path,remember)
	if result:
		if programmer != null:
			programmer.load_project()
		if library != null:
			library.refresh()
		if layer_panel != null:
			layer_panel.refresh()
		refresh_objects()
	return result
