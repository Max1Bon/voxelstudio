extends Reference

const SIZE = 16
const AXES = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]

func build(volume, chunk, palette, merge = true, layer = -1):
	var vertices = PoolVector3Array()
	var normals = PoolVector3Array()
	var colors = PoolColorArray()
	var faces = 0
	var quads = 0
	var base = chunk * SIZE
	var bytes = volume.visible_chunk(chunk)
	var stride = [1,SIZE,SIZE*SIZE]
	var mask = []
	mask.resize(SIZE * SIZE)
	for axis in range(3):
		var u = (axis + 1) % 3
		var v = (axis + 2) % 3
		for side in [-1, 1]:
			var normal = AXES[axis] * side
			var other = volume.visible_chunk(chunk+normal)
			for plane in range(SIZE):
				var crossing = plane+side < 0 or plane+side >= SIZE
				var adjacent = other if crossing else bytes
				var shift = (1-SIZE)*side*stride[axis] if crossing else side*stride[axis]
				for j in range(SIZE):
					for i in range(SIZE):
						var position = plane*stride[axis]+i*stride[u]+j*stride[v]
						var height = base.y+(plane if axis == 1 else (i if u == 1 else j))
						var id = bytes[position] if layer < 0 or height == layer else 0
						if id and (layer < 0 or height+normal.y == layer) and adjacent[position+shift]:
							id = 0
						mask[j * SIZE + i] = id
						faces += 1 if id != 0 else 0
				for j in range(SIZE):
					var i = 0
					while i < SIZE:
						var id = mask[j * SIZE + i]
						if not id:
							i += 1
							continue
						var width = 1
						var height = 1
						while merge and i + width < SIZE and mask[j * SIZE + i + width] == id:
							width += 1
						while merge and j + height < SIZE:
							var matches = true
							for k in range(width):
								if mask[(j + height) * SIZE + i + k] != id:
									matches = false
									break
							if not matches:
								break
							height += 1
						for y in range(j, j + height):
							for x in range(i, i + width):
								mask[y * SIZE + x] = 0
						var a = base + AXES[axis] * (plane + (1 if side > 0 else 0)) + AXES[u] * i + AXES[v] * j
						var b = a + AXES[u] * width
						var d = a + AXES[v] * height
						var c = b + d - a
						var points = [a,d,c,a,c,b] if side > 0 else [a,b,c,a,c,d]
						var tint = palette[id] if id < palette.size() else Color.white
						for point in points:
							vertices.append(point)
							normals.append(normal)
							colors.append(tint)
						quads += 1
						i += width
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	return {"arrays": arrays, "faces": faces, "quads": quads}
