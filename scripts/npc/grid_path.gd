extends Reference

const HORIZONTAL = [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]
const MAX_EXPANDED = 240

func traversable(volume, cell):
	return volume.inside(cell) and not volume.get_cell(cell) and not volume.get_cell(cell+Vector3.UP) and volume.get_cell(cell-Vector3.UP) != 0

func heuristic(a,b):
	return abs(a.x-b.x)+abs(a.y-b.y)+abs(a.z-b.z)

func find_path(volume, start, target):
	start = start.floor()
	target = target.floor()
	if start == target:
		return []
	var pending = [start]
	var closed = {}
	var distance = {start:0}
	var previous = {}
	var best = start
	for _step in range(MAX_EXPANDED):
		if pending.empty():
			break
		var candidate = 0
		var score = 9999
		for i in range(pending.size()):
			var position = pending[i]
			var cost = distance[position]+heuristic(position,target)
			if cost < score:
				score = cost
				candidate = i
		var current = pending[candidate]
		pending.remove(candidate)
		if heuristic(current,target) < heuristic(best,target):
			best = current
		if heuristic(current,target) <= 1:
			best = current
			break
		closed[current] = true
		for direction in HORIZONTAL:
			for height in [0,1,-1]:
				var next = current+direction+Vector3.UP*height
				if closed.has(next) or not traversable(volume,next):
					continue
				var cost = distance[current]+1+abs(height)
				if cost < distance.get(next,9999):
					previous[next] = current
					distance[next] = cost
					if not next in pending:
						pending.append(next)
				break
	var route = []
	while previous.has(best):
		route.push_front(best+Vector3(0.5,0.0,0.5))
		best = previous[best]
	return route
