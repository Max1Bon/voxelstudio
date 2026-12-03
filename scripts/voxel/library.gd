extends Reference

const CATEGORIES = ["Персонажи","Животные","Роботы","Транспорт","Растения","Здания","Предметы","Инструменты","Игровые объекты","Декорации"]
const TITLES = ["Следопыт","Космонавт","Кот","Лиса","Робот Вольт","Робот Мята","Вездеход","Ракета","Сосна","Яблоня","Сторожевая башня","Маяк","Узорный сундук","Кристалл","Молоток","Кирка","Монета","Ключ","Фонарь","Флаг"]

func model(index):
	var cells = {}
	match int(index/2):
		0,2:
			var suit = [10,4,0,0,13,5][index]
			box(cells,Vector3(1,2,1),Vector3(3,5,3),suit)
			box(cells,Vector3(1,5,1),Vector3(3,3,3),index%2*9+22 if index < 2 else 4)
			for x in [0,4]:
				box(cells,Vector3(x,3,2),Vector3(1,3,1),suit)
			for x in [1,3]:
				box(cells,Vector3(x,0,2),Vector3(1,2,1),32)
				cells[Vector3(x,6,4)] = 1
			if index < 2:
				box(cells,Vector3(0,7,0),Vector3(5,1,5),suit)
			else:
				cells[Vector3(2,8,2)] = 21
				cells[Vector3(2,9,2)] = 18
		1:
			var fur = 4 if index == 2 else 20
			box(cells,Vector3(1,1,1),Vector3(3,2,5),fur)
			box(cells,Vector3(1,2,5),Vector3(3,2,2),fur)
			for x in [1,3]:
				for z in [1,5]:
					cells[Vector3(x,0,z)] = fur
				cells[Vector3(x,4,6)] = 29
				cells[Vector3(x,3,7)] = 1
			box(cells,Vector3(2,2,0),Vector3(1,1,2),22)
		3:
			if index == 6:
				box(cells,Vector3(1,1,0),Vector3(4,2,7),10)
				box(cells,Vector3(2,3,2),Vector3(2,1,3),12)
				for x in [0,5]:
					for z in [1,5]:
						box(cells,Vector3(x,0,z),Vector3(1,2,2),1)
			else:
				box(cells,Vector3(1,1,1),Vector3(3,6,3),2)
				box(cells,Vector3(2,6,2),Vector3(1,3,1),18)
				box(cells,Vector3(0,0,2),Vector3(5,2,1),17)
				cells[Vector3(2,4,4)] = 12
		4:
			box(cells,Vector3(3,0,3),Vector3(1,7,1),24)
			for y in range(2,9):
				var r = max(0,3-int((y-2)/2)) if index == 8 else max(0,3-abs(y-5))
				for z in range(-r,r+1):
					for x in range(-r,r+1):
						if x*x+z*z <= r*r+1:
							cells[Vector3(x+3,y,z+3)] = 25 if (x+y+z)%3 else (17 if index == 9 else 27)
		5:
			box(cells,Vector3(1,0,1),Vector3(5,7,5),23 if index == 10 else 2)
			for y in [2,5]:
				box(cells,Vector3(1,y,1),Vector3(5,1,5),24 if index == 10 else 17)
			box(cells,Vector3(0,7,0),Vector3(7,1,7),4)
			for x in [0,3,6]:
				for z in [0,6]:
					cells[Vector3(x,8,z)] = 23 if index == 10 else 21
		6:
			if index == 12:
				box(cells,Vector3.ZERO,Vector3(6,3,4),24)
				box(cells,Vector3(0,2,0),Vector3(6,1,4),23)
				box(cells,Vector3(2,1,4),Vector3(2,2,1),21)
			else:
				for y in range(8):
					var r = max(0,2-abs(y-3)/2)
					for z in range(-r,r+1):
						for x in range(-r,r+1):
							if abs(x)+abs(z) <= r+1:
								cells[Vector3(x+3,y,z+3)] = [13,14,12][(x+y+z+24)%3]
		7:
			box(cells,Vector3(3,0,2),Vector3(1,6,1),24)
			box(cells,Vector3(0,6,1),Vector3(7,2,3),4)
			if index == 15:
				for x in [0,6]:
					cells[Vector3(x,5,2)] = 10
					cells[Vector3(x,8,2)] = 10
		8:
			if index == 16:
				for y in range(7):
					for x in range(7):
						if Vector2(x-3,y-3).length() < 3.4:
							cells[Vector3(x,y,0)] = 22 if x in [1,5] else 21
			else:
				box(cells,Vector3(2,0,0),Vector3(1,6,1),21)
				box(cells,Vector3(2,1,0),Vector3(3,1,1),21)
				for x in range(5):
					for y in range(5,10):
						if x in [0,4] or y in [5,9]:
							cells[Vector3(x,y,0)] = 22
		9:
			box(cells,Vector3(0,0,0),Vector3(1,9,1),24)
			if index == 18:
				box(cells,Vector3(0,6,0),Vector3(4,1,1),24)
				box(cells,Vector3(3,3,0),Vector3(2,3,2),21)
				box(cells,Vector3(3,6,0),Vector3(2,1,2),4)
			else:
				for x in range(1,7):
					for y in range(5,9):
						cells[Vector3(x,y,(x%3))] = 9 if y > 6 else 13
	return cells

func box(cells, start, size, material):
	for z in range(int(size.z)):
		for y in range(int(size.y)):
			for x in range(int(size.x)):
				cells[start+Vector3(x,y,z)] = material
