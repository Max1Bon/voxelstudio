extends Reference

const VM = preload("res://scripts/interpreter/voxel_program.gd")
const ALLOWED = ["add_score","damage","heal","open_door","win","send_message"]
var machine = VM.new()
var queue = []
var running = false
var error = ""
var continuous = 0

func init(source):
	queue.clear()
	error = ""
	continuous = 0
	running = machine.parse(source)
	if running:
		machine.start()
	else:
		error = machine.error
	return running

func emit(identifier, values = []):
	if not running or not machine.functions.has(identifier):
		return
	if queue.size() >= 32:
		error = "Очередь событий превысила 32 сообщения"
		running = false
		return
	queue.append([identifier,values])

func run_tick(game):
	if not running:
		return
	for _instruction in range(12):
		if machine.stack.empty():
			if queue.empty():
				continuous = 0
				return
			var event = queue.pop_front()
			var handler = machine.functions[event[0]]
			if handler.args.size() != event[1].size():
				error = "Неверные параметры обработчика "+event[0]
				running = false
				return
			machine.steps = 0
			var local = {}
			for i in range(handler.args.size()):
				local[handler.args[i]] = event[1][i]
			machine.stack.append({"body":handler.body,"index":0,"local":local,"globals":{},"receiver":{}})
		continuous += 1
		if continuous > VM.MAX_STEPS:
			error = "Игровая программа превысила бюджет обработки событий"
			running = false
			return
		var instruction = machine.instruction()
		if not machine.error.empty():
			error = machine.error
			running = false
			return
		var command = instruction.get("command","")
		if command.empty():
			continue
		if not command in ALLOWED:
			error = "Команда доступна в режиме моделирования: "+command
			running = false
			return
		var args = instruction.args
		match command:
			"add_score": game.points = int(clamp(game.points+args[0],0,999999))
			"damage":
				for _hit in range(int(clamp(args[0],0,10))):
					if game.running:
						game.damage()
			"heal": game.lives = int(clamp(game.lives+args[0],1,10))
			"open_door":
				for entry in game.entries:
					if entry.kind == 4 and entry.name == args[0]:
						game.consume(entry)
			"win":
				game.finish()
				return
			"send_message": emit("on_message",[args[0]])
		if not game.running:
			return
		game.show_status()
