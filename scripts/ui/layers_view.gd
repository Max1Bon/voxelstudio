extends VBoxContainer

var studio
var list
var title
var shown
var locked

func _ready():
	studio.label(self,"СЛОИ МОДЕЛИ")
	list = ItemList.new()
	list.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(list)
	list.connect("item_selected",self,"select_layer")
	title = LineEdit.new()
	title.placeholder_text = "Имя слоя"
	title.connect("text_entered",self,"rename_layer")
	add_child(title)
	var properties = studio.row(self)
	shown = CheckBox.new()
	shown.text = "Видимый"
	shown.connect("toggled",self,"set_visible_layer")
	properties.add_child(shown)
	locked = CheckBox.new()
	locked.text = "Блокировка"
	locked.connect("toggled",self,"set_locked")
	properties.add_child(locked)
	var primary = studio.row(self)
	control(primary,"Создать","create_layer")
	control(primary,"Копировать","copy_layer")
	control(primary,"Удалить","delete_layer")
	var movement = studio.row(self)
	control(movement,"Выше","move_layer",[-1])
	control(movement,"Ниже","move_layer",[1])
	control(movement,"Объединить с основным","merge_layer")
	refresh()

func control(parent, text, method, args = []):
	var button = Button.new()
	button.text = text
	button.connect("pressed",self,method,args)
	parent.add_child(button)

func refresh():
	list.clear()
	var layers = studio.volume.layers
	for item in layers.items:
		list.add_item(("" if item.visible else "Скрытый · ")+item.name+(" · замок" if item.locked else ""))
		if item.id == layers.current:
			list.select(list.get_item_count()-1)
	var selected = layers.find_item(layers.current)
	title.text = selected.name
	shown.set_pressed_no_signal(selected.visible)
	locked.set_pressed_no_signal(selected.locked)

func select_layer(index):
	studio.volume.layers.current = studio.volume.layers.items[index].id
	refresh()

func renamed():
	refresh()
	studio.changed = true

func rename_layer(value):
	if not value.strip_edges().empty():
		studio.volume.layers.rename(value)
		renamed()

func create_layer():
	var layers = studio.volume.layers
	if layers.create("Слой %d" % layers.items.size()):
		renamed()
	else:
		studio.tell("Достигнут предел слоёв")

func set_visible_layer(value):
	var layers = studio.volume.layers
	layers.find_item(layers.current).visible = value
	studio.workspace.rebuild_all()
	renamed()

func set_locked(value):
	var layers = studio.volume.layers
	layers.find_item(layers.current).locked = value
	renamed()

func move_layer(direction):
	studio.volume.layers.move(direction)
	renamed()

func merge_layer():
	var layers = studio.volume.layers
	if layers.merge(0):
		studio.workspace.rebuild_all()
		renamed()

func copy_layer():
	var volume = studio.volume
	var layers = volume.layers
	var cells = volume.cells()
	var model = {}
	var low = volume.limit
	var high = 0
	for cell in cells:
		if layers.id_at(cell) == layers.current:
			model[cell] = cells[cell]
			low = min(low,cell.x)
			high = max(high,cell.x)
	if model.empty():
		create_layer()
		return
	var width = high-low+1
	var offset = width if high+width < volume.limit else -width
	for cell in model:
		var next = cell+Vector3.RIGHT*offset
		if not volume.inside(next) or volume.get_raw(next):
			studio.tell("Освободите место справа или слева от слоя")
			return
	var name = layers.find_item(layers.current).name
	if not layers.create(name+" · копия"):
		studio.tell("Достигнут предел слоёв")
		return
	for cell in model:
		studio.history.set_cell(volume,cell+Vector3.RIGHT*offset,model[cell])
	studio.commit()
	renamed()

func delete_layer():
	var layers = studio.volume.layers
	if layers.current == 0:
		studio.tell("Основной слой используется для несгруппированных вокселей")
		return
	var dialog = ConfirmationDialog.new()
	dialog.dialog_text = "Удалить выбранный слой и его воксели?"
	add_child(dialog)
	dialog.connect("confirmed",self,"confirm_delete")
	dialog.connect("popup_hide",dialog,"queue_free")
	dialog.popup_centered()

func confirm_delete():
	var volume = studio.volume
	var layers = volume.layers
	var id = layers.current
	for cell in layers.assignments.keys():
		if layers.assignments[cell] == id:
			volume.set_cell(cell,0,id,true)
	layers.items.erase(layers.find_item(id))
	layers.current = 0
	studio.history.past.clear()
	studio.history.future.clear()
	studio.history.pending.clear()
	renamed()
