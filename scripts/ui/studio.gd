extends Control

const Volume = preload("res://scripts/voxel/volume.gd")
const History = preload("res://scripts/core/history.gd")
const Workspace = preload("res://scripts/ui/workspace.gd")
const Editing = preload("res://scripts/ui/editing.gd")
const Style = preload("res://scripts/ui/style.gd")
const ProjectFile = preload("res://scripts/serialization/project_file.gd")
const TOOL_LIST = [["brush","Кисть"],["erase","Ластик"],["paint","Покраска"],["pick","Пипетка"],["fill","Заливка"],["line","Линия"],["plane","Прямоугольник"],["box","Куб"],["sphere","Сфера"],["cylinder","Цилиндр"],["select","Выделение"],["extrude","Экструзия"]]
const MULTI = ["line","plane","box","sphere","cylinder","select"]
const COLOR_VALUES = ["192332","E9F1F6","B9CCDB","768DA8","49CBA9","33A18B","247966","113E43","5596FF","326BC6","214992","78CEF8","B494FA","7E64C9","594392","C353AA","EF6464","ED8A78","B84454","FAAC5F","F2B84B","FCE18B","A77C55","75563B","9BDD71","6CAE56","437E53","335744","ED93BA","FFDBE8","544C66","30283D"]
const START_PATH = "user://recovery.voxelproject"
var volume = Volume.new()
var history = History.new()
var editor = Editing.new()
var style = Style.new()
var storage = ProjectFile.new()
var palette = [Color.transparent]
var workspace
var backdrop
var sidebar
var inspector
var swatches
var colors
var color_picker
var file_popup
var settings
var active_path = ""
var recent = []
var tools = {}
var theme_id = 0
var font_scale = 1.0
var font_source
var diagnostics = true
var statistics
var message
var status
var dimensions
var slice
var snap
var total_time = 0.0
var stats_time = 0.0
var changed = false
var file_action = ""
var ui_ready = false
var toolbar
var main_row
var scene_controls
var recent_popup
var recent_colors = []
var custom_colors = []
const THEMES = [["2b455b","34688a","4a8fbb","55b9d1","97e7e5","d7f0f3","48567a","8175ce","ac9ad9","213243"],["243d35","34624a","4f8956","76b566","acd87f","f2dc9a","ac744e","745441","e47f5c","b23e52"],["23264d","3c3a78","6456a2","ae6eab","dd8193","f9b084","fbd86e","fff0b5","602948","47233f"]]
var view_options
var show_panels = true
var runtime_data = {}
var north = Vector3(-1,-1,-1)

func _ready():
	for value in COLOR_VALUES:
		palette.append(Color(value))
	palette.append(Color.white)
	var config = ConfigFile.new()
	config.load("user://studio.cfg")
	theme_id = int(clamp(config.get_value("ui","theme",0),0,2))
	font_scale = float(clamp(config.get_value("ui","scale",1.0),0.9,1.35))
	recent = config.get_value("files","recent",[])
	recent_colors = config.get_value("palette","recent",[])
	custom_colors = config.get_value("palette","custom",[])
	OS.min_window_size = Vector2(960,650)
	Engine.target_fps = 60
	build_ui()
	for key in workspace.orbit.options:
		workspace.orbit.options[key] = config.get_value("camera",key,workspace.orbit.options[key])
	change_font(font_scale*100)
	var args = OS.get_cmdline_args()
	if "--clean-demo" in args or not load_file(START_PATH,false):
		demo()
	if "--screenshot" in args or "--screenshot-and-quit" in args:
		call_deferred("capture_screenshot",false)
	OS.window_minimized = false
	ui_ready = true

func panel(parent, minimum = 0):
	var outer = PanelContainer.new()
	outer.rect_min_size.x = minimum
	parent.add_child(outer)
	var inner = VBoxContainer.new()
	outer.add_child(inner)
	return inner

func label(parent, title):
	var node = Label.new()
	node.text = title
	parent.add_child(node)
	return node

