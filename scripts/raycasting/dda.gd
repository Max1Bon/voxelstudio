extends Reference

const AXES = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]

func trace(volume, origin, ray, layer = -1):
	var distance = 0.0
	var exit = 1000.0
	var normal = Vector3.ZERO
	for axis in range(3):
		if abs(ray[axis]) < 0.000001:
			if origin[axis] < 0 or origin[axis] >= volume.limit:
				return {}
			continue
		var first = -origin[axis] / ray[axis]
		var last = (volume.limit - origin[axis]) / ray[axis]
		if min(first, last) > distance:
			distance = min(first, last)
			normal = -AXES[axis] * sign(ray[axis])
		exit = min(exit, max(first, last))
	if distance >= exit:
		return {}
	var point = origin + ray * (distance + 0.00001)
	var cell = point.floor()
	var step = Vector3(sign(ray.x), sign(ray.y), sign(ray.z))
	var next = Vector3(1e9, 1e9, 1e9)
	var delta = next
	for axis in range(3):
		if abs(ray[axis]) >= 0.000001:
			next[axis] = (cell[axis] + (1 if step[axis] > 0 else 0) - origin[axis]) / ray[axis]
			delta[axis] = abs(1.0 / ray[axis])
	for _iteration in range(volume.limit * 3 + 3):
		if distance >= exit or not volume.inside(cell):
			break
		var material = volume.get_cell(cell)
		if material and (layer < 0 or cell.y == layer):
			return {"cell": cell, "normal": normal, "adjacent": cell + normal, "point": origin + ray * distance, "material": material}
		var axis = 0
		if next.y < next[axis]:
			axis = 1
		if next.z < next[axis]:
			axis = 2
		distance = next[axis]
		next[axis] += delta[axis]
		cell[axis] += step[axis]
		normal = -AXES[axis] * step[axis]
	return {}
