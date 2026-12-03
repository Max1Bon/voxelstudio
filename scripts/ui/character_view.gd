extends VBoxContainer

const Rig = preload("res://scripts/animation/hero_rig.gd")
var studio
var part
var part_title
var pivot = []
var clip
var frame_list
var values = {}
var duration
var easing
var looping
var preview_box
var preview_root
var preview
var elapsed = 0.0

func _ready():
	studio.label(self,"ПЕРСОНАЖ · ЧАСТИ И АНИМАЦИЯ")
	var form = studio.row(self)
	part_title = LineEdit.new()
	part_title.placeholder_text = "Имя части"
	part_title.size_flags_horizontal = SIZE_EXPAND_FILL
	form.add_child(part_title)
	control(form,"Из выделения","create_part")
	var pivot_row = studio.row(self)
	studio.label(pivot_row,"Точка")
	for _axis in range(3):
		pivot.append(field(pivot_row,-128,128,0.5,0))
	var selectors = studio.row(self)
	clip = OptionButton.new()
	for item in Rig.CLIPS:
		clip.add_item(item)
	selectors.add_child(clip)
	clip.connect("item_selected",self,"refresh_frames")
	part = OptionButton.new()
	selectors.add_child(part)
	part.connect("item_selected",self,"refresh_frames")
	looping = CheckBox.new()
	looping.text = "Цикл"
	looping.connect("toggled",self,"set_loop")
	selectors.add_child(looping)
	for key in ["p","r","s"]:
		var line = studio.row(self)
		studio.label(line,{"p":"Положение","r":"Вращение","s":"Масштаб"}[key]).rect_min_size.x = 78
		values[key] = []
		for _axis in range(3):
			values[key].append(field(line,0.05 if key == "s" else -360,5 if key == "s" else 360,0.1,1 if key == "s" else 0))
	var synthesis = studio.row(self)
	studio.label(synthesis,"Секунды")
	duration = field(synthesis,0.05,30,0.05,0.5)
	easing = OptionButton.new()
	for item in ["Линейно","Плавно","Ступень"]:
		easing.add_item(item)
	synthesis.add_child(easing)
	frame_list = ItemList.new()
	frame_list.rect_min_size.y = 64
	frame_list.connect("item_selected",self,"select_frame")
	add_child(frame_list)
	var actions = studio.row(self)
	control(actions,"Кадр +","add_frame")
	control(actions,"Обновить","update_frame")
	control(actions,"Удалить","delete_frame")
	control(actions,"Просмотр","make_preview")
	var container = ViewportContainer.new()
	container.stretch = true
	container.rect_min_size.y = 124
	container.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(container)
	preview_box = Viewport.new()
	preview_box.own_world = true
	container.add_child(preview_box)
	preview_root = Spatial.new()
	preview_box.add_child(preview_root)
	var lighting = DirectionalLight.new()
	lighting.rotation_degrees = Vector3(-50,-30,0)
	preview_root.add_child(lighting)
	var environment = WorldEnvironment.new()
	var settings = Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("192534")
	settings.ambient_light_energy = 0.85
	settings.ambient_light_color = Color("c5d3eb")
	environment.environment = settings
	preview_root.add_child(environment)
	var camera = Camera.new()
	camera.current = true
	camera.fov = 43
	preview_root.add_child(camera)
	camera.look_at_from_position(Vector3(2.6,1.7,3.8),Vector3(0,0.78,0),Vector3.UP)
	refresh_parts()
	make_preview()

func control(parent,text,method):
	var button = Button.new()
	button.text = text
	button.connect("pressed",self,method)
	parent.add_child(button)

func field(parent,low,high,tick,value):
	var spin = SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = tick
	spin.value = value
	spin.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(spin)
	return spin

func numbers(fields):
	var result = []
	for field_value in fields:
		result.append(field_value.value)
	return result