func row(parent):
	var result = HBoxContainer.new()
	parent.add_child(result)
	return result

func button(parent, title, action, bind = [], tip = ""):
	var node = Button.new()
	node.text = title
	node.hint_tooltip = tip if tip != "" else title
	node.connect("pressed",self,action,bind)
	parent.add_child(node)
	return node

func choice(parent, titles, method):
	var node = OptionButton.new()
	for title in titles:
		node.add_item(title)
	node.connect("item_selected",self,method)
	parent.add_child(node)
	return node

func menu(parent, title, items, method):
	var node = MenuButton.new()
	node.text = title
	parent.add_child(node)
	for i in range(items.size()):
		node.get_popup().add_item(items[i],i)
	node.get_popup().connect("id_pressed",self,method)
	return node

func build_ui():
	backdrop = ColorRect.new()
	backdrop.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var margin = MarginContainer.new()
	margin.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	for edge in ["left","right","top","bottom"]:
		margin.add_constant_override("margin_"+edge,8)
	add_child(margin)
	var layout = VBoxContainer.new()
	margin.add_child(layout)
	var heading = row(panel(layout))
	toolbar = heading
	var brand = label(heading,"VOXEL STUDIO 4.0")
	brand.rect_min_size.x = 150
	menu(heading,"Файл",["Новая модель","Открыть…","Сохранить","Сохранить как…","Недавние проекты…" ,"Восстановить автосохранение","Экспорт OBJ…","Экспорт PNG…","Экспорт VOX…"],"file_menu")
	menu(heading,"Правка",["Отменить","Повторить","Копировать","Вставить","Удалить выделение","Инвертировать объём","Заменить цвет","Отразить по X","Отразить по Y","Отразить по Z","Повернуть 90°","Повернуть 180°","Повернуть 270°","Увеличить ×2","Уменьшить ×0,5","Инвертировать выделение"],"edit_menu")
	menu(heading,"Вид",["Кадрировать сцену","Сброс камеры","Боковые панели","На весь экран","Статистика","Сетка","Тени"],"view_menu")
	menu(heading,"Проект",["Открыть демонстрацию","Настройки…","Пример · Дом в саду","Пример · Башня кодом","Пример · Монетный маршрут"],"project_menu")
	button(heading,"Справка","help")
	var spring = Control.new()
	spring.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(spring)
	button(heading,"Сохранить","file_menu",[2],"Сохранить проект · Ctrl+S")
	var main = row(layout)
	main_row = main
	main.size_flags_vertical = SIZE_EXPAND_FILL
	sidebar = panel(main,145)
	label(sidebar,"ИНСТРУМЕНТЫ")
	for entry in TOOL_LIST:
		var control = button(sidebar,entry[1],"activate",[entry[0]])
		control.toggle_mode = true
		tools[entry[0]] = control
		var keys = {"brush":"ЛКМ", "erase":"Shift + ЛКМ", "select":"Два угла области", "extrude":"Нажмите на грань"}
		control.hint_tooltip = entry[1] + (" · " + keys[entry[0]] if keys.has(entry[0]) else "")
	var side_commands = menu(sidebar,"Преобразования",["Сдвиг X+","Сдвиг X−","Сдвиг Y+","Сдвиг Y−","Сдвиг Z+","Сдвиг Z−","Снять выделение"],"move_menu")
	side_commands.size_flags_horizontal = SIZE_FILL
	var center = VBoxContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	main.add_child(center)
	var navigation = row(panel(center))
	scene_controls = navigation.get_parent().get_parent()
	label(navigation,"СЦЕНА")
	view_options = choice(navigation,["Перспектива","Изометрия","Сверху","Спереди","Сзади","Слева","Справа"],"set_view")
	button(navigation,"Фокус","focus_all",[],"Кадрировать модель · F")
	choice(navigation,["Материал","Каркас","Воксели"],"set_render")
	var cube = MenuButton.new()
	cube.text = "Виды"
	cube.hint_tooltip = "Навигация по ортогональным видам"
	navigation.add_child(cube)
	for i in range(view_options.get_item_count()):
		cube.get_popup().add_item(view_options.get_item_text(i),i)
	cube.get_popup().connect("id_pressed",self,"set_view")
	workspace = Workspace.new()
	workspace.volume = volume
	workspace.palette = palette
	workspace.size_flags_vertical = SIZE_EXPAND_FILL
	center.add_child(workspace)
	workspace.connect("clicked",self,"click")
	workspace.connect("moved",self,"hover")
	workspace.connect("drag_finished",self,"commit")
	workspace.connect("stroke",self,"stroke")
	inspector = panel(main,180)
	label(inspector,"РАБОЧИЙ ОБЪЁМ")
	dimensions = choice(inspector,["16 × 16 × 16","32 × 32 × 32","64 × 64 × 64","128 × 128 × 128"],"change_size")
	dimensions.select(1)
	label(inspector,"Горизонтальный срез")
	slice = slider(inspector,-1,31,1,-1,"set_slice")
	label(inspector,"−1 показывает все слои")
	label(inspector,"СИММЕТРИЯ")
	for axis in range(3):
		var line = row(inspector)
		var check = CheckBox.new()
		check.text = ["X","Y","Z"][axis]
		check.connect("toggled",self,"symmetry_changed",[axis])
		line.add_child(check)
		slider(line,0,128,1,16,"pivot_changed",[axis])
	label(inspector,"УПРАВЛЕНИЕ")
	choice(inspector,["Правка (ЛКМ)","Вращение (ЛКМ)","Панорама (ЛКМ)"],"alternate")
	button(inspector,"Точка вращения","set_pivot",[],"Наведите на клетку и нажмите P")
	button(inspector,"Настройки","make_settings")
	var bottom = panel(layout)
	var bottom_row = row(bottom)
	label(bottom_row,"ПАЛИТРА")
	menu(bottom_row,"Цвета",["Стандартная","Океан","Лес","Закат","Пользовательская","История"],"show_palette")
	color_picker = ColorPickerButton.new()
	color_picker.color = palette[editor.color]
	color_picker.rect_min_size.x = 46
	color_picker.hint_tooltip = "Пользовательский цвет RGB и HEX"
	color_picker.connect("color_changed",self,"custom_color")
	color_picker.connect("popup_closed",self,"save_settings")
	bottom_row.add_child(color_picker)
	swatches = GridContainer.new()
	swatches.columns = 16
	swatches.size_flags_horizontal = SIZE_EXPAND_FILL
	bottom_row.add_child(swatches)
	show_palette(0)
	status = row(panel(layout))
	message = label(status,"Готово")
	message.size_flags_horizontal = SIZE_EXPAND_FILL
	statistics = label(status,"")
	file_popup = FileDialog.new()
	file_popup.access = FileDialog.ACCESS_FILESYSTEM
	file_popup.rect_min_size = Vector2(680,460)
	file_popup.connect("file_selected",self,"file_selected")
	add_child(file_popup)
	activate("brush")

