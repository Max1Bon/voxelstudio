extends Reference

const COMMANDS = {"cube":4,"remove_cube":3,"line":7,"fill_box":7,"sphere":5,"clear":0,"add_score":1,"damage":1,"heal":1,"open_door":1,"win":0,"send_message":1}
const MAX_STEPS = 16000
const MAX_DEPTH = 12
const MAX_SOURCE = 24000
var code = []
var functions = {}
var stack = []
var variables = {}
var error = ""
var steps = 0
var current_line = 0
var pattern = RegEx.new()
var binary = RegEx.new()
var literal = RegEx.new()
var assignment = RegEx.new()
var loop = RegEx.new()
var declaration = RegEx.new()
var condition = RegEx.new()
var while_condition = RegEx.new()

func _init():
	pattern.compile("^([A-Za-z_][A-Za-z_0-9]*)\\s*\\((.*)\\)$")
	binary.compile("^([A-Za-z_][A-Za-z_0-9]*|-?[0-9]+)\\s*([+*%-])\\s*([A-Za-z_][A-Za-z_0-9]*|-?[0-9]+)$")
	literal.compile("^[A-Za-z_][A-Za-z_0-9]*$")
	assignment.compile("^([A-Za-z_][A-Za-z_0-9]*)\\s*(\\+=|-=|=)\\s*(.+)$")
	loop.compile("^for ([A-Za-z_][A-Za-z_0-9]*) in range\\((.+)\\):$")
	declaration.compile("^def ([A-Za-z_][A-Za-z_0-9]*)\\((.*)\\):$")
	condition.compile("^if (.+?)\\s*(==|!=|>=|<=|>|<)\\s*(.+):$")
	while_condition.compile("^while (.+?)\\s*(==|!=|>=|<=|>|<)\\s*(.+):$")

func fail(number, description):
	if error == "":
		error = "Строка %d. %s" % [number,description]

func parse(source):
	code = []
	stack = []
	functions = {}
	variables = {}
	steps = 0
	error = ""
	if source.length() > MAX_SOURCE:
		fail(1,"Текст слишком длинный")
		return false
	var levels = [code]
	var expected = false
	var previous_line = 1
	var lines = source.replace("\r","").split("\n")
	for index in range(lines.size()):
		var raw = lines[index]
		var line_text = raw.strip_edges()
		if line_text.empty() or line_text.begins_with("#"):
			continue
		var number = index+1
		var indent = raw.length()-raw.strip_edges(true,false).length()
		if indent % 4 != 0 or raw.begins_with("\t") or indent / 4 >= MAX_DEPTH:
			fail(number,"Используйте отступы из четырёх пробелов")
			break
		var depth = int(indent / 4)
		if expected and depth != levels.size()-1:
			fail(previous_line,"После двоеточия нужен вложенный блок")
			break
		if depth >= levels.size():
			fail(number,"Лишний отступ")
			break
		levels.resize(depth+1)
		var node = parse_line(line_text,number)
		if node.empty():
			break
		if node.kind == "def":
			if depth != 0 or COMMANDS.has(node.id) or functions.has(node.id):
				fail(number,"Имя функции занято или определение вложено")
				break
			functions[node.id] = node
		else:
			if node.kind == "else":
				var preceding = levels[depth].back() if not levels[depth].empty() else {}
				if preceding.get("kind") != "if" or preceding.has("other"):
					fail(number,"Иначе должно следовать за условием")
					break
				preceding.other = node.body
			else:
				levels[depth].append(node)
		expected = node.has("body")
		if expected:
			levels.append(node.body)
		previous_line = number
	if error == "" and expected:
		fail(previous_line,"После двоеточия нужен вложенный блок")
	return error == ""

