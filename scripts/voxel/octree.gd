extends Reference

var nodes = 0
var leaves = 0
var compressed = 0

func summarize(volume):
	nodes = 0
	leaves = 0
	compressed = 0
	for chunk in volume.chunks:
		collapse(volume.chunks[chunk].cells,Vector3.ZERO,16)
	return {"nodes":nodes,"leaves":leaves,"collapsed_cells":compressed}

func collapse(bytes, origin, size):
	var i = int(origin.x+origin.y*16+origin.z*256)
	var first = bytes[i]
	var same = true
	for z in range(int(origin.z),int(origin.z)+size):
		for y in range(int(origin.y),int(origin.y)+size):
			for x in range(int(origin.x),int(origin.x)+size):
				if bytes[x+y*16+z*256] != first:
					same = false
					break
			if not same:
				break
		if not same:
			break
	nodes += 1
	if same:
		leaves += 1
		compressed += size*size*size-1
		return
	var half = int(size/2)
	for z in [0,half]:
		for y in [0,half]:
			for x in [0,half]:
				collapse(bytes,origin+Vector3(x,y,z),half)