func slider(parent, minimum, maximum, step, value, method, args = []):
	var node = SpinBox.new()
	node.min_value = minimum
	node.max_value = maximum
	node.step = step
	node.value = value
	node.size_flags_horizontal = SIZE_EXPAND_FILL
	node.connect("value_changed",self,method,args)
	parent.add_child(node)
	return node

func apply_theme():
	var scheme = [style.DARK,style.LIGHT,style.CONTRAST][theme_id]
	backdrop.color = Color(scheme[0])
	theme = style.create(theme_id)
	if font_source != null:
		theme.default_font = font_source

func make_settings():
	if is_instance_valid(settings):
		settings.popup_centered()
		return
	settings = AcceptDialog.new()
	settings.window_title = "Настройки редактора"
	add_child(settings)
	var form = panel(settings)
	var appearance = row(form)
	label(appearance,"Тема")
	choice(appearance,["Тёмная","Светлая","Высокий контраст"],"change_theme").select(theme_id)
	label(appearance,"Шрифт, %")
	slider(appearance,90,135,5,font_scale*100,"change_font")
	for entry in [["invert_x","Инверсия горизонтали"],["invert_y","Инверсия вертикали"],["invert_zoom","Инверсия масштабирования"]]:
		var check = CheckButton.new()
		check.text = entry[1]
		check.pressed = workspace.orbit.options[entry[0]]
		check.connect("toggled",self,"camera_setting",[entry[0]])
		form.add_child(check)
	for entry in [["sensitivity","Чувствительность",0.15,3.0,0.05],["rotation","Скорость вращения",0.15,3.0,0.05],["pan","Скорость панорамирования",0.15,3.0,0.05],["smooth","Плавность (0 — отключить)",0,30,1]]:
		var field = row(form)
		label(field,entry[1]).size_flags_horizontal = SIZE_EXPAND_FILL
		slider(field,entry[2],entry[3],entry[4],workspace.orbit.options[entry[0]],"camera_setting",[entry[0]])
	var performance = row(form)
	label(performance,"Графика")
	choice(performance,["Слабый ПК · 30 FPS","Стандартный · 60 FPS","Высокий · 120 FPS"],"quality").select(1)
	settings.popup_centered(Vector2(400,370))

