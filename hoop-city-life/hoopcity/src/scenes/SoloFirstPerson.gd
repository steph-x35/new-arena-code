extends CanvasLayer
## Experimental view of the existing SoloCourt simulation. It does not own
## gameplay, scoring or physics; disabling it returns to the original view.
const SCALE := 0.016
var viewport: SubViewport
var camera: Camera3D
var ball: MeshInstance3D
var hand_ball: MeshInstance3D
var people: Array[Node3D] = []
var court

func setup(source: Node2D, outdoor: bool) -> void:
	court = source
	layer = 10
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.stretch = true
	add_child(container)
	viewport = SubViewport.new()
	viewport.size = Vector2i(960, 540)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.48, 0.69, 0.83) if outdoor else Color(0.16, 0.18, 0.22)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.88, 0.93)
	environment.ambient_light_energy = 0.9
	env.environment = environment
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.8
	world.add_child(sun)
	_box(world, Vector3(0, -0.09, 0), Vector3(20, 0.15, 34), Color(0.22, 0.38, 0.19) if outdoor else Color(0.11, 0.12, 0.15))
	_box(world, Vector3(0, 0, 0), Vector3(Court.COURT_H * SCALE, 0.08, Court.COURT_W * SCALE), Color(0.38, 0.40, 0.39) if outdoor else Color(0.30, 0.21, 0.15))
	var width := Court.COURT_H * SCALE
	var length := Court.COURT_W * SCALE
	var white := Color(0.88, 0.88, 0.80)
	_make_backdrop(world, outdoor, width, length)
	for x in [-width / 2.0, width / 2.0]:
		_box(world, Vector3(x, 0.05, 0), Vector3(0.045, 0.01, length), white)
	for z in [-length / 2.0, 0.0, length / 2.0]:
		_box(world, Vector3(0, 0.05, z), Vector3(width, 0.01, 0.045), white)
	# Court markings and key: readable references for distance and positioning.
	_circle(world, Vector3(0, 0.056, 0), 1.8, white)
	for side in [-1.0, 1.0]:
		var end_z: float = -side * length * 0.5
		var free_z: float = end_z + side * 5.8
		for x in [-2.45, 2.45]:
			_box(world, Vector3(x, 0.056, (end_z + free_z) * 0.5), Vector3(0.045, 0.01, 5.8), white)
		_box(world, Vector3(0, 0.056, free_z), Vector3(4.9, 0.01, 0.045), white)
		_circle(world, Vector3(0, 0.057, free_z), 1.8, white)
		_make_hoop(world, side)
	camera = Camera3D.new()
	camera.fov = 78.0
	camera.near = 0.05
	world.add_child(camera)
	camera.current = true
	ball = _sphere(world, 0.15, Color(0.78, 0.32, 0.09))
	hand_ball = _sphere(camera, 0.15, Color(0.78, 0.32, 0.09))
	_ball_seams(ball)
	_ball_seams(hand_ball)
	# Simple first-person hand; the prototype does not change the avatar.
	var skin: Color = Game.skin_color()
	var hand := _sphere(camera, 0.12, skin)
	hand.position = Vector3(0.31, -0.43, -0.77)
	var arm := _box(camera, Vector3(0.48, -0.65, -0.77), Vector3(0.20, 0.50, 0.20), skin)
	arm.rotation_degrees.z = -25
	for i in (3 if outdoor else 2):
		var person := Node3D.new()
		world.add_child(person)
		_box(person, Vector3(0, 0.95, 0), Vector3(0.4, 0.9, 0.22), [Color(0.16, 0.45, 0.85), Color(0.72, 0.20, 0.22), Color(0.20, 0.55, 0.30)][i])
		var head := _sphere(person, 0.16, Color(0.65, 0.43, 0.31))
		head.position.y = 1.55
		_box(person, Vector3(-0.11, 0.25, 0), Vector3(0.15, 0.5, 0.18), Color(0.12, 0.13, 0.16))
		_box(person, Vector3(0.11, 0.25, 0), Vector3(0.15, 0.5, 0.18), Color(0.12, 0.13, 0.16))
		people.append(person)

