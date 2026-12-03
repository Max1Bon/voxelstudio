extends VBoxContainer

const Machine = preload("res://scripts/interpreter/voxel_program.gd")
const Commands = preload("res://scripts/interpreter/model_commands.gd")
const EXAMPLE = "# Постройте башню в центре сцены\nfor y in range(10):\n    cube(16, y, 16, \"blue\")"
const BLOCKS = [["Начало","",Color("d4a539")],["Куб","cube(16, 0, 16, \"green\")",Color("337eb2")],["Удалить","remove_cube(16, 0, 16)",Color("9b4e5e")],["Линия","line(11, 0, 16, 21, 0, 16, \"orange\")",Color("337eb2")],["Объём","fill_box(10, 0, 10, 4, 3, 5, \"purple\")",Color("2e8b75")],["Сфера","sphere(18, 5, 16, 4, \"blue\")",Color("2e8b75")],["Очистить","clear()",Color("9b4e5e")]]
const RULE_BLOCKS = [["Событие","on_start",Color("d4a539")],["Очки","add_score(1)",Color("2e8b75")],["Урон","damage(1)",Color("9b4e5e")],["Лечение","heal(1)",Color("2e8b75")],["Дверь","open_door(\"exit\")",Color("2e8b75")],["Победа","win()",Color("2e8b75")],["Сообщение","send_message(\"готово\")",Color("497ca9")]]
var block_clipboard = []
var studio
var source
var graph
var pages
var report
var selected_block
var serial = 0
var machine = Machine.new()
var commands = Commands.new()
var running = false
var counter = 0.0
var initialized = false
var scope
var game_mode = false

func _ready():
	var actions = HBoxContainer.new()
	add_child(actions)
	action(actions,"Выполнить","run_all")
	action(actions,"Шаг","run_step")
	action(actions,"Стоп","stop")
	action(actions,"Справочник","help")
	scope = OptionButton.new()
	scope.add_item("Модель")
	scope.add_item("Правила игры")
	scope.connect("item_selected",self,"change_scope")
	add_child(scope)
	pages = TabContainer.new()
	pages.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(pages)
	source = TextEdit.new()
	source.name = "Учебный Python"
	source.show_line_numbers = true
	source.syntax_highlighting = true
	source.highlight_current_line = true
	source.connect("gui_input",self,"code_keys")
	for term in ["def","if","else","global","for","in","range","while","return"]:
		source.add_keyword_color(term,Color("d8a1fa"))
	for term in machine.COMMANDS:
		source.add_keyword_color(term,Color("65d9ad"))
	source.add_color_region("#","",Color("8da4bd"),true)
	source.add_color_region('"','"',Color("f4c77c"))
	pages.add_child(source)
	source.connect("text_changed",self,"save_text")
	var block_page = VBoxContainer.new()
	block_page.name = "Блоки"
	pages.add_child(block_page)
	var block_tools = HBoxContainer.new()
	block_page.add_child(block_tools)
	selected_block = OptionButton.new()
	for i in range(1,BLOCKS.size()):
		selected_block.add_item(BLOCKS[i][0])
	block_tools.add_child(selected_block)
	action(block_tools,"Добавить","add_from_picker")
	action(block_tools,"В код","generate")
	graph = GraphEdit.new()
	graph.size_flags_vertical = SIZE_EXPAND_FILL
	block_page.add_child(graph)
	graph.connect("connection_request",self,"link")
	graph.connect("disconnection_request",self,"unlink")
	graph.connect("delete_nodes_request",self,"remove_selected")
	graph.connect("copy_nodes_request",self,"copy_blocks")
	graph.connect("paste_nodes_request",self,"paste_blocks")
	graph.connect("duplicate_nodes_request",self,"duplicate_blocks")
	graph.right_disconnects = true
	report = Label.new()
	report.autowrap = true
	add_child(report)
	load_project()

func action(parent, title, function):
	var control = Button.new()
	control.text = title
	control.connect("pressed",self,function)
	parent.add_child(control)

func code_keys(event):
	if not (event is InputEventKey) or not event.pressed or event.control or event.alt:
		return
	if event.scancode in [KEY_ENTER,KEY_KP_ENTER]:
		var current = source.get_line(source.cursor_get_line()).substr(0,source.cursor_get_column())
		var whitespace = current.length()-current.strip_edges(true,false).length()
		var indent = whitespace + (4 if current.strip_edges().ends_with(":") else 0)
		source.insert_text_at_cursor("\n"+" ".repeat(indent))
		source.accept_event()
	elif event.scancode == KEY_TAB and not event.shift:
		source.insert_text_at_cursor("    ")
		source.accept_event()