func change_theme(value):
	theme_id = value
	apply_theme()
	save_settings()

func change_font(value):
	font_scale = value/100.0
	var face = DynamicFont.new()
	var path = "res://assets/fonts/Studio.ttf"
	if ResourceLoader.exists(path):
		face.font_data = load(path)
		face.size = int(14 * font_scale)
		font_source = face
	apply_theme()
	save_settings()

func camera_setting(value, key):
	workspace.orbit.options[key] = value
	save_settings()

func save_settings():
	var config = ConfigFile.new()
	config.set_value("ui","theme",theme_id)
	config.set_value("ui","scale",font_scale)
	config.set_value("files","recent",recent)
	config.set_value("palette","recent",recent_colors)
	config.set_value("palette","custom",custom_colors)
	for key in workspace.orbit.options:
		config.set_value("camera",key,workspace.orbit.options[key])
	config.save("user://studio.cfg")

func quality(index):
	Engine.target_fps = [30,60,120][index]
	workspace.light.shadow_enabled = index != 0
	workspace.camera.far = [150,260,430][index]

func activate(id):
	editor.active_tool = id
	editor.anchor = north
	for key in tools:
		tools[key].set_pressed_no_signal(key == id)
	workspace.show_bounds(editor.low(),editor.selection[0]+editor.selection[1]-editor.low() if editor.selection.size() == 2 else north)

func set_view(index):
	workspace.orbit.mode = index
	view_options.select(index)

func set_render(index):
	workspace.render_mode = index
	workspace.rebuild_all()

func change_size(index):
	var next = [16,32,64,128][index]
	for cell in volume.cells():
		if max(cell.x,max(cell.y,cell.z)) >= next:
			dimensions.select([16,32,64,128].find(volume.limit))
			tell("Сначала перенесите воксели внутрь меньшего объёма")
			return
	volume.limit = next
	slice.max_value = next-1
	workspace.reset_grid()
	focus_all()
	changed = true

func set_slice(value):
	workspace.layer = int(value)
	workspace.rebuild_all()

func alternate(index):
	workspace.alternate = index

func symmetry_changed(value, axis):
	editor.symmetry[axis] = value
	workspace.show_symmetry(editor.symmetry,editor.pivots)

func pivot_changed(value, axis):
	editor.pivots[axis] = int(value)
	workspace.show_symmetry(editor.symmetry,editor.pivots)

func set_pivot():
	if volume.inside(editor.cursor):
		workspace.orbit.center = editor.cursor+Vector3.ONE*0.5
	else:
		tell("Наведите курсор на клетку и нажмите P")

func focus_all():
	workspace.focus_scene()

