extends Reference

const MAX_EDIT = 65536

func line(a, b):
	var points = []
	var delta = b - a
	var steps = int(max(abs(delta.x), max(abs(delta.y), abs(delta.z))))
	for i in range(steps + 1):
		points.append((a + delta * (float(i) / max(1, steps))).round())
	return points

func shape(active_tool, a, b):
	if active_tool == "line":
		return line(a,b)
	var low = Vector3(min(a.x,b.x),min(a.y,b.y),min(a.z,b.z))
	var high = Vector3(max(a.x,b.x),max(a.y,b.y),max(a.z,b.z))
	if active_tool == "plane":
		low.y = a.y
		high.y = a.y
	var size = high - low + Vector3.ONE
	if size.x * size.y * size.z > MAX_EDIT:
		return []
	var center = (high + low) * 0.5
	var points = []
	for z in range(int(low.z), int(high.z)+1):
		for y in range(int(low.y), int(high.y)+1):
			for x in range(int(low.x), int(high.x)+1):
				var cell = Vector3(x,y,z)
				var offset = (cell-center)*2.0
				var nx = offset.x / size.x
				var ny = offset.y / size.y
				var nz = offset.z / size.z
				if active_tool == "sphere" and nx*nx+ny*ny+nz*nz > 1:
					continue
				if active_tool == "cylinder" and nx*nx+nz*nz > 1:
					continue
				points.append(cell)
	return points

func extrusion(volume,start,normal):
	if normal == Vector3.ZERO:
		return []
	var material = volume.get_cell(start)
	var queue = [start]
	var visited = {start:true}
	var result = []
	var index = 0
	while index < queue.size():
		if queue.size() > MAX_EDIT:
			return []
		var cell = queue[index]
		index += 1
		result.append(cell+normal)
		for direction in volume.DIRECTIONS:
			if direction.dot(normal) != 0:
				continue
			var other = cell+direction
			if not visited.has(other) and volume.get_cell(other) == material and not volume.get_cell(other+normal):
				visited[other] = true
				queue.append(other)
	return result

func flood(volume, start):
	var id = volume.get_cell(start)
	if not id:
		return []
	var seen = {start: true}
	var queue = [start]
	var cursor = 0
	while cursor < queue.size():
		if queue.size() > MAX_EDIT:
			return []
		var cell = queue[cursor]
		cursor += 1
		for delta in volume.DIRECTIONS:
			var next = cell + delta
			if not seen.has(next) and volume.get_cell(next) == id:
				seen[next] = true
				queue.append(next)
	return queue
