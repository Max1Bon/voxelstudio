extends Reference

const EPSILON = 0.001
var velocity = Vector3.ZERO
var grounded = false
var half_width = 0.29
var height = 1.55
var gravity = 22.0
var speed = 5.0
var jump_height = 1.25
var acceleration = 22.0
var friction = 27.0
var terminal = 35.0
var obstacles = []

func overlaps(volume, position):
	var collision = AABB(position-Vector3(half_width,-EPSILON,half_width),Vector3(half_width*2,height-2*EPSILON,half_width*2))
	for obstacle in obstacles:
		if collision.intersects(obstacle):
			return true
	var low = (position-Vector3(half_width,-EPSILON,half_width)).floor()
	var high = (position+Vector3(half_width,height-EPSILON,half_width)).floor()
	for y in range(int(low.y),int(high.y)+1):
		for z in range(int(low.z),int(high.z)+1):
			for x in range(int(low.x),int(high.x)+1):
				if volume.get_cell(Vector3(x,y,z)):
					return true
	return false

func tick(volume, position, wish, jump, dt):
	var rate = friction if wish.length_squared() < 0.0001 else acceleration
	velocity.x = move_toward(velocity.x,wish.x*speed,rate*dt)
	velocity.z = move_toward(velocity.z,wish.z*speed,rate*dt)
	if jump and grounded:
		velocity.y = sqrt(2.0*max(1.0,gravity)*jump_height)
	velocity.y = max(-terminal,velocity.y-gravity*dt)
	var move = velocity*dt
	var steps = int(max(1,ceil(move.length()/0.24)))
	var grounded_this_frame = false
	for _step in range(steps):
		for axis in [0,2,1]:
			var amount = move[axis]/steps
			if abs(amount) < EPSILON:
				continue
			var destination = position
			destination[axis] += amount
			if overlaps(volume,destination):
				var free = 0.0
				var blocked = 1.0
				for _search in range(7):
					var middle = (free+blocked)*0.5
					destination[axis] = position[axis]+amount*middle
					if overlaps(volume,destination):
						blocked = middle
					else:
						free = middle
				position[axis] += amount*free
				grounded_this_frame = grounded_this_frame or (axis == 1 and amount < 0)
				velocity[axis] = 0
				move[axis] = 0
			else:
				position = destination
	grounded = grounded_this_frame
	return position
