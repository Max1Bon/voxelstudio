extends Reference

const MAX_TOTAL = 95000
const COLORS = {"red":"ef6464","green":"6cae56","blue":"5596ff","yellow":"f2b84b","white":"ffffff","black":"192332","purple":"b494fa","orange":"faac5f"}
var edits = 0

func perform(studio, command, args):
	if command.empty():
		return ""
	if not command in ["cube","remove_cube","line","fill_box","sphere","clear"]:
		return "Команда доступна при запуске игры"
	if command == "clear":
		if edits + studio.volume.count > MAX_TOTAL:
			return "Слишком много изменений за один запуск"
		edits += studio.volume.count
		for cell in studio.volume.cells():
			studio.history.set_cell(studio.volume,cell,0)
		return ""
	var origin = Vector3(args[0],args[1],args[2])
	var points = [origin]
	match command:
		"remove_cube":
			studio.history.set_cell(studio.volume,origin,0)
			return ""
		"line":
			var end = Vector3(args[3],args[4],args[5])
			if (end-origin).length() > 225:
				return "Линия слишком длинная"
			points = studio.editor.shapes.line(origin,end)
		"fill_box":
			var size = Vector3(args[3],args[4],args[5])
			if min(size.x,min(size.y,size.z)) < 1 or max(size.x,max(size.y,size.z)) > 128:
				return "Размеры должны быть от 1 до 128"
			points = studio.editor.shapes.shape("box",origin,origin+size-Vector3.ONE)
		"sphere":
			if args[3] < 1 or args[3] > 20:
				return "Радиус должен быть от 1 до 20"
			var radius = Vector3.ONE*args[3]
			points = studio.editor.shapes.shape("sphere",origin-radius,origin+radius)
	if points.empty() or edits + points.size() > MAX_TOTAL:
		return "Слишком много изменений за один запуск"
	var hex = COLORS.get(args[-1].to_lower(),args[-1].trim_prefix("#"))
	if hex.length() != 6 or not hex.is_valid_hex_number(false):
		return "Используйте имя цвета или шесть цифр HEX"
	var color = Color(hex)
	if not studio.palette.has(color):
		if studio.palette.size() >= 256:
			return "Палитра заполнена"
		studio.palette.append(color)
	var material = studio.palette.find(color)
	edits += points.size()
	for cell in points:
		studio.history.set_cell(studio.volume,cell,material)
	return ""
