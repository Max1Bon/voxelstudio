extends Reference

const SIZE = 16
const CELL_COUNT = 4096
const DIRECTIONS = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
var chunks = {}
var dirty = {}
var count = 0
var limit = 32
var empty_cells = PoolByteArray()
var layers = preload("res://scripts/voxel/layers.gd").new()

func _init():
	empty_cells.resize(CELL_COUNT)
	for i in range(CELL_COUNT):
		empty_cells[i] = 0

func chunk_at(cell):
	return Vector3(floor(cell.x / SIZE), floor(cell.y / SIZE), floor(cell.z / SIZE))

func inside(cell):
	return cell.x >= 0 and cell.y >= 0 and cell.z >= 0 and cell.x < limit and cell.y < limit and cell.z < limit

func index(local):
	return int(local.x + local.y * SIZE + local.z * SIZE * SIZE)

func get_cell(cell):
	var material = get_raw(cell)
	if material and not layers.find_item(layers.id_at(cell)).visible:
		return 0
	return material

func get_raw(cell):
	var chunk = chunk_at(cell)
	if not chunks.has(chunk):
		return 0
	return chunks[chunk].cells[index(cell - chunk * SIZE)]

func visible_chunk(chunk):
	if not chunks.has(chunk):
		return empty_cells
	var bytes = chunks[chunk].cells
	if not layers.has_hidden():
		return bytes
	for offset in range(CELL_COUNT):
		if bytes[offset]:
			var point = chunk*SIZE+Vector3(offset%SIZE,int(offset/SIZE)%SIZE,int(offset/(SIZE*SIZE)))
			if not layers.find_item(layers.id_at(point)).visible:
				bytes[offset] = 0
	return bytes

func set_cell(cell, material, layer_override = -1, force = false):
	if not inside(cell) or material < 0 or material > 255:
		return false
	var previous = get_raw(cell)
	if not force and not layers.can_edit(cell,previous != 0):
		return false
	var chunk = chunk_at(cell)
	var local = cell - chunk * SIZE
	var offset = index(local)
	if not chunks.has(chunk):
		if material == 0:
			return false
		chunks[chunk] = {"cells": empty_cells, "count": 0}
	var data = chunks[chunk]
	var bytes = data["cells"]
	var old = bytes[offset]
	if old == material:
		return false
	bytes[offset] = material
	data["cells"] = bytes
	if material == 0:
		layers.assign(cell,0)
	elif old == 0 or layer_override >= 0:
		layers.assign(cell,layers.find_item(layer_override if layer_override >= 0 else layers.current).id)
	var delta = (1 if material != 0 else 0) - (1 if old != 0 else 0)
	data["count"] += delta
	count += delta
	if data.count == 0:
		chunks.erase(chunk)
	dirty[chunk] = true
	for direction in DIRECTIONS:
		var neighbor = chunk_at(cell + direction)
		if neighbor != chunk and chunks.has(neighbor):
			dirty[neighbor] = true
	return true

func cells():
	var result = {}
	for chunk in chunks:
		var bytes = chunks[chunk].cells
		for offset in range(CELL_COUNT):
			if bytes[offset]:
				var local = Vector3(offset % SIZE, int(offset / SIZE) % SIZE, int(offset / (SIZE * SIZE)))
				result[chunk * SIZE + local] = bytes[offset]
	return result

func rows():
	var result = []
	var contents = cells()
	for cell in contents:
		result.append([int(cell.x), int(cell.y), int(cell.z), contents[cell]])
	return result

func reset():
	for chunk in chunks:
		dirty[chunk] = true
	chunks.clear()
	layers.reset()
	count = 0

func populate(data):
	for row in data:
		if typeof(row) == TYPE_ARRAY and row.size() == 4:
			var valid = true
			for item in row:
				valid = valid and (typeof(item) == TYPE_REAL or typeof(item) == TYPE_INT)
			if valid:
				set_cell(Vector3(int(row[0]), int(row[1]), int(row[2])), int(row[3]))