func save_text():
	if initialized:
		studio.runtime_data["game_code" if game_mode else "code"] = source.text
		studio.changed = true

func change_scope(index):
	save_text()
	game_mode = index == 1
	load_project()

func load_project():
	initialized = false
	stop()
	var sample = "def on_coin_collected():\n    add_score(2)" if game_mode else EXAMPLE
	source.text = String(studio.runtime_data.get("game_code" if game_mode else "code",sample))
	graph.clear_connections()
	for node in graph.get_children():
		if node is GraphNode:
			graph.remove_child(node)
			node.queue_free()
	serial = 0
	var blocks = studio.runtime_data.get("rule_blocks" if game_mode else "blocks",[])
	for block in blocks:
		if typeof(block) == TYPE_ARRAY and block.size() == 5:
			add_block(int(block[1]),Vector2(block[2],block[3]),String(block[0]),String(block[4]))
	if not graph.has_node("start"):
		add_block(0,Vector2(35,72),"start","on_start" if game_mode else "")
	for connection in studio.runtime_data.get("rule_links" if game_mode else "links",[]):
		if typeof(connection) == TYPE_ARRAY and connection.size() == 2:
			link(connection[0],0,connection[1],0)
	initialized = true
	selected_block.clear()
	var options = block_options()
	for i in range(1,options.size()):
		selected_block.add_item(options[i][0])
	report.text = "Правила выполняются в игровом режиме" if game_mode else "Команды применяются к текущей модели"

func block_options():
	return RULE_BLOCKS if game_mode else BLOCKS

func add_block(kind, offset, identifier, argument):
	var options = block_options()
	if kind < 0 or kind >= options.size():
		return
	var block = GraphNode.new()
	block.name = identifier
	block.title = options[kind][0]
	block.offset = offset
	block.set_meta("kind",kind)
	block.show_close = kind != 0
	if kind != 0:
		block.connect("close_request",self,"remove_one",[block])
	var field = LineEdit.new()
	field.add_color_override("font_color",options[kind][2].lightened(0.35))
	field.text = argument
	field.editable = kind != 0 or game_mode
	field.rect_min_size.x = 205 if kind != 0 else 70
	if kind == 0 and not game_mode:
		field.text = "Когда запущено"
	block.add_child(field)
	block.set_slot(0,kind != 0,0,options[kind][2],true,0,options[kind][2])
	graph.add_child(block)
	field.connect("text_changed",self,"save_graph",[""])
	block.connect("offset_changed",self,"save_graph",["",""])
	serial += 1

func add_from_picker():
	if serial > 96:
		report.text = "В одной программе допустимо до 96 блоков"
		return
	var kind = selected_block.selected+1
	while graph.has_node("block_%d" % serial):
		serial += 1
	add_block(kind,graph.scroll_offset+Vector2(150+serial%5*35,70+serial%7*42),"block_%d" % serial,block_options()[kind][1])
	save_graph()

func link(from, from_port, to, to_port):
	if from == to or to == "start" or not graph.has_node(from) or not graph.has_node(to):
		return
	var chain = {}
	for connection in graph.get_connection_list():
		if connection.from == from or connection.to == to:
			report.text = "Сначала отсоедините существующую связь"
			return
		chain[connection.from] = connection.to
	var cursor = to
	while chain.has(cursor):
		cursor = chain[cursor]
		if cursor == from:
			report.text = "Соединение замкнуло бы цепочку"
			return
	graph.connect_node(from,from_port,to,to_port)
	save_graph()

func unlink(from, from_port, to, to_port):
	graph.disconnect_node(from,from_port,to,to_port)
	save_graph()

func remove_selected(nodes):
	for identifier in nodes:
		var block = graph.get_node_or_null(identifier)
		if block != null:
			remove_one(block)

func remove_one(node):
	if node.name == "start":
		return
	for connection in graph.get_connection_list():
		if connection.from == node.name or connection.to == node.name:
			graph.disconnect_node(connection.from,connection.from_port,connection.to,connection.to_port)
	graph.remove_child(node)
	node.queue_free()
	save_graph()

