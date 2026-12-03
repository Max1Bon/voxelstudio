extends Reference

const Shapes = preload("res://scripts/voxel/shapes.gd")
const EMPTY = Vector3(-1,-1,-1)
var shapes = Shapes.new()
var selection = []
var selection_inverted = false
var anchor = EMPTY
var cursor = EMPTY
var clipboard = {}
var symmetry = [false,false,false]
var pivots = [16,16,16]
var active_tool = "brush"
var color = 4

func mirrored(cell):
	var cells = [cell]
	for axis in range(3):
		if symmetry[axis]:
			for previous in cells.duplicate():
				var next = previous
				next[axis] = 2*pivots[axis]-1-next[axis]
				if next != previous:
					cells.append(next)
	return cells

func paint(volume, history, points, material):
	if points.size() > shapes.MAX_EDIT:
		return false
	for point in points:
		for cell in mirrored(point):
			history.set_cell(volume,cell,material)
	return true

func low():
	if selection.size() != 2:
		return EMPTY
	var a = selection[0]
	var b = selection[1]
	return Vector3(min(a.x,b.x),min(a.y,b.y),min(a.z,b.z))

func selected(volume, invert = false):
	var result = {}
	var cells = volume.cells()
	var start = low()
	var end = start
	if selection.size() == 2:
		end = selection[0]+selection[1]-start
	for cell in cells:
		var contains = selection.empty() or (cell.x >= start.x and cell.x <= end.x and cell.y >= start.y and cell.y <= end.y and cell.z >= start.z and cell.z <= end.z)
		if (contains != (invert or selection_inverted)) and volume.layers.id_at(cell) == volume.layers.current:
			result[cell] = cells[cell]
	return result

func copy(volume):
	clipboard.clear()
	var cells = selected(volume)
	if cells.empty():
		return false
	var start = Vector3.ONE*volume.limit
	for cell in cells:
		for axis in range(3):
			start[axis] = min(start[axis],cell[axis])
	for cell in cells:
		clipboard[cell-start] = cells[cell]
	return true

func paste(volume, history):
	if clipboard.empty():
		return false
	var origin = cursor if volume.inside(cursor) else Vector3.ZERO
	for cell in clipboard:
		if not volume.inside(cell+origin) or not volume.layers.can_edit(cell+origin,volume.get_raw(cell+origin) != 0):
			return false
	for cell in clipboard:
		history.set_cell(volume,cell+origin,clipboard[cell])
	return true

func transform_cells(volume, history, operation, parameters):
	var cells = selected(volume)
	if cells.empty():
		return false
	var start = Vector3.ONE*volume.limit
	var end = Vector3.ZERO
	for cell in cells:
		for axis in range(3):
			start[axis] = min(start[axis],cell[axis])
			end[axis] = max(end[axis],cell[axis])
	var next = {}
	var axis = int(parameters.x)
	for cell in cells:
		var local = cell-start
		var point = cell
		match operation:
			"move":
				point += parameters
			"mirror":
				point[axis] = start[axis]+end[axis]-point[axis]
			"rotate":
				var width = end.x-start.x
				var depth = end.z-start.z
				for _turn in range(int(parameters.y)):
					local = Vector3(depth-local.z,local.y,local.x)
					var previous_width = width
					width = depth
					depth = previous_width
				point = start+local
			"scale":
				point = start + (local*parameters.y).floor()
		var extent = 2 if operation == "scale" and parameters.y == 2 else 1
		for z in range(extent):
			for y in range(extent):
				for x in range(extent):
					var destination = point+Vector3(x,y,z)
					if not volume.inside(destination) or not volume.layers.can_edit(destination,volume.get_raw(destination) != 0):
						return false
					next[destination] = cells[cell]
	for cell in cells:
		history.set_cell(volume,cell,0)
	for cell in next:
		history.set_cell(volume,cell,next[cell])
	selection.clear()
	selection_inverted = false
	return true
