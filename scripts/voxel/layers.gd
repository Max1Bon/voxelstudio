extends Reference

const MAX_LAYERS = 32
var items = []
var assignments = {}
var current = 0

func _init():
	reset()

func reset():
	items = [{"id":0,"name":"Основной","visible":true,"locked":false}]
	assignments.clear()
	current = 0

func find_item(id):
	for item in items:
		if item.id == id:
			return item
	for item in items:
		if item.id == 0:
			return item
	return items[0]

func id_at(cell):
	return assignments.get(cell,0)

func can_edit(cell, exists):
	var layer = find_item(current)
	if layer.locked or not layer.visible:
		return false
	return not exists or id_at(cell) == current

func has_hidden():
	for item in items:
		if not item.visible:
			return true
	return false

func create(title):
	if items.size() >= MAX_LAYERS:
		return false
	var id = 1
	while find_item(id).id == id:
		id += 1
	items.append({"id":id,"name":title,"visible":true,"locked":false})
	current = id
	return true

func assign(cell,id):
	if id == 0:
		assignments.erase(cell)
	else:
		assignments[cell] = id

func rename(title):
	find_item(current).name = title.strip_edges().substr(0,48)

func move(direction):
	for index in range(items.size()):
		if items[index].id == current:
			var target = index+direction
			if target >= 0 and target < items.size():
				var swapped = items[target]
				items[target] = items[index]
				items[index] = swapped
			return

func merge(target):
	if current == 0 or current == target:
		return false
	for cell in assignments.keys():
		if assignments[cell] == current:
			assign(cell,target)
	items.erase(find_item(current))
	current = target
	return true

func metadata():
	var tags = []
	for cell in assignments:
		tags.append([int(cell.x),int(cell.y),int(cell.z),assignments[cell]])
	return {"items":items,"assignments":tags,"current":current}

func load_data(data,volume):
	reset()
	if typeof(data) != TYPE_DICTIONARY:
		return
	var restored = data.get("items",[])
	if typeof(restored) == TYPE_ARRAY:
		for item in restored:
			if typeof(item) != TYPE_DICTIONARY or typeof(item.get("id")) != TYPE_REAL or typeof(item.get("name")) != TYPE_STRING:
				continue
			var id = int(item.id)
			if id < 0 or id > 1024 or items.size() >= MAX_LAYERS or (id != 0 and find_item(id).id == id):
				continue
			var record = {"id":id,"name":item.name.substr(0,48),"visible":item.get("visible",true) == true,"locked":item.get("locked",false) == true}
			if id == 0:
				items[0] = record
			else:
				items.append(record)
	var tags = data.get("assignments",[])
	if typeof(tags) == TYPE_ARRAY:
		for tag in tags:
			if typeof(tag) == TYPE_ARRAY and tag.size() == 4:
				var point = Vector3(tag[0],tag[1],tag[2])
				var id = int(tag[3])
				if volume.get_raw(point) and find_item(id).id == id:
					assign(point,id)
	current = find_item(int(data.get("current",0))).id
