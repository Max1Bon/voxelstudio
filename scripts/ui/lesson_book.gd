extends VBoxContainer

const Preview = preload("res://scripts/ui/library_view.gd")
const MODULES = ["Воксельное моделирование","Алгоритмы","Геймдизайн","Итоговый проект"]
const LESSONS = [
	[["Башня","Соберите вертикальную колонну из пяти вокселей.","Начните с центральной клетки сетки.","Посмотрите сцену сбоку.","Курсор должен подсветить верхнюю грань нижнего кубика.","tower"],
	["Лестница","Постройте три соседние колонны высотой 1, 2 и 3.","Начните с одной ступени.","Оставляйте разницу ровно в один кубик.","Проверьте силуэт сбоку.","six"],
	["Пирамида","Постройте основание 5×5, слой 3×3 и вершину 1×1.","Для основания подойдёт Куб на одинаковой высоте.","Центрируйте каждый слой.","Ожидается 35 вокселей.","pyramid"],
	["Дом","Сделайте стены, дверной проём и крышу другого цвета.","Начните с основания.","Ластиком сделайте проём.","Сохраните дом и рассмотрите его сзади.","colors"],
	["Робот","Постройте тело, голову, руки и ноги.","Используйте несколько объёмов.","Выделите кисти другим цветом.","Назначьте модель героем через меню «Персонажи».","hero"],
	["Симметричная фигура","Включите симметрию по X и нарисуйте две половины фигуры.","Проверьте положение вертикальной плоскости.","Начните с точки рядом с центром.","Посмотрите на модель спереди.","mirror"],
	["Собственная модель","Создайте и сохраните собственный объект.","Выберите тему.","Добавьте минимум два цвета.","Проверьте объект в изометрии.","saved"]],
	[["Последовательность","Напишите три команды cube с различными координатами.","Одна команда занимает одну строку.","Четвёртый аргумент — цвет в кавычках.","Достаточно изменить X три раза.","code"],
	["Координаты","Постройте цветные указатели трёх осей от одной точки.","X — ширина, Y — высота, Z — глубина.","Команда line принимает две тройки координат.","Используйте три цвета.","colors"],
	["Циклы","Выстройте башню с помощью for и range.","Выберите число повторов 5.","У команды внутри четыре пробела отступа.","В cube изменяется Y.","tower"],
	["Вложенные циклы","Создайте плоское основание двойным циклом.","Внешний цикл изменяет X.","Внутренний изменяет Z.","Y можно оставить нулём.","six"],
	["Условия","Покрасьте блоки разным цветом по условию.","Для остатка используйте оператор %.","Сравните с нулём через ==.","Сделайте две ветви, if и else.","colors"],
	["Переменные","Изменяйте высоту переменной и рисуйте блок на каждом шаге.","Объявите y = 0.","Команда y += 1 увеличивает высоту.","Отладьте выполнение кнопкой «Шаг».","tower"],
	["Функции","Определите команду постройки элемента и вызовите её дважды.","Начните с def.","Передайте координату параметром.","Вызов оформляется через круглые скобки.","code"],
	["Фигуры кодом","Поместите рядом шар и куб, построенные программой.","Команды sphere и fill_box работают с целыми числами.","Задайте разные цвета.","Проверьте вид сверху.","colors"]],
	[["Игровое пространство","Создайте уровень из шаблона и обозначьте цель.","Выберите меню «Миры».","Проверьте старт и финиш в списке.","Нажмите «Играть».","objects"],
	["Размещение","Добавьте пять объектов разных типов.","Наведите на клетку перед выбором объекта.","Выберите монету или контрольную точку.","Список объектов позволяет удалить выбранный.","objects"],
	["Лабиринт","Проверьте проход между стартом и финишем в лабиринте.","Откройте шаблон «Лабиринт».","Используйте вид сверху.","Убедитесь, что проход не затруднён блоками.","objects"],
	["Очки","Разместите несколько монет на доступной поверхности.","Выберите объект «Монета».","Наведите на свободную клетку.","Соберите монету в игровом режиме.","coin"],
	["Препятствия","Добавьте ловушку и контрольную точку.","Оставьте безопасный маршрут.","Проверьте прыжок.","В игровом режиме проверьте возрождение.","trap"],
	["Физика","Пройдите испытание со слабой и высокой гравитацией.","Выберите параметры в меню «Миры».","Запустите один и тот же уровень несколько раз.","Сравните высоту и продолжительность прыжка.","objects"],
	["Противники","Разместите противника и оставьте пространство вокруг него.","Добавьте противника после выбора клетки.","Подойдите к нему во время игры.","Проверьте расстояние, на котором он преследует героя.","enemy"]],
	[["Своя игра","Соберите героя, игровой мир, цель и программно созданную деталь.","Сохраните героя и сделайте уровень.","Добавьте монеты, старт, контрольную точку и финиш.","Проверьте путь в режиме игры и сохраните проект.","complete"]]
]
var studio
var module_picker
var lesson_picker
var body
var report
var sample
var hint_index = 0

