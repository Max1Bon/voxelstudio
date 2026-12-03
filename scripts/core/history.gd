extends Reference

var past = []
var future = []
var pending = {}

func set_cell(volume, cell, material):
	var old = volume.get_raw(cell)
	var previous_layer = volume.layers.id_at(cell)
	if volume.set_cell(cell, material):
		var next_layer = volume.layers.id_at(cell)
		if not pending.has(cell):
			pending[cell] = [old,material,previous_layer,next_layer]
		else:
			pending[cell][1] = material
			pending[cell][3] = next_layer

func commit():
	for cell in pending.keys():
		if pending[cell][0] == pending[cell][1] and pending[cell][2] == pending[cell][3]:
			pending.erase(cell)
	if pending.empty():
		return false
	past.push_back(pending)
	if past.size() > 35:
		past.pop_front()
	pending = {}
	future.clear()
	return true

func undo(volume):
	commit()
	if past.empty():
		return false
	var changes = past.pop_back()
	for cell in changes:
		volume.set_cell(cell,changes[cell][0],changes[cell][2],true)
	future.push_back(changes)
	return true

func redo(volume):
	if future.empty():
		return false
	var changes = future.pop_back()
	for cell in changes:
		volume.set_cell(cell,changes[cell][1],changes[cell][3],true)
	past.push_back(changes)
	return true
