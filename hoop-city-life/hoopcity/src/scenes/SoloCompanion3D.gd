extends Node3D
## Lightweight articulated HCL-style companion; simulation remains in SoloCourt.
var torso: MeshInstance3D
var head: Node3D
var hips: MeshInstance3D
var limbs: Array[Dictionary] = []
var phase := 0.0
var walk_amount := 0.0
var last_court_pos := Vector2.ZERO
var have_position := false
var facing_dir := Vector2.RIGHT

func setup(look: Dictionary) -> void:
	var skin: Color = look.get("skin", Color(0.72, 0.53, 0.38))
	var shirt: Color = look.get("jersey", Color(0.23, 0.42, 0.72))
	var shorts: Color = look.get("shorts", Color(0.16, 0.20, 0.26))
	var shoe: Color = look.get("shoes", Color(0.9, 0.9, 0.9))
	var hair: Color = look.get("hair", Color(0.15, 0.11, 0.09))
	# Tapered clothing instead of inflated ellipsoids: shoulders and waist
	# belong to one continuous silhouette, with narrower body depth.
	torso = _rounded_torso(shirt)
	hips = _part(shorts, Vector3(0.185, 0.16, 0.125), Vector3(0, 0.95, 0))
	head = Node3D.new()
	add_child(head)
	head.position = Vector3(0, 1.72, 0)
	_part(skin, Vector3(0.075, 0.115, 0.075), Vector3(0, -0.16, 0), head)
	_part(skin, Vector3(0.125, 0.155, 0.112), Vector3(0, 0.02, 0), head)
	_part(hair, Vector3(0.122, 0.065, 0.105), Vector3(0, 0.145, 0.015), head)
	_part(skin.lightened(0.02), Vector3(0.025, 0.037, 0.025), Vector3(0, 0.008, -0.112), head)
	_part(skin.darkened(0.30), Vector3(0.029, 0.007, 0.006), Vector3(0, -0.055, -0.108), head)
	# Features are on the front, not a billboard that always faces the viewer.
	for side in [-1.0, 1.0]:
		_part(Color(0.09, 0.07, 0.06), Vector3(0.012, 0.014, 0.008), Vector3(side * 0.049, 0.04, -0.108), head)
		_part(skin, Vector3(0.025, 0.04, 0.025), Vector3(side * 0.126, 0.02, 0), head)
		var sleeve := _part(shirt, Vector3(0.064, 0.075, 0.069), Vector3(side * 0.245, 1.34, 0))
		var upper := _cylinder(skin, 1.0, 0.85, 2.0, Vector3.ZERO)
		var forearm := _cylinder(skin, 0.88, 0.72, 2.0, Vector3.ZERO)
		var elbow_joint := _part(skin, Vector3(0.053, 0.053, 0.053), Vector3.ZERO)
		var hand := _part(skin, Vector3(0.043, 0.062, 0.028), Vector3.ZERO)
		var thigh := _cylinder(shorts, 1.0, 0.9, 2.0, Vector3.ZERO)
		var shin := _cylinder(skin, 1.0, 0.72, 2.0, Vector3.ZERO)
		var knee_joint := _part(skin, Vector3(0.067, 0.067, 0.067), Vector3.ZERO)
		var foot := _part(shoe, Vector3(0.075, 0.052, 0.145), Vector3.ZERO)
		limbs.append({"side": side, "sleeve": sleeve, "upper": upper, "forearm": forearm, "elbow": elbow_joint, "hand": hand, "thigh": thigh, "shin": shin, "knee": knee_joint, "foot": foot})
	var shadow := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.32
	disk.bottom_radius = 0.32
	disk.height = 0.006
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.02, 0.20)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disk.material = mat
	shadow.mesh = disk
	shadow.position.y = 0.065
	add_child(shadow)