func show_palette(index):
	for node in swatches.get_children():
		swatches.remove_child(node)
		node.queue_free()
	var choices = COLOR_VALUES
	if index in [1,2,3]:
		choices = THEMES[index-1]
	elif index == 4:
		choices = custom_colors
	elif index == 5:
		choices = recent_colors
	for hex in choices:
		var swatch = button(swatches,"","pick_hex",[hex],"#"+hex)
		swatch.rect_min_size = Vector2(19,18)
		for state in ["normal","hover","pressed"]:
			swatch.add_stylebox_override(state,style.box(Color(hex),Color.white if state != "normal" else Color.transparent,4,0))
	if choices.empty():
		label(swatches,"Пока нет цветов")

func pick_hex(hex):
	var shade = Color(hex)
	if not palette.has(shade):
		if palette.size() >= 256:
			tell("В проекте уже 255 цветов")
			return
		palette.append(shade)
		changed = true
	pick_color(palette.find(shade))
	save_settings()

func pick_color(id):
	editor.color = id
	color_picker.color = palette[id]
	var hex = palette[id].to_html(false)
	add_color_to_recent(recent_colors,hex)
	tell("Цвет  #"+hex.to_upper())

func add_color_to_recent(list,hex):
	list.erase(hex)
	list.push_front(hex)
	if list.size() > 32:
		list.pop_back()

func custom_color(color):
	color.a = 1.0
	var hex = color.to_html(false)
	add_color_to_recent(recent_colors,hex)
	add_color_to_recent(custom_colors,hex)
	if not palette.has(color):
		if palette.size() >= 256:
			tell("В проекте уже 255 цветов")
			return
		palette.append(color)
	editor.color = palette.find(color)
	changed = true

func hover(hit, point):
	editor.cursor = hit.cell if not hit.empty() else point
	if editor.anchor.x >= 0:
		workspace.show_bounds(editor.anchor,editor.cursor)

func stroke(hit,point,erase):
	if editor.active_tool in ["brush","paint","erase"] or erase:
		click(hit,point,erase)

func click(hit, point, erase):
	var active_tool = "erase" if erase else editor.active_tool
	var cell = hit.cell if not hit.empty() else point
	if active_tool == "brush":
		editor.paint(volume,history,[point],editor.color)
	elif active_tool == "erase" and not hit.empty():
		editor.paint(volume,history,[cell],0)
	elif active_tool == "paint" and not hit.empty():
		editor.paint(volume,history,[cell],editor.color)
	elif active_tool == "pick" and not hit.empty():
		pick_color(hit.material)
	elif active_tool == "fill" and not hit.empty():
		editor.paint(volume,history,editor.shapes.flood(volume,cell),editor.color)
	elif active_tool == "extrude" and not hit.empty():
		var targets = editor.shapes.extrusion(volume,cell,hit.normal)
		editor.paint(volume,history,targets,hit.material)
	elif active_tool in MULTI and volume.inside(cell):
		if editor.anchor.x < 0:
			editor.anchor = cell
			workspace.show_bounds(cell,cell)
			tell("Выберите второй угол")
		else:
			if active_tool == "select":
				editor.selection = [editor.anchor,cell]
				editor.selection_inverted = false
				workspace.show_bounds(editor.anchor,cell)
			else:
				var points = editor.shapes.shape(active_tool,editor.anchor,cell)
				if not editor.paint(volume,history,points,editor.color) or points.empty():
					tell("Область слишком велика")
				workspace.show_bounds(north,north)
			editor.anchor = north

func commit():
	if history.commit():
		changed = true

