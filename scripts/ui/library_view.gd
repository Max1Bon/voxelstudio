extends VBoxContainer

const Library = preload("res://scripts/voxel/library.gd")
var catalog = Library.new()
var studio
var search
var category
var favorites
var entries
var selected = -1
var thumbnails = {}

class Thumb extends Control:
	var cells = {}
	var colors = []
	func _ready():
		rect_min_size = Vector2(140,126)
	func part(point):
		return Vector2((point.x-point.z)*5.0,(point.x+point.z)*2.5-point.y*4.8)
	func order(a,b):
		return a.x+a.z+a.y < b.x+b.z+b.y
	func _draw():
		if cells.empty():
			return
		var canvas = rect_size/2+Vector2(0,5)
		var coordinates = cells.keys()
		coordinates.sort_custom(self,"order")
		var min_pos = Vector2(1000,1000)
		var max_pos = Vector2(-1000,-1000)
		for point in coordinates:
			var iso = part(point)
			min_pos.x = min(min_pos.x,iso.x)
			min_pos.y = min(min_pos.y,iso.y)
			max_pos.x = max(max_pos.x,iso.x)
			max_pos.y = max(max_pos.y,iso.y)
		canvas -= (min_pos+max_pos)/2
		for point in coordinates:
			var p = canvas+part(point)
			var color = colors[cells[point]]
			var a = p+Vector2(0,-5)
			var b = p+Vector2(5,-2.5)
			var c = p+Vector2(0,0)
			var d = p+Vector2(-5,-2.5)
			draw_colored_polygon(PoolVector2Array([a,b,c,d]),color.lightened(0.20))
			draw_colored_polygon(PoolVector2Array([d,c,c+Vector2(0,5),d+Vector2(0,5)]),color.darkened(0.28))
			draw_colored_polygon(PoolVector2Array([c,b,b+Vector2(0,5),c+Vector2(0,5)]),color)

func _ready():
	search = LineEdit.new()
	search.placeholder_text = "Поиск модели"
	search.connect("text_changed",self,"refresh")
	add_child(search)
	var filters = HBoxContainer.new()
	add_child(filters)
	category = OptionButton.new()
	category.add_item("Все категории")
	for item in catalog.CATEGORIES:
		category.add_item(item)
	category.connect("item_selected",self,"refresh")
	filters.add_child(category)
	favorites = CheckBox.new()
	favorites.text = "Избранное"
	favorites.connect("toggled",self,"refresh")
	filters.add_child(favorites)
	entries = ItemList.new()
	entries.size_flags_vertical = SIZE_EXPAND_FILL
	entries.connect("item_selected",self,"select_model")
	entries.connect("item_activated",self,"insert_selected")
	add_child(entries)
	var preview = Thumb.new()
	preview.name = "Preview"
	add_child(preview)
	var actions = HBoxContainer.new()
	add_child(actions)
	for action in [["Вставить","insert_selected"],["★ Избранное","favorite"]]:
		var button = Button.new()
		button.text = action[0]
		button.connect("pressed",self,action[1])
		actions.add_child(button)
	refresh()

func refresh(_value = null):
	entries.clear()
	var saved = studio.runtime_data.get("favorites",[])
	for index in range(catalog.TITLES.size()):
		var title = catalog.TITLES[index]
		if category.selected != 0 and int(index/2) != category.selected-1:
			continue
		if favorites.pressed and not index in saved:
			continue
		if not search.text.empty() and title.to_lower().find(search.text.to_lower()) < 0:
			continue
		entries.add_item(("★  " if index in saved else "")+title)
		entries.set_item_metadata(entries.get_item_count()-1,index)
	if entries.get_item_count() > 0:
		entries.select(0)
		select_model(0)
	else:
		selected = -1
		get_node("Preview").cells = {}
		get_node("Preview").update()

func select_model(index):
	selected = entries.get_item_metadata(index)
	var preview = get_node("Preview")
	preview.cells = catalog.model(selected)
	preview.colors = studio.palette
	preview.update()

func insert_selected(_index = -1):
	if selected < 0:
		return
	var model = catalog.model(selected)
	var start = studio.editor.cursor
	if not studio.volume.inside(start):
		start = Vector3(studio.volume.limit/2-3,0,studio.volume.limit/2-3)
	for cell in model:
		if not studio.volume.inside(start+cell):
			studio.tell("Модель выходит за границы. Выберите другую клетку.")
			return
	for cell in model:
		studio.history.set_cell(studio.volume,start+cell,model[cell])
	studio.commit()
	studio.focus_all()

func favorite():
	if selected < 0:
		return
	var saved = studio.runtime_data.get("favorites",[])
	if selected in saved:
		saved.erase(selected)
	else:
		saved.append(selected)
	studio.runtime_data["favorites"] = saved
	studio.changed = true
	refresh()