func _part(col: Color, size: Vector3, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.scale = size
	(parent if parent != null else self).add_child(node)
	return node

func _rounded_torso(col: Color) -> MeshInstance3D:
	# One smooth continuous garment from waist through shoulders to neck.
	var profile := [
		Vector3(0.16, -0.30, 0.12), Vector3(0.18, -0.27, 0.13),
		Vector3(0.18, -0.18, 0.13), Vector3(0.19, -0.07, 0.14),
		Vector3(0.205, 0.05, 0.145), Vector3(0.225, 0.15, 0.14),
		Vector3(0.225, 0.22, 0.13), Vector3(0.195, 0.27, 0.12),
		Vector3(0.13, 0.30, 0.09), Vector3(0.09, 0.315, 0.075),
	]
	var mesh := _smooth_profile(profile)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = Vector3(0, 1.22, 0)
	add_child(node)
	return node

func _two_bone(root: Vector3, target: Vector3, upper_length: float, lower_length: float, bend_hint: Vector3) -> Array[Vector3]:
	# Fixed-size upper/lower segments; unreachable targets are clamped rather
	# than stretching a limb. The bend hint selects the natural joint side.
	var direction := target - root
	var distance: float = direction.length()
	if distance < 0.0001:
		direction = Vector3.DOWN
	else:
		direction /= distance
	var reach: float = clampf(distance, absf(upper_length - lower_length) + 0.001, upper_length + lower_length - 0.001)
	var end := root + direction * reach
	var along: float = (upper_length * upper_length - lower_length * lower_length + reach * reach) / (2.0 * reach)
	var offset: float = sqrt(maxf(upper_length * upper_length - along * along, 0.0))
	var bend := bend_hint - direction * bend_hint.dot(direction)
	if bend.length_squared() < 0.0001:
		bend = direction.cross(Vector3.RIGHT if absf(direction.x) < 0.8 else Vector3.UP)
	var joint := root + direction * along + bend.normalized() * offset
	return [joint, end]

func _smooth_profile(profile: Array) -> ArrayMesh:
	# Explicit shared normals make the silhouette rounded across both the
	# vertical rings and the seam (unindexed triangles had faceted shading).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 32
	for r in profile.size() - 1:
		for j in segments:
			for corner in [[r, j], [r + 1, j], [r, j + 1], [r, j + 1], [r + 1, j], [r + 1, j + 1]]:
				var k: int = corner[0]
				var angle: float = TAU * int(corner[1]) / segments
				var p: Vector3 = profile[k]
				var before: Vector3 = profile[maxi(k - 1, 0)]
				var after: Vector3 = profile[mini(k + 1, profile.size() - 1)]
				var tangent := Vector3(-sin(angle) * p.x, 0, cos(angle) * p.z)
				var vertical := Vector3(cos(angle) * (after.x - before.x), after.y - before.y, sin(angle) * (after.z - before.z))
				st.set_normal(vertical.cross(tangent).normalized())
				st.add_vertex(Vector3(cos(angle) * p.x, p.y, sin(angle) * p.z))
	return st.commit()

func _cylinder(col: Color, top: float, bottom: float, height: float, pos: Vector3, depth: float = 1.0, parent: Node3D = null) -> MeshInstance3D:
	# Rounded tapered limb with no flat, square-looking end caps. Bone
	# endpoints and scales remain unchanged by this cosmetic mesh.
	var h: float = height * 0.5
	var profile := [Vector3(bottom * 0.55, -h, bottom * 0.55),
		Vector3(bottom * 0.90, -h * 0.96, bottom * 0.90),
		Vector3(bottom, -h * 0.80, bottom), Vector3(bottom * 0.98, -h * 0.48, bottom * 0.98),
		Vector3((top + bottom) * 0.5, 0, (top + bottom) * 0.5),
		Vector3(top * 0.98, h * 0.48, top * 0.98), Vector3(top, h * 0.80, top),
		Vector3(top * 0.90, h * 0.96, top * 0.90), Vector3(top * 0.55, h, top * 0.55)]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = _smooth_profile(profile)
	node.material_override = mat
	node.position = pos
	node.scale.z = depth
	(parent if parent != null else self).add_child(node)
	return node

func _segment(mesh: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	mesh.position = (a + b) * 0.5
	var diff := b - a
	if diff.length_squared() > 0.0001:
		mesh.basis = Basis.looking_at(diff.normalized(), Vector3.UP if absf(diff.normalized().y) < 0.98 else Vector3.FORWARD) * Basis(Vector3.RIGHT, PI * 0.5)
	mesh.scale = Vector3(radius, maxf(diff.length() * 0.54, 0.01), radius)

func update_pose(npc: Dictionary, player: Vector2, ball_pos: Vector2, ball_h: float, delta: float, scale_factor: float, shooting_rim: Vector2 = Vector2.ZERO) -> void:
	var court_pos: Vector2 = npc.get("pos", Vector2.ZERO)
	var displacement := court_pos - last_court_pos if have_position else Vector2.ZERO
	last_court_pos = court_pos
	have_position = true
	position = Vector3(court_pos.y * scale_factor, 0, -court_pos.x * scale_factor)
	var state: String = npc.get("state", "wait")
	var to_face: Vector2 = displacement if displacement.length_squared() > 0.01 else player - court_pos
	if state in ["wait", "windup", "shoot"]:
		to_face = shooting_rim - court_pos
	elif state == "rebound_pickup":
		to_face = ball_pos - court_pos
	if to_face.length_squared() > 1.0:
		facing_dir = to_face.normalized()
	var direction := Vector3(facing_dir.y, 0, -facing_dir.x)
	var desired_yaw := atan2(-direction.x, -direction.z)
	rotation.y = desired_yaw if state in ["windup", "shoot"] else lerp_angle(rotation.y, desired_yaw, clampf(delta * 7.0, 0.0, 1.0))
	var moving: bool = bool(npc.get("moving", false))
	walk_amount = move_toward(walk_amount, 1.0 if moving else 0.0, delta * 5.0)
	phase += displacement.length() * scale_factor * 7.0
	var gather: float = 0.0
	if state == "rebound_pickup":
		var progress: float = clampf(float(npc.get("pickup_t", 0.0)) / 0.75, 0.0, 1.0)
		gather = smoothstep(0.0, 0.30, progress) * (1.0 - smoothstep(0.55, 1.0, progress))
	elif state == "rest":
		gather = 0.45
	var shot_pose := 0.0
	if state == "windup":
		shot_pose = smoothstep(0.0, 1.0, clampf(float(npc.get("t", 0.0)) / float(npc.get("shot_duration", 0.6)), 0.0, 1.0))
	elif state == "shoot":
		shot_pose = 1.0 - smoothstep(0.12, 0.6, float(npc.get("t", 0.0)))
	var pass_t: float = clampf(float(npc.get("pass_t", 0.0)) / 0.35, 0.0, 1.0) if state == "rebound_pass" else 0.0
	var lean: float = gather * 0.52
	torso.position = Vector3(0, 1.22 - lean, -gather * 0.16)
	torso.rotation.x = -gather * 0.48
	head.position = Vector3(0, 1.72 - lean, -gather * 0.20)
	head.rotation.x = -gather * 0.20
	hips.position.y = 0.95 - gather * 0.31
	for limb in limbs:
		var side: float = limb["side"]
		var step: float = sin(phase + (PI if side > 0 else 0.0)) * walk_amount
		var hip := Vector3(side * 0.13, 0.93 - gather * 0.31, 0)
		var ankle := Vector3(side * 0.13, 0.10 + maxf(step, 0.0) * 0.06, step * 0.16)
		var leg_joints: Array[Vector3] = _two_bone(hip, ankle, 0.43, 0.43, Vector3(0, 0, -1))
		var knee: Vector3 = leg_joints[0]
		ankle = leg_joints[1]
		_segment(limb["thigh"], hip, knee, 0.105)
		_segment(limb["shin"], knee, ankle, 0.065)
		limb["knee"].position = knee
		limb["foot"].position = ankle + Vector3(0, -0.025, -0.08)
		limb["foot"].rotation.x = -step * 0.12
		var shoulder := Vector3(side * 0.245, 1.35 - lean, -gather * 0.16)
		var elbow := Vector3(side * 0.295, 1.07 - lean, step * 0.09 - gather * 0.16)
		var wrist := Vector3(side * 0.28, 0.73 - lean, step * 0.15 - gather * 0.24)
		if state == "rebound_pickup":
			var ball_world := Vector3(ball_pos.y * scale_factor, maxf(ball_h * scale_factor + 0.125, 0.125), -ball_pos.x * scale_factor)
			var reach: Vector3 = to_local(ball_world) + Vector3(side * 0.09, 0.06, 0)
			wrist = wrist.lerp(reach, smoothstep(0.0, 0.26, float(npc.get("pickup_t", 0.0))))
		elif state in ["windup", "shoot"]:
			# Lift the ball from chest to above the forehead, finish toward hoop.
			wrist = Vector3(side * 0.12, 1.18, -0.34).lerp(Vector3(side * 0.10, 1.88, -0.25), shot_pose)
		elif state == "rebound_pass":
			wrist = wrist.lerp(Vector3(side * 0.14, 1.08, -0.55), sin(pass_t * PI * 0.75))
			elbow = shoulder.lerp(wrist, 0.5) + Vector3(side * 0.09, -0.08, 0.10)
		var arm_joints: Array[Vector3] = _two_bone(shoulder, wrist, 0.34, 0.31, Vector3(side * 0.8, 0, 0.6))
		elbow = arm_joints[0]
		wrist = arm_joints[1]
		limb["sleeve"].position = shoulder
		_segment(limb["upper"], shoulder, elbow, 0.065)
		_segment(limb["forearm"], elbow, wrist, 0.052)
		limb["elbow"].position = elbow
		limb["hand"].position = wrist