func edit_menu(id):
	match id:
		0: changed = history.undo(volume) or changed
		1: changed = history.redo(volume) or changed
		2:
			if editor.copy(volume):
				tell("Воксели скопированы")
		3:
			if not editor.paste(volume,history):
				tell("Вставка выходит за границы или буфер пуст")
		4:
			for cell in editor.selected(volume):
				history.set_cell(volume,cell,0)
		5:
			if editor.selection.size() == 2:
				var points = editor.shapes.shape("box",editor.selection[0],editor.selection[1])
				for cell in points:
					history.set_cell(volume,cell,0 if volume.get_cell(cell) else editor.color)
			else:
				tell("Выберите объём двумя щелчками")
		6:
			var old = volume.get_cell(editor.cursor)
			if old:
				var used = volume.cells()
				for cell in used:
					if used[cell] == old:
						history.set_cell(volume,cell,editor.color)
			else:
				tell("Наведите на воксель заменяемого цвета")
		7,8,9: transform_selection("mirror",Vector3(id-7,0,0))
		10,11,12: transform_selection("rotate",Vector3(0,id-9,0))
		13,14: transform_selection("scale",Vector3(0,2 if id == 13 else 0.5,0))
		15:
			if not editor.selection.empty():
				editor.selection_inverted = not editor.selection_inverted
				tell("Выбраны воксели вне рамки" if editor.selection_inverted else "Выбраны воксели внутри рамки")
	commit()

func transform_selection(operation, parameters):
	if editor.transform_cells(volume,history,operation,parameters):
		workspace.show_bounds(north,north)
	else:
		tell("Нет вокселей для операции или результат выходит за границы")

func move_menu(id):
	if id == 6:
		editor.selection.clear()
		editor.selection_inverted = false
		workspace.show_bounds(north,north)
	else:
		transform_selection("move",[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD][id])
		commit()

func view_menu(id):
	match id:
		0: focus_all()
		1:
			workspace.orbit.yaw = 0.72
			workspace.orbit.pitch = 0.57
			set_view(0)
			focus_all()
		2:
			show_panels = not show_panels
			sidebar.visible = show_panels
			inspector.visible = show_panels
		3: OS.window_fullscreen = not OS.window_fullscreen
		4: diagnostics = not diagnostics
		5: workspace.grid.visible = not workspace.grid.visible
		6: workspace.light.shadow_enabled = not workspace.light.shadow_enabled

func project_menu(id):
	if id == 0:
		backup_before_new()
		demo()
	elif id == 1:
		make_settings()
	else:
		backup_before_new()
		var files = ["garden","algorithm_tower","coin_circuit"]
		if not load_file("res://examples/"+files[id-2]+".voxelproject",false):
			tell("Не удалось открыть встроенный пример")
		else:
			tell(["Дом в саду","Башня кодом","Монетный маршрут"][id-2])

func help():
	var dialog = AcceptDialog.new()
	dialog.window_title = "Справка по редактору"
	dialog.dialog_text = "ЛКМ — инструмент. ПКМ — орбита. Средняя кнопка — панорама. Колесо — приближение.\nShift + ЛКМ — удалить. F — кадрировать. P — установить точку вращения.\nCtrl+Z / Ctrl+Y — отменить / повторить. Ctrl+C / Ctrl+V — копировать / вставить.\nCtrl+S — сохранить. Delete — удалить выделенные воксели. F11 — полный экран.\n\nУ фигур два щелчка: начальная и конечная клетка. Срез выбирает рабочую высоту."
	add_child(dialog)
	dialog.connect("popup_hide",dialog,"queue_free")
	dialog.popup_centered()

func tell(value):
	message.text = value

func _unhandled_key_input(event):
	if not event.pressed or event.echo:
		return
	if event.control:
		match event.scancode:
			KEY_Z: edit_menu(0)
			KEY_Y: edit_menu(1)
			KEY_C: edit_menu(2)
			KEY_V: edit_menu(3)
			KEY_S: file_menu(2)
			KEY_O: file_menu(1)
	else:
		match event.scancode:
			KEY_F: focus_all()
			KEY_P: set_pivot()
			KEY_DELETE:
				if not editor.selection.empty():
					edit_menu(4)
			KEY_F1: help()
			KEY_F11: view_menu(3)
			KEY_ESCAPE: activate("brush")