func refresh_parts():
	var previous = part.get_item_text(part.selected) if part.get_item_count() else "Тело"
	part.clear()
	part.add_item("Тело")
	for item in studio.runtime_data.get("hero_parts",[]):
		part.add_item(item.name)
	for index in range(part.get_item_count()):
		if part.get_item_text(index) == previous:
			part.select(index)
	refresh_frames()

func selected_clip():
	return clip.get_item_text(clip.selected)

func selected_part():
	return part.get_item_text(part.selected)

func clip_data():
	var animations = studio.runtime_data.get("animations",{})
	return animations.get(selected_clip(),{"loop":true,"tracks":{}})

func save_clip(data):
	if not studio.runtime_data.has("animations"):
		studio.runtime_data.animations = {}
	studio.runtime_data.animations[selected_clip()] = data
	studio.changed = true

func refresh_frames(_index = -1):
	var data = clip_data()
	looping.set_pressed_no_signal(data.loop)
	frame_list.clear()
	var frames = data.tracks.get(selected_part(),[])
	var time = 0.0
	for frame in frames:
		frame_list.add_item("Кадр %d   ·   %.2f с" % [frame_list.get_item_count()+1,time])
		time += frame.duration

func set_loop(value):
	var data = clip_data()
	data.loop = value
	save_clip(data)

func create_part():
	var cells = studio.editor.selected(studio.volume)
	var origin = studio.runtime_data.get("hero_origin",[])
	var title = part_title.text.strip_edges().substr(0,34)
	if cells.empty() or origin.size() != 3 or studio.editor.selection.size() != 2 or title.empty() or title == "Тело":
		studio.tell("Назначьте героя, выделите часть и введите её имя")
		return
	var base = Vector3(origin[0],origin[1],origin[2])
	var coords = []
	for cell in studio.runtime_data.get("hero",[]):
		if cells.has(base+Vector3(cell[0],cell[1],cell[2])):
			coords.append([cell[0],cell[1],cell[2]])
	var parts = studio.runtime_data.get("hero_parts",[])
	if coords.empty() or parts.size() >= 20:
		studio.tell("Выделение не пересекает героя или достигнут предел частей")
		return
	for entry in parts:
		if entry.name == title:
			studio.tell("Часть с таким именем уже существует")
			return
	parts.append({"name":title,"pivot":numbers(pivot),"cells":coords})
	studio.runtime_data.hero_parts = parts
	studio.changed = true
	refresh_parts()
	part.select(part.get_item_count()-1)
	refresh_frames()
	make_preview()

func current_frame():
	return {"p":numbers(values.p),"r":numbers(values.r),"s":numbers(values.s),"duration":duration.value,"ease":easing.selected}

func alter_frame(mode):
	var data = clip_data()
	var frames = data.tracks.get(selected_part(),[])
	var selection = frame_list.get_selected_items()
	if mode == 0 and frames.size() < 128:
		frames.append(current_frame())
	elif not selection.empty():
		if mode == 1:
			frames[selection[0]] = current_frame()
		elif mode == 2:
			frames.remove(selection[0])
	data.tracks[selected_part()] = frames
	save_clip(data)
	refresh_frames()

func add_frame():
	alter_frame(0)

func update_frame():
	alter_frame(1)

func delete_frame():
	alter_frame(2)

func select_frame(index):
	var frame = clip_data().tracks[selected_part()][index]
	duration.value = frame.duration
	easing.select(frame.ease)
	for key in values:
		for axis in range(3):
			values[key][axis].value = frame[key][axis]

func make_preview():
	if is_instance_valid(preview):
		preview_root.remove_child(preview)
		preview.queue_free()
	preview = Rig.new()
	preview_root.add_child(preview)
	preview.build(studio.runtime_data,studio.palette)
	elapsed = 0

func _process(delta):
	if is_instance_valid(preview) and is_visible_in_tree():
		elapsed += delta
		preview.pose(selected_clip(),elapsed)
