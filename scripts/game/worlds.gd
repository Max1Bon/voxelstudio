extends Reference

const NAMES = ["Пустая площадка","Лес","Остров","Город","Лабиринт","Космическая станция","Подземелье","Платформер","Полоса препятствий"]
const KINDS = ["Старт","Финиш","Монета","Ключ","Дверь","Ловушка","Чекпойнт","Противник"]

func generate(volume, kind):
	var random = RandomNumberGenerator.new()
	random.seed = 702 + kind
	var n = volume.limit
	var middle = n/2.0
	for z in range(2,n-2):
		for x in range(2,n-2):
			var distance = Vector2(x-middle,z-middle).length()
			var height = 0
			var material = 26
			match kind:
				1:
					height = 1 if sin(x*0.34)*cos(z*0.23) > 0.66 else 0
				2:
					height = int(max(0,5-distance*0.44))
					material = 22 if distance > n*0.27 else 25
					if distance > n*0.44:
						material = 9
				3: material = 3 if x%7 == 0 or z%7 == 0 else 4
				4: material = 24
				5: material = 10 if (x+z)%8 < 2 else 4
				6: material = 32
				7: material = 11
				8: material = 20 if (x+z)%5 == 0 else 4
			if kind == 7 and (x < 15 or x > 18 or z%5 == 0):
				continue
			for y in range(height+1):
				volume.set_cell(Vector3(x,y,z),material if y == height else 23)
	for z in range(5,n-4,5):
		for x in range(5,n-4,5):
			match kind:
				1,2:
					if random.randf() > 0.32:
						var y = ground(volume,x,z)
						for stem in range(3):
							volume.set_cell(Vector3(x,y+stem,z),24)
						for dz in range(-1,2):
							for dx in range(-1,2):
								volume.set_cell(Vector3(x+dx,y+3,z+dz),25)
				3:
					if x%7 != 0 and z%7 != 0:
						var height = random.randi_range(2,7)
						for dx in range(3):
							for dz in range(3):
								for y in range(1,height+1):
									volume.set_cell(Vector3(x+dx,y,z+dz),12 if y%2 == 0 else 10)
				5:
					for dx in range(3):
						for y in range(1,4):
							volume.set_cell(Vector3(x+dx,y,z),13 if y == 2 else 3)
				6,8:
					for dx in range(3):
						volume.set_cell(Vector3(x+dx,1,z),18 if kind == 8 else 32)
	if kind == 4:
		for z in range(5,n-4,4):
			var gate = 5 if z%8 == 5 else n-6
			for x in range(4,n-4):
				if abs(x-gate) > 1:
					for y in range(1,4):
						volume.set_cell(Vector3(x,y,z),23 if y == 3 else 24)
	var start_x = 16 if kind == 7 else 4
	var end_x = 16 if kind == 7 else n-5
	var entries = []
	entries.append(object(volume,0,start_x,3))
	entries.append(object(volume,1,end_x,n-4))
	for x in range(7,n-6,5):
		var coin_x = 17 if kind == 7 else x
		entries.append(object(volume,2,coin_x,x))
	return entries

func ground(volume, x, z):
	for y in range(volume.limit-1,-1,-1):
		if volume.get_cell(Vector3(x,y,z)):
			return y+1
	return 0

func object(volume, kind, x, z):
	return {"kind":kind,"name":KINDS[kind],"position":[x,ground(volume,x,z),z]}