func file_menu(id):
	match id:
		0:
			backup_before_new()
			replace_content()
			tell("Новая модель")
		1: choose_file("open","*.voxelproject ; Проект")
		2:
			if active_path != "":
				save_file(active_path)
			else:
				choose_file("save","*.voxelproject ; Проект")
		3: choose_file("save","*.voxelproject ; Проект")
		4:
			show_recent()
		5:
			if not load_file(START_PATH,false):
				tell("Автосохранение отсутствует или повреждено")
		6: choose_file("obj","*.obj ; Wavefront OBJ")
		7: choose_file("png","*.png ; Изображение")
		8: choose_file("vox","*.vox ; MagicaVoxel")

func show_recent():
	if is_instance_valid(recent_popup):
		recent_popup.queue_free()
	recent_popup = AcceptDialog.new()
	recent_popup.window_title = "Недавние проекты"
	add_child(recent_popup)
	var list = ItemList.new()
	list.rect_min_size = Vector2(504,200)
	for file in recent:
		list.add_item(file)
	list.connect("item_activated",self,"open_recent")
	recent_popup.add_child(list)
	recent_popup.popup_centered(Vector2(535,245))

func open_recent(index):
	if index >= 0 and index < recent.size():
		recent_popup.hide()
		load_file(recent[index])

func choose_file(action, filter):
	file_action = action
	file_popup.clear_filters()
	file_popup.add_filter(filter)
	file_popup.mode = FileDialog.MODE_OPEN_FILE if action == "open" else FileDialog.MODE_SAVE_FILE
	file_popup.current_file = ""
	file_popup.popup_centered_ratio(0.75)

func file_selected(path):
	match file_action:
		"open": load_file(path)
		"save": save_file(path if path.ends_with(".voxelproject") else path+".voxelproject")
		"obj":
			path = path if path.ends_with(".obj") else path+".obj"
			export_obj(path)
		"png":
			path = path if path.ends_with(".png") else path+".png"
			capture_screenshot(true,path)
		"vox":
			path = path if path.ends_with(".vox") else path+".vox"
			tell("VOX сохранён" if storage.vox(path,volume,palette) else "Не удалось сохранить VOX")

func export_obj(path):
	var old_layer = workspace.layer
	var old_mode = workspace.render_mode
	workspace.layer = -1
	workspace.render_mode = 0
	workspace.rebuild_all()
	for chunk in volume.dirty.keys():
		workspace.build_chunk(chunk)
	volume.dirty.clear()
	var ok = storage.obj(path,workspace.meshes)
	workspace.layer = old_layer
	workspace.render_mode = old_mode
	workspace.rebuild_all()
	tell("OBJ сохранён" if ok else "Не удалось сохранить OBJ")

func snapshot():
	var hex = []
	for color in palette:
		hex.append(color.to_html(false))
	return {"format":"VoxelStudio","version":1,"size":volume.limit,"cells":volume.rows(),"palette":hex,"layers":volume.layers.metadata(),"game":runtime_data}

func save_file(path):
	var error = storage.write(path,snapshot())
	if error != "":
		tell(error)
		return
	active_path = path
	changed = false
	storage.write(START_PATH,snapshot())
	register_recent(path)
	tell("Сохранено · "+path.get_file())

func register_recent(path):
	recent.erase(path)
	recent.push_front(path)
	if recent.size() > 8:
		recent.pop_back()
	save_settings()

func load_file(path, remember = true):
	var data = storage.read(path)
	if data.empty():
		if remember:
			tell("Не удалось открыть проект")
		return false
	replace_content(int(data.size))
	var stored_palette = data.get("palette",[])
	if typeof(stored_palette) == TYPE_ARRAY and stored_palette.size() >= 33 and stored_palette.size() <= 256:
		for i in range(stored_palette.size()):
			if typeof(stored_palette[i]) == TYPE_STRING:
				var text = stored_palette[i]
				var tint = Color(text.substr(0,6)) if i > 0 else Color.transparent
				if text.length() == 8 and i > 0:
					tint.a = ("0x"+text.substr(6,2)).hex_to_int()/255.0
				if i < palette.size():
					palette[i] = tint
				else:
					palette.append(tint)
	volume.populate(data.cells)
	volume.layers.load_data(data.get("layers",{}),volume)
	runtime_data = data.get("game",{})
	if typeof(runtime_data) != TYPE_DICTIONARY:
		runtime_data = {}
	workspace.rebuild_all()
	focus_all()
	if remember:
		active_path = path
		register_recent(path)
	tell("Открыт проект · "+path.get_file() if remember else "Восстановлено автосохранение")
	return true