func _ready():
	var heading = HBoxContainer.new()
	add_child(heading)
	module_picker = OptionButton.new()
	for title in MODULES:
		module_picker.add_item(title)
	heading.add_child(module_picker)
	module_picker.connect("item_selected",self,"module_changed")
	lesson_picker = OptionButton.new()
	heading.add_child(lesson_picker)
	lesson_picker.connect("item_selected",self,"lesson_changed")
	sample = Preview.Thumb.new()
	sample.colors = studio.palette
	add_child(sample)
	body = Label.new()
	body.autowrap = true
	body.rect_min_size.y = 126
	add_child(body)
	var buttons = HBoxContainer.new()
	add_child(buttons)
	for action in [["Подсказка","hint"],["Проверить","check"],["Повторить","reset_lesson"]]:
		var button = Button.new()
		button.text = action[0]
		button.connect("pressed",self,action[1])
		buttons.add_child(button)
	report = Label.new()
	report.autowrap = true
	add_child(report)
	module_changed(0)

func module_changed(index):
	lesson_picker.clear()
	for lesson in LESSONS[index]:
		lesson_picker.add_item(lesson[0])
	lesson_picker.select(0)
	lesson_changed(0)

func selected():
	return LESSONS[module_picker.selected][lesson_picker.selected]

func lesson_changed(_index):
	var data = selected()
	body.text = data[1]+"\n\n1. "+data[2]+"\n2. "+data[3]+"\n3. "+data[4]
	report.text = ""
	hint_index = 0
	var blocks = {}
	match data[5]:
		"tower":
			for y in range(5):
				blocks[Vector3(0,y,0)] = 9 if y%2 == 0 else 10
		"six":
			for x in range(3):
				for y in range(x+1):
					blocks[Vector3(x,y,0)] = 24-x
		"pyramid":
			for y in range(3):
				for z in range(y,5-y):
					for x in range(y,5-y):
						blocks[Vector3(x,y,z)] = 6-y
		"hero","enemy": blocks = Preview.Library.new().model(4)
		"coin": blocks = Preview.Library.new().model(16)
		"trap","objects","complete": blocks = Preview.Library.new().model(19)
		_: blocks = Preview.Library.new().model(10)
	sample.cells = blocks
	sample.update()

func hint():
	var data = selected()
	report.text = "Подсказка %d из 3 · %s" % [hint_index+1,data[hint_index+2]]
	hint_index = min(2,hint_index+1)

func reset_lesson():
	lesson_changed(lesson_picker.selected)

func check():
	var data = selected()
	var cells = studio.volume.cells()
	var colors = {}
	for cell in cells:
		colors[cells[cell]] = true
	var result = false
	var objects = studio.runtime_data.get("objects",[])
	var kinds = {}
	for entry in objects:
		kinds[entry.get("kind",-1)] = true
	match data[5]:
		"tower":
			for cell in cells:
				if studio.volume.get_cell(cell+Vector3.UP) and studio.volume.get_cell(cell+Vector3.UP*2) and studio.volume.get_cell(cell+Vector3.UP*3) and studio.volume.get_cell(cell+Vector3.UP*4):
					result = true
					break
		"six": result = cells.size() >= 6
		"pyramid": result = cells.size() == 35
		"colors": result = colors.size() >= 2
		"hero": result = not studio.runtime_data.get("hero",[]).empty()
		"mirror":
			result = not cells.empty()
			for cell in cells:
				var peer = Vector3(2*studio.editor.pivots[0]-1-cell.x,cell.y,cell.z)
				if studio.volume.get_cell(peer) != cells[cell]:
					result = false
					break
		"saved": result = not studio.active_path.empty()
		"code": result = not studio.runtime_data.get("code","").empty()
		"objects": result = objects.size() >= 2
		"coin": result = kinds.has(2)
		"trap": result = kinds.has(5) and kinds.has(6)
		"enemy": result = kinds.has(7)
		"complete": result = kinds.has(0) and kinds.has(1) and not studio.runtime_data.get("hero",[]).empty() and not studio.runtime_data.get("code","").empty()
	report.text = "Условие задания выполнено." if result else "Условие пока не выполнено. Проверьте результат или откройте подсказку."
