extends Reference

const VERSION = 1

func write(path, data):
	var file = File.new()
	var temp = path + ".tmp"
	if file.open(temp, File.WRITE) != OK:
		return "Не удалось открыть файл для записи"
	file.store_string(JSON.print(data, " ", true))
	file.close()
	var dir = Directory.new()
	var backup = path + ".bak"
	if dir.file_exists(path):
		if dir.file_exists(backup) and dir.remove(backup) != OK:
			return "Не удалось обновить резервную копию"
		if dir.rename(path, backup) != OK:
			return "Не удалось создать резервную копию"
	if dir.rename(temp, path) != OK:
		if dir.file_exists(backup):
			dir.rename(backup, path)
		return "Не удалось завершить сохранение"
	return ""

func read(path):
	var file = File.new()
	if file.open(path, File.READ) != OK or file.get_len() > 64*1024*1024:
		return {}
	var parsed = JSON.parse(file.get_as_text())
	file.close()
	if parsed.error != OK or typeof(parsed.result) != TYPE_DICTIONARY:
		return {}
	var data = parsed.result
	if data.get("format") != "VoxelStudio" or data.get("version") != VERSION:
		return {}
	if not data.get("size") in [16,32,64,128] or typeof(data.get("cells")) != TYPE_ARRAY:
		return {}
	return data

func obj(path, meshes):
	var file = File.new()
	if file.open(path, File.WRITE) != OK:
		return false
	file.store_line("# Voxel Studio")
	var index = 1
	for chunk in meshes:
		var mesh = meshes[chunk].mesh
		if mesh == null:
			continue
		var arrays = mesh.surface_get_arrays(0)
		var points = arrays[Mesh.ARRAY_VERTEX]
		var colors = arrays[Mesh.ARRAY_COLOR]
		for i in range(points.size()):
			var vertex = points[i]
			var color = colors[i]
			file.store_line("v %f %f %f %f %f %f" % [vertex.x, vertex.y, vertex.z, color.r, color.g, color.b])
		for i in range(0,points.size(),3):
			file.store_line("f %d %d %d" % [index + i, index + i + 2, index + i + 1])
		index += points.size()
	file.close()
	return true

func vox(path, volume, palette):
	var visible = []
	for row in volume.rows():
		if volume.layers.find_item(volume.layers.id_at(Vector3(row[0],row[1],row[2]))).visible:
			visible.append(row)
	var file = File.new()
	if file.open(path,File.WRITE) != OK:
		return false
	file.store_buffer("VOX ".to_ascii())
	file.store_32(150)
	file.store_buffer("MAIN".to_ascii())
	file.store_32(0)
	file.store_32(12+12+12+4+visible.size()*4+12+1024)
	file.store_buffer("SIZE".to_ascii())
	file.store_32(12)
	file.store_32(0)
	for _axis in range(3):
		file.store_32(volume.limit)
	file.store_buffer("XYZI".to_ascii())
	file.store_32(4+visible.size()*4)
	file.store_32(0)
	file.store_32(visible.size())
	for row in visible:
		file.store_8(row[0])
		file.store_8(row[2])
		file.store_8(row[1])
		file.store_8(row[3])
	file.store_buffer("RGBA".to_ascii())
	file.store_32(1024)
	file.store_32(0)
	for index in range(1,257):
		var tint = palette[index] if index < palette.size() else Color.transparent
		file.store_8(tint.r8)
		file.store_8(tint.g8)
		file.store_8(tint.b8)
		file.store_8(tint.a8)
	file.close()
	return true