func backup_before_new():
	if changed:
		storage.write(START_PATH,snapshot())

func replace_content(size = 32):
	volume.reset()
	volume.limit = size
	palette.resize(1)
	for value in COLOR_VALUES:
		palette.append(Color(value))
	palette.append(Color.white)
	history = History.new()
	editor.selection.clear()
	editor.selection_inverted = false
	editor.anchor = north
	active_path = ""
	runtime_data = {}
	changed = false
	dimensions.select([16,32,64,128].find(size))
	slice.max_value = size-1
	slice.value = -1
	workspace.show_bounds(north,north)
	workspace.reset_grid()
	focus_all()

func demo():
	replace_content()
	var base = Vector3(12,1,12)
	for z in range(-4,12):
		for x in range(-4,12):
			volume.set_cell(base+Vector3(x,-1,z),28 if (x+z)%4 == 0 else 27)
	for y in range(3):
		for z in range(8):
			for x in range(8):
				if x in [0,7] or z in [0,7]:
					if not (z == 7 and x in [3,4]):
						volume.set_cell(base+Vector3(x,y,z),23 if y != 1 else 24)
	for height in range(5):
		for z in range(-1,9):
			for x in [height-1,8-height]:
				volume.set_cell(base+Vector3(x,3+height,z),18 if height%2 == 0 else 17)
	for pos in [Vector3(-3,0,2),Vector3(10,0,7)]:
		for y in range(4):
			volume.set_cell(base+pos+Vector3.UP*y,24)
		for offset in editor.shapes.shape("sphere",Vector3(-2,2,-2),Vector3(2,6,2)):
			volume.set_cell(base+pos+offset,25 if int(offset.y)%2 == 0 else 26)
	focus_all()
	tell("Демонстрационная модель · Дом в саду")

func capture_screenshot(only_model, path = "user://VoxelStudio.png"):
	yield(get_tree().create_timer(1.25),"timeout")
	while not volume.dirty.empty():
		yield(VisualServer,"frame_post_draw")
	yield(VisualServer,"frame_post_draw")
	print("RENDER ",Engine.get_frames_per_second()," FPS; ",OS.window_size)
	var source = workspace.view if only_model else get_viewport()
	var image = source.get_texture().get_data()
	image.flip_y()
	var result = image.save_png(path)
	print("PNG: ",ProjectSettings.globalize_path(path)," · ",result)
	if "--screenshot-and-quit" in OS.get_cmdline_args():
		get_tree().quit(result)
	tell("PNG сохранён" if result == OK else "Не удалось сохранить PNG")

func _process(delta):
	if not ui_ready:
		return
	total_time += delta
	stats_time += delta
	if total_time >= 20.0:
		total_time = 0.0
		if changed:
			storage.write(START_PATH,snapshot())
	if stats_time < 0.2:
		return
	stats_time = 0
	var faces = 0
	var quads = 0
	for entry in workspace.stats.values():
		faces += entry[0]
		quads += entry[1]
	var coordinates = "—"
	if volume.inside(editor.cursor):
		coordinates = "%d / %d / %d" % [editor.cursor.x,editor.cursor.y,editor.cursor.z]
	statistics.text = "XYZ %s   ·   %d вокс.   ·   %d чанков   ·   %d граней / %d прям.   ·   %.1f мс   ·   %d FPS" % [coordinates,volume.count,volume.chunks.size(),faces,quads,workspace.mesh_ms,Engine.get_frames_per_second()] if diagnostics else ""