func _make_backdrop(world: Node3D, outdoor: bool, width: float, length: float) -> void:
	if outdoor:
		# Low-poly park silhouettes keep the horizon readable without expensive assets.
		var fence := Color(0.18, 0.22, 0.21)
		for side in [-1.0, 1.0]:
			var z: float = side * (length * 0.5 + 1.3)
			for i in 7:
				var x: float = -width * 0.5 - 0.8 + i * (width + 1.6) / 6.0
				_box(world, Vector3(x, 1.1, z), Vector3(0.09, 2.2, 0.09), fence)
			_box(world, Vector3(0, 2.1, z), Vector3(width + 1.7, 0.07, 0.07), fence)
			for i in 5:
				var x: float = -12.0 + float(i) * 6.0
				var tree_z: float = z + side * (3.5 + float(i % 2))
				_box(world, Vector3(x, 1.9, tree_z), Vector3(0.35, 3.8, 0.35), Color(0.34, 0.24, 0.17))
				var canopy := _sphere(world, 1.55, Color(0.20 + 0.025 * i, 0.41 + 0.02 * i, 0.23))
				canopy.position = Vector3(x, 4.5, tree_z)
	else:
		var wall := Color(0.29, 0.30, 0.32)
		for side in [-1.0, 1.0]:
			var z: float = side * (length * 0.5 + 1.8)
			_box(world, Vector3(0, 3.5, z), Vector3(width + 6.0, 7, 0.2), wall)
			_box(world, Vector3(0, 0.8, z - side * 0.12), Vector3(width + 6.0, 1.6, 0.12), Color(0.13, 0.16, 0.19))

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	return mat

func _box(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = _material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance

func _sphere(parent: Node3D, radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	mesh.material = _material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	parent.add_child(instance)
	return instance

func _line(parent: Node3D, a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
	var mid := (a + b) * 0.5
	var line := _box(parent, mid, Vector3(thickness, thickness, a.distance_to(b)), color)
	if a.distance_to(b) > 0.001:
		line.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.FORWARD)

func _circle(parent: Node3D, center: Vector3, radius: float, color: Color) -> void:
	for i in 36:
		var a := TAU * float(i) / 36.0
		var b := TAU * float(i + 1) / 36.0
		_line(parent, center + Vector3(cos(a) * radius, 0, sin(a) * radius), center + Vector3(cos(b) * radius, 0, sin(b) * radius), 0.04, color)

func _ball_seams(parent: Node3D) -> void:
	for i in 3:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.149
		mesh.outer_radius = 0.153
		mesh.rings = 24
		mesh.ring_segments = 5
		mesh.material = _material(Color(0.12, 0.08, 0.06))
		var seam := MeshInstance3D.new()
		seam.mesh = mesh
		if i == 1: seam.rotation_degrees.x = 90
		if i == 2: seam.rotation_degrees.z = 90
		parent.add_child(seam)

func _make_hoop(world: Node3D, side: float) -> void:
	var rim_z: float = -side * (Court.COURT_W * 0.5 - Court.FIBA_HOOP_INSET) * SCALE
	var height: float = Court.RIM_HEIGHT * SCALE
	_box(world, Vector3(0, height * 0.5, rim_z - side * 0.8), Vector3(0.13, height, 0.13), Color(0.22, 0.23, 0.25))
	_box(world, Vector3(0, height + 0.45, rim_z - side * 0.30), Vector3(1.8, 1.05, 0.08), Color(0.83, 0.86, 0.85))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.21
	ring.outer_radius = 0.24
	ring.rings = 24
	ring.ring_segments = 8
	ring.material = _material(Color(0.90, 0.28, 0.08))
	var rim := MeshInstance3D.new()
	rim.mesh = ring
	rim.position = Vector3(0, height, rim_z)
	world.add_child(rim)
	# Light, tapered net: enough detail to read a made basket without a heavy mesh.
	var net_color := Color(0.91, 0.91, 0.85)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var b := TAU * float(i + 1) / 12.0
		var top := Vector3(cos(a) * 0.22, height, rim_z + sin(a) * 0.22)
		var bottom := Vector3(cos(b) * 0.14, height - 0.42, rim_z + sin(b) * 0.14)
		_line(world, top, bottom, 0.012, net_color)

func sync() -> void:
	if not visible or camera == null:
		return
	var p: Vector2 = court.player_pos
	camera.position = Vector3(p.y * SCALE, 1.65 + court._meter_lift() * SCALE, -p.x * SCALE)
	var target := Vector3(0, Court.RIM_HEIGHT * SCALE, -court.RIM.x * SCALE)
	# Avoid look_at's zero-length direction directly under the rim.
	if Vector2(camera.position.x - target.x, camera.position.z - target.z).length() > 0.05:
		camera.look_at(target, Vector3.UP)
	ball.visible = court.ball_live or court.ball_recall
	hand_ball.visible = not ball.visible
	if ball.visible:
		ball.position = Vector3(court.ball_pos.y * SCALE, maxf(court.ball_h * SCALE, 0.15), -court.ball_pos.x * SCALE)
	hand_ball.position = Vector3(0.14, -0.34 - 0.14 * absf(sin(court.dribble_t)), -0.75)
	for i in mini(people.size(), court.npcs.size()):
		var npc_pos: Vector2 = court.npcs[i]["pos"]
		people[i].position = Vector3(npc_pos.y * SCALE, 0, -npc_pos.x * SCALE)