func parse_line(value, number):
	var node = {"line":number}
	var found = loop.search(value)
	if found:
		return {"line":number,"kind":"for","id":found.get_string(1),"args":arguments(found.get_string(2)),"body":[]}
	found = condition.search(value)
	if found:
		return {"line":number,"kind":"if","left":found.get_string(1),"op":found.get_string(2),"right":found.get_string(3),"body":[]}
	found = while_condition.search(value)
	if found:
		return {"line":number,"kind":"while","left":found.get_string(1),"op":found.get_string(2),"right":found.get_string(3),"body":[]}
	if value in ["while True:","while False:"]:
		return {"line":number,"kind":"while","left":value.substr(6,value.length()-7),"op":"==","right":"True","body":[]}
	if value.begins_with("return "):
		return {"line":number,"kind":"return","value":value.substr(7)}
	found = declaration.search(value)
	if found:
		var params = arguments(found.get_string(2))
		for param in params:
			if not literal.search(param):
				fail(number,"Недопустимый параметр функции")
				return {}
		return {"line":number,"kind":"def","id":found.get_string(1),"args":params,"body":[]}
	if value == "else:":
		return {"line":number,"kind":"else","body":[]}
	if value.begins_with("global ") and literal.search(value.substr(7)):
		return {"line":number,"kind":"global","id":value.substr(7)}
	found = assignment.search(value)
	if found:
		return {"line":number,"kind":"assign","id":found.get_string(1),"op":found.get_string(2),"value":found.get_string(3)}
	found = pattern.search(value)
	if found:
		return {"line":number,"kind":"call","id":found.get_string(1),"args":arguments(found.get_string(2))}
	fail(number,"Конструкция не входит в учебное подмножество")
	return {}

func arguments(raw):
	var list = []
	var pending = ""
	var quote = ""
	for ch in raw:
		if ch == quote:
			quote = ""
		elif quote == "" and ch in ["'",'"']:
			quote = ch
		if ch == "," and quote == "":
			list.append(pending.strip_edges())
			pending = ""
		else:
			pending += ch
	if not pending.strip_edges().empty():
		list.append(pending.strip_edges())
	return list

func value(text, local):
	text = text.strip_edges()
	if text.is_valid_integer() and abs(int(text)) <= 1000000:
		return int(text)
	if text.length() >= 2 and text[0] in ["'",'"'] and text[-1] == text[0]:
		return text.substr(1,text.length()-2)
	if text in ["True","False"]:
		return int(text == "True")
	if local.has(text):
		return local[text]
	if variables.has(text):
		return variables[text]
	var found = binary.search(text)
	if found:
		var a = value(found.get_string(1),local)
		var b = value(found.get_string(3),local)
		if typeof(a) == TYPE_INT and typeof(b) == TYPE_INT:
			match found.get_string(2):
				"+": return int(clamp(a+b,-1000000,1000000))
				"-": return int(clamp(a-b,-1000000,1000000))
				"*": return int(clamp(a*b,-1000000,1000000))
				"%":
					if b != 0:
						return a % b
	fail(current_line,"Неизвестное значение или недопустимое выражение «%s»" % text)
	return null

func start():
	stack = [{"body":code,"index":0,"local":variables,"globals":{}}]
	steps = 0