func save_graph(_first = "", _second = ""):
	if not initialized:
		return
	var blocks = []
	for node in graph.get_children():
		if node is GraphNode:
			blocks.append([node.name,node.get_meta("kind"),node.offset.x,node.offset.y,node.get_child(0).text])
	var links = []
	for connection in graph.get_connection_list():
		links.append([connection.from,connection.to])
	studio.runtime_data["rule_blocks" if game_mode else "blocks"] = blocks
	studio.runtime_data["rule_links" if game_mode else "links"] = links
	studio.changed = true

func copy_blocks():
	block_clipboard.clear()
	for node in graph.get_children():
		if node is GraphNode and node.selected and node.name != "start":
			block_clipboard.append([node.get_meta("kind"),node.offset,node.get_child(0).text])

func paste_blocks():
	for item in block_clipboard:
		if serial >= 96:
			break
		while graph.has_node("block_%d" % serial):
			serial += 1
		add_block(item[0],item[1]+Vector2(32,32),"block_%d" % serial,item[2])
	save_graph()

func duplicate_blocks():
	copy_blocks()
	paste_blocks()

func generate(run_blocks = false):
	var snippet = chain_code()
	if snippet.empty():
		return false
	if run_blocks:
		return begin(snippet)
	source.text += "\n\n# Цепочка блоков\n"+snippet
	save_text()
	pages.current_tab = 0
	return true

func chain_code():
	var chain = {}
	for connection in graph.get_connection_list():
		chain[connection.from] = connection.to
	var statements = PoolStringArray()
	var cursor = "start"
	while chain.has(cursor):
		cursor = chain[cursor]
		statements.append(graph.get_node(cursor).get_child(0).text)
	if statements.empty():
		report.text = "Соедините начало с командами"
		return ""
	if not game_mode:
		return statements.join("\n")
	var event_name = graph.get_node("start").get_child(0).text.strip_edges()
	var events = ["on_start","on_coin_collected","on_key","on_item","on_message","on_timer","on_contact"]
	if not event_name in events:
		report.text = "События: "+PoolStringArray(events).join(", ")
		return ""
	var parameters = "value" if event_name in ["on_key","on_item","on_message","on_contact"] else ""
	return "def %s(%s):\n    %s" % [event_name,parameters,statements.join("\n    ")]

func begin(text):
	commands.edits = 0
	if not machine.parse(text):
		report.text = machine.error
		source.cursor_set_line(max(0,machine.current_line-1))
		return false
	machine.start()
	return true

func run_all():
	stop()
	if game_mode:
		var script_code = chain_code() if pages.current_tab == 1 else source.text
		if script_code.empty():
			return
		if machine.parse(script_code):
			if pages.current_tab == 1:
				studio.preview_rules = script_code
			else:
				save_text()
			studio.toggle_game()
		else:
			report.text = machine.error
		return
	if pages.current_tab == 1:
		running = generate(true)
	else:
		running = begin(source.text)

func run_step():
	if game_mode:
		report.text = "Обработчики запускаются во время игры"
		return
	if running:
		running = false
	if machine.stack.empty():
		if not begin(source.text):
			return
	step()
	studio.commit()

func stop():
	if not machine.stack.empty():
		machine.stack.clear()
		studio.commit()
	running = false

func step():
	var next = machine.instruction()
	if machine.error != "":
		report.text = machine.error
		stop()
		return
	if next.empty():
		report.text = "Готово · инструкций: %d" % machine.steps
		running = false
		studio.commit()
		return
	var error = commands.perform(studio,next.command,next.args)
	if error != "":
		report.text = "Строка %d. %s" % [machine.current_line,error]
		stop()
		return
	report.text = "Строка %d · %s" % [machine.current_line,JSON.print(machine.variables)]

func _process(delta):
	if not running:
		return
	counter += delta
	if counter < 0.075:
		return
	counter = 0
	step()

func help():
	var dialog = AcceptDialog.new()
	dialog.window_title = "Учебное подмножество Python"
	dialog.dialog_text = "Поддерживаются целые числа, строки, переменные, +=, -=, +, −, *, %, if / else,\nfor … in range(n) / range(a, b), def, параметры и global. Отступ — 4 пробела.\n\ncube(x,y,z,color)  ·  remove_cube(x,y,z)\nline(x1,y1,z1,x2,y2,z2,color)  ·  fill_box(x,y,z,w,h,d,color)\nsphere(x,y,z,r,color)  ·  clear()\n\nЦвет: \"red\", \"green\", \"blue\" или HEX, например \"#74a4ff\".\nСтоп прерывает выполнение. Результат можно отменить."
	add_child(dialog)
	dialog.connect("popup_hide",dialog,"queue_free")
	dialog.popup_centered()
