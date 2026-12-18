extends Node3D
## Lightweight, world-space rain for the outdoor first-person court only.
## Drops descend vertically and spawn short-lived expanding ripples at ground
## height. This is visual simulation, not hundreds of physics bodies.
const DROP_COUNT := 240
const SPLASH_COUNT := 80
const FALL_SPEED := 12.0
const SPLASH_TIME := 0.24
const AREA := 9.0
var drops: MultiMeshInstance3D
var splashes: MultiMeshInstance3D
var drop_positions: Array[Vector3] = []
var splash_positions: Array[Vector3] = []
var splash_ages: Array[float] = []
var splash_cursor := 0
var impact_count := 0
var initialized := false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 17931
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.70, 0.82, 0.93, 0.55)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var drop_mesh := CylinderMesh.new()
	drop_mesh.top_radius = 0.012
	drop_mesh.bottom_radius = 0.012
	drop_mesh.height = 0.30
	drop_mesh.radial_segments = 4
	drop_mesh.material = drop_mat
	drops = _instances("RainDrops3D", drop_mesh, DROP_COUNT, false)
	var ripple_mat := StandardMaterial3D.new()
	ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ripple_mat.vertex_color_use_as_albedo = true
	ripple_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vertices := PackedVector3Array()
	for i in 16:
		var a: float = TAU * float(i) / 16.0
		var b: float = TAU * float(i + 1) / 16.0
		var inner_a := Vector3(cos(a) * 0.72, 0, sin(a) * 0.72)
		var inner_b := Vector3(cos(b) * 0.72, 0, sin(b) * 0.72)
		var outer_a := Vector3(cos(a), 0, sin(a))
		var outer_b := Vector3(cos(b), 0, sin(b))
		vertices.append_array(PackedVector3Array([inner_a, outer_a, outer_b, inner_a, outer_b, inner_b]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var ripple_mesh := ArrayMesh.new()
	ripple_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ripple_mesh.surface_set_material(0, ripple_mat)
	splashes = _instances("RainSplashes3D", ripple_mesh, SPLASH_COUNT, true)
	for i in DROP_COUNT:
		drop_positions.append(Vector3.ZERO)
	for i in SPLASH_COUNT:
		splash_positions.append(Vector3.ZERO)
		splash_ages.append(SPLASH_TIME)
	visible = false

func _instances(node_name: String, mesh: Mesh, count: int, color: bool) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = color
	multi.mesh = mesh
	multi.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	add_child(node)
	return node

func ground_height(p: Vector3) -> float:
	# Court top and markings sit around y=.06; surrounding grass/paths at zero.
	if absf(p.x) <= Court.COURT_H * 0.5 * 0.016 and absf(p.z) <= Court.COURT_W * 0.5 * 0.016:
		return 0.068
	return 0.025

func _respawn(center: Vector3, initial: bool) -> Vector3:
	var x: float = center.x + rng.randf_range(-AREA, AREA)
	var z: float = center.z + rng.randf_range(-AREA, AREA)
	var y: float = rng.randf_range(0.3, 8.5) if initial else rng.randf_range(7.0, 9.0)
	return Vector3(x, y, z)

func advance(delta: float, center: Vector3, raining: bool) -> void:
	visible = raining
	if not raining:
		initialized = false
		return
	if not initialized:
		for i in DROP_COUNT:
			drop_positions[i] = _respawn(center, true)
		for i in SPLASH_COUNT:
			splash_ages[i] = SPLASH_TIME
		initialized = true
	var dt: float = clampf(delta, 0.0, 0.05)
	for i in DROP_COUNT:
		var pos: Vector3 = drop_positions[i]
		pos.y -= FALL_SPEED * dt
		if absf(pos.x - center.x) > AREA + 2.0 or absf(pos.z - center.z) > AREA + 2.0:
			pos = _respawn(center, false)
		elif pos.y <= ground_height(pos):
			splash_positions[splash_cursor] = Vector3(pos.x, ground_height(pos), pos.z)
			splash_ages[splash_cursor] = 0.0
			splash_cursor = (splash_cursor + 1) % SPLASH_COUNT
			impact_count += 1
			pos = _respawn(center, false)
		drop_positions[i] = pos
		drops.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
	for i in SPLASH_COUNT:
		splash_ages[i] += dt
		var age: float = splash_ages[i] / SPLASH_TIME
		if age >= 1.0:
			splashes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -100, 0)))
		else:
			var radius: float = lerpf(0.025, 0.14, age)
			splashes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(radius, 1.0, radius)), splash_positions[i]))
			splashes.multimesh.set_instance_color(i, Color(0.72, 0.84, 0.92, 0.50 * (1.0 - age)))