func instruction():
	while not stack.empty() and error == "":
		var frame = stack.back()
		if frame.index >= frame.body.size():
			stack.pop_back()
			if frame.has("receiver") and not frame.receiver.empty():
				fail(current_line,"Использован результат функции без return")
				break
			if frame.has("loop") and frame.iteration+1 < frame.finish:
				frame.iteration += 1
				frame.local[frame.loop] = frame.iteration
				frame.index = 0
				stack.append(frame)
			else:
				continue
		if frame.body.empty():
			stack.pop_back()
			continue
		var node = frame.body[frame.index]
		frame.index += 1
		current_line = node.line
		steps += 1
		if steps > MAX_STEPS or stack.size() > MAX_DEPTH:
			fail(current_line,"Достигнут предел инструкций или глубины вызова")
			break
		match node.kind:
			"global":
				frame.globals[node.id] = true
			"assign":
				var target = variables if frame.globals.has(node.id) else frame.local
				if target.size() >= 128 and not target.has(node.id):
					fail(current_line,"Достигнут предел переменных")
					break
				var call = pattern.search(node.value)
				if call and node.op == "=" and functions.has(call.get_string(1)):
					var call_args = evaluate(arguments(call.get_string(2)),frame.local)
					invoke(call.get_string(1),call_args,{"target":target,"key":node.id})
					return {"command":"","args":[]}
				var next = value(node.value,frame.local)
				if node.op != "=":
					var old = value(node.id,frame.local)
					if typeof(old) != TYPE_INT or typeof(next) != TYPE_INT:
						fail(current_line,"Для += и -= нужны целые числа")
						break
					next = int(clamp(old+(next if node.op == "+=" else -next),-1000000,1000000))
				if error == "":
					target[node.id] = next
			"return":
				var returned = value(node.value,frame.local)
				var found = false
				for index in range(stack.size()-1,-1,-1):
					if stack[index].has("receiver"):
						var receiver = stack[index].receiver
						if not receiver.empty() and error.empty():
							receiver.target[receiver.key] = returned
						stack.resize(index)
						found = true
						break
				if not found:
					fail(current_line,"return допустим только внутри функции")
			"if","while":
				var left = value(node.left,frame.local)
				var right = value(node.right,frame.local)
				var verdict = false
				if typeof(left) != typeof(right):
					fail(current_line,"Сравниваемые значения должны иметь одинаковый тип")
				elif node.op == "==":
					verdict = left == right
				elif node.op == "!=":
					verdict = left != right
				elif typeof(left) == TYPE_INT:
					match node.op:
						">": verdict = left > right
						"<": verdict = left < right
						">=": verdict = left >= right
						"<=": verdict = left <= right
				else:
					fail(current_line,"Для сравнения порядка нужны целые числа")
				if node.kind == "while" and verdict:
					frame.index -= 1
				if verdict or node.has("other"):
					stack.append({"body":node.body if verdict else node.other,"index":0,"local":frame.local,"globals":frame.globals})
			"for":
				var args = evaluate(node.args,frame.local)
				if args.size() < 1 or args.size() > 2 or typeof(args[0]) != TYPE_INT or typeof(args[-1]) != TYPE_INT:
					fail(current_line,"range принимает одно или два целых числа")
					break
				var first = args[0] if args.size() == 2 else 0
				var finish = args[-1]
				if finish-first > 4096:
					fail(current_line,"В одном цикле допустимо до 4096 повторений")
					break
				if first < finish:
					frame.local[node.id] = first
					stack.append({"body":node.body,"index":0,"local":frame.local,"globals":frame.globals,"loop":node.id,"iteration":first,"finish":finish})
			"call":
				var args = evaluate(node.args,frame.local)
				if error != "":
					break
				if COMMANDS.has(node.id):
					if args.size() != COMMANDS[node.id] or not typed(node.id,args):
						fail(current_line,"Неверные аргументы команды "+node.id)
						break
					return {"command":node.id,"args":args}
				invoke(node.id,args,{})
		return {"command":"","args":[]}
	if error != "":
		stack.clear()
	return {}

func invoke(identifier,args,receiver):
	if not functions.has(identifier) or args.size() != functions[identifier].args.size():
		fail(current_line,"Неизвестная команда или число параметров: "+identifier)
		return
	var target = functions[identifier]
	var scope = {}
	for i in range(args.size()):
		scope[target.args[i]] = args[i]
	stack.append({"body":target.body,"index":0,"local":scope,"globals":{},"receiver":receiver})

func evaluate(args, scope):
	var result = []
	for item in args:
		result.append(value(item,scope))
	return result

func typed(command, args):
	var colored = command in ["cube","line","sphere","fill_box","open_door","send_message"]
	for index in range(args.size()):
		if colored and index == args.size()-1:
			if typeof(args[index]) != TYPE_STRING:
				return false
		elif typeof(args[index]) != TYPE_INT:
			return false
	return true
