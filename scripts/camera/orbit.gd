extends Reference

var yaw = 0.72
var pitch = 0.57
var distance = 25.0
var center = Vector3(16, 3, 16)
var current_center = center
var current_distance = distance
var mode = 0
var options = {"invert_x": false, "invert_y": false, "invert_zoom": false, "sensitivity": 1.0, "rotation": 1.0, "pan": 1.0, "smooth": 12.0}

func turn(relative):
	mode = 0
	yaw = fposmod(yaw - relative.x * 0.009 * options.sensitivity * options.rotation * (-1 if options.invert_x else 1), TAU)
	pitch = clamp(pitch + relative.y * 0.009 * options.sensitivity * options.rotation * (-1 if options.invert_y else 1), -1.54, 1.54)

func pan(camera, relative):
	center += (-camera.transform.basis.x * relative.x + camera.transform.basis.y * relative.y) * distance * 0.0017 * options.sensitivity * options.pan

func zoom(amount):
	distance = clamp(distance * pow(0.85, amount * (-1 if options.invert_zoom else 1)), 2.0, 360.0)

func step(camera, dt):
	var weight = 1.0 - exp(-dt * options.smooth) if options.smooth > 0 else 1.0
	current_center = current_center.linear_interpolate(center, weight)
	current_distance = lerp(current_distance, distance, weight)
	var angles = [[yaw,pitch],[PI/4,0.61548],[0,PI/2 - 0.001],[0,0],[PI,0],[-PI/2,0],[PI/2,0]]
	var angle = angles[mode]
	var offset = Vector3(sin(angle[0])*cos(angle[1]),sin(angle[1]),cos(angle[0])*cos(angle[1]))
	if mode == 0:
		camera.projection = Camera.PROJECTION_PERSPECTIVE
	else:
		camera.projection = Camera.PROJECTION_ORTHOGONAL
		camera.size = current_distance * 0.85
	camera.look_at_from_position(current_center + offset * current_distance, current_center, Vector3.UP)
