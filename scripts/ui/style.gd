extends Reference

const DARK = ["141820", "202630", "29313D", "E6EAF0", "9CA9BA", "5596FF", "38C9A0"]
const LIGHT = ["E6EBF4", "F5F7FC", "D6DFEC", "182437", "46556A", "225FB8", "116D59"]
const CONTRAST = ["000000", "111111", "2C2C2C", "FFFFFF", "E0E0E0", "A6D5FF", "69FFB9"]

func box(color, border = Color.transparent, radius = 5, padding = 6):
	var result = StyleBoxFlat.new()
	result.bg_color = color
	result.border_color = border
	result.set_border_width_all(1)
	result.set_corner_radius_all(radius)
	result.content_margin_left = padding
	result.content_margin_right = padding
	result.content_margin_top = padding
	result.content_margin_bottom = padding
	return result

func create(scheme):
	var colors = [DARK,LIGHT,CONTRAST][scheme]
	var theme = Theme.new()
	for kind in ["Button","OptionButton","MenuButton","CheckButton","CheckBox","Label","LineEdit","TextEdit","PopupMenu","ItemList","Tree","SpinBox","RichTextLabel"]:
		theme.set_color("font_color",kind,Color(colors[3]))
		theme.set_color("font_color_hover",kind,Color(colors[3]))
		theme.set_color("font_color_pressed",kind,Color(colors[6]))
		theme.set_color("font_color_focus",kind,Color(colors[3]))
		theme.set_color("font_color_selected",kind,Color(colors[3]))
		theme.set_color("font_color_disabled",kind,Color(colors[4]))
	for kind in ["Button","OptionButton","MenuButton"]:
		theme.set_stylebox("normal",kind,box(Color(colors[2])))
		theme.set_stylebox("hover",kind,box(Color(colors[2]),Color(colors[5])))
		theme.set_stylebox("pressed",kind,box(Color(colors[0]),Color(colors[6])))
		var focus = box(Color.transparent,Color(colors[5]))
		focus.draw_center = false
		theme.set_stylebox("focus",kind,focus)
	theme.set_stylebox("panel","PanelContainer",box(Color(colors[1]),Color(colors[2]),6,8))
	theme.set_stylebox("panel","PopupMenu",box(Color(colors[1]),Color(colors[2]),5))
	theme.set_stylebox("hover","PopupMenu",box(Color(colors[2])))
	theme.set_stylebox("normal","LineEdit",box(Color(colors[0]),Color(colors[2])))
	theme.set_stylebox("normal","TextEdit",box(Color(colors[0]),Color(colors[2])))
	theme.set_stylebox("bg","ItemList",box(Color(colors[0]),Color(colors[2])))
	theme.set_stylebox("selected","ItemList",box(Color(colors[2]),Color(colors[5])))
	theme.set_stylebox("selected_focus","ItemList",box(Color(colors[2]),Color(colors[5])))
	theme.set_constant("separation","VBoxContainer",5)
	theme.set_constant("separation","HBoxContainer",6)
	return theme
