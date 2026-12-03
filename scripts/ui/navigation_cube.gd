extends Control

signal view_selected(index)
const TOP = [Vector2(35,2),Vector2(67,19),Vector2(35,36),Vector2(3,19)]
const FRONT = [Vector2(3,19),Vector2(35,36),Vector2(35,66),Vector2(3,48)]
const SIDE = [Vector2(35,36),Vector2(67,19),Vector2(67,48),Vector2(35,66)]
var highlighted = -1

func _ready():
	rect_min_size = Vector2(70,70)
	hint_tooltip = "Верх / перед / справа. Двойной щелчок — изометрия"
	connect("mouse_exited",self,"clear_highlight")

func clear_highlight():
	highlighted = -1
	update()

func _draw():
	var font = get_font("font","Label")
	for i in range(3):
		var face = [TOP,FRONT,SIDE][i]
		var color = [Color("7ca7db"),Color("416890"),Color("315073")][i]
		if highlighted == i:
			color = color.lightened(0.23)
		draw_colored_polygon(PoolVector2Array(face),color)
		for edge in range(4):
			draw_line(face[edge],face[(edge+1)%4],Color("162636"),1.0,true)
		draw_string(font,[Vector2(22,24),Vector2(6,47),Vector2(37,47)][i],["Верх","Пер.","Прав."][i],Color.white)

func _gui_input(event):
	if event is InputEventMouse:
		highlighted = -1
		for i in range(3):
			if Geometry.is_point_in_polygon(event.position,PoolVector2Array([TOP,FRONT,SIDE][i])):
				highlighted = i
		update()
	if event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT and highlighted >= 0:
		emit_signal("view_selected",1 if event.doubleclick else [2,3,6][highlighted])
		accept_event()
