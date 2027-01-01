extends CanvasLayer
## Experimental view of the existing SoloCourt simulation. It does not own
## gameplay, scoring or physics; disabling it returns to the original view.
const SCALE := 0.016
var viewport: SubViewport
var camera: Camera3D
var body_rig: Node3D
var lower_body: Node3D
var legs: Array[Dictionary] = []
var ball: MeshInstance3D
var hand_ball: MeshInstance3D
var ball_shadow: MeshInstance3D
var player_shadow: MeshInstance3D
var people: Array[Node3D] = []
var npc_balls: Array[MeshInstance3D] = []
var outdoor_view := false
var sky_colors: ProceduralSkyMaterial
var sun_light: DirectionalLight3D
var scene_environment: Environment
var last_night := -1.0
var last_sky_weather := ""
var street_moon: MeshInstance3D
var street_stars: MultiMeshInstance3D
var street_rain
var street_lamps: Array[OmniLight3D] = []
var street_lamp_material: StandardMaterial3D
# Batched windows share two materials, so night lights update without hundreds
# of individual draw calls or realtime lights on phones.
var street_dark_windows: Array[Transform3D] = []
var street_lit_windows: Array[Transform3D] = []
var street_window_dark_mat: StandardMaterial3D
var street_window_lit_mat: StandardMaterial3D
var court
var arms: Array[Dictionary] = []
var net_strands: Array[Dictionary] = []
var left_net_strands: Array[Dictionary] = []
var left_net_rim: Vector3
var net_rim: Vector3
var rim_pivot: Node3D
var center_logo: MeshInstance3D
var side_graffiti: Label3D
var camera_initialized := false
var view_pos := Vector3.ZERO
var view_direction := Vector3.FORWARD
var last_loaded_ball := Vector3.ZERO
var shot_release_start := Vector3.ZERO
var shot_release_world := Vector3.ZERO
var shot_visual_active := false
var had_shot_load := false
var last_player_pos := Vector2.ZERO
var motion_initialized := false
var stride_phase := 0.0
var stride_amount := 0.0
var landing_pulse := 0.0
var previous_dunk_phase := ""
var previous_layup_left := 0.0
var free_yaw := 0.0
var free_pitch := 0.0
var free_initialized := false
var previous_assisted := false
var look_touch := -1
var mouse_captured := false
var training_cones: Array[RigidBody3D] = []
var held_cone: RigidBody3D
var training_dummy: Node3D
var held_dummy := false
var locker_pos := Vector3.ZERO
var locker_doors: Array[Node3D] = []
var locker_is_open := false
var locker_tween: Tween


func setup(source: Node2D, outdoor: bool) -> void:
	court = source
	outdoor_view = outdoor
	layer = 10
	# Render to a texture rather than using SubViewportContainer's stretch,
	# which forces a lower logical resolution when the window is scaled up.
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	add_child(viewport)
	var picture := TextureRect.new()
	picture.name = "FirstPersonPicture"
	picture.texture = viewport.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(picture)
	_resize_render_target()
	get_window().size_changed.connect(_resize_render_target)
	var world := Node3D.new()
	viewport.add_child(world)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	if outdoor:
		var sky := Sky.new()
		var sky_material := ProceduralSkyMaterial.new()
		sky_colors = sky_material
		sky_material.sky_top_color = Color(0.24, 0.43, 0.65)
		sky_material.sky_horizon_color = Color(0.75, 0.83, 0.86)
		sky_material.ground_bottom_color = Color(0.25, 0.34, 0.22)
		sky_material.ground_horizon_color = Color(0.60, 0.70, 0.66)
		sky.sky_material = sky_material
		environment.sky = sky
		environment.background_mode = Environment.BG_SKY
	else:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color(0.16, 0.18, 0.22)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.88, 0.93)
	environment.ambient_light_energy = 0.9
	env.environment = environment
	scene_environment = environment
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.8
	world.add_child(sun)
	var ground := _box(world, Vector3(0, -0.09, 0), Vector3(180, 0.15, 180) if outdoor else Vector3(20, 0.15, 34), Color(0.22, 0.38, 0.19) if outdoor else Color(0.11, 0.12, 0.15))
	if outdoor:
		ground.name = "StreetContinuousGround"
		ground.material_override = _street_grass_material()
	var floor := _box(world, Vector3(0, 0, 0), Vector3(Court.COURT_H * SCALE, 0.08, Court.COURT_W * SCALE), Color.WHITE)
	floor.material_override = _floor_material(outdoor)
	var width := Court.COURT_H * SCALE
	var length := Court.COURT_W * SCALE
	var white := Color(0.88, 0.88, 0.80)
	_make_backdrop(world, outdoor, width, length)
	if outdoor:
		_finish_street_windows(world)
	for x in [-width / 2.0, width / 2.0]:
		_box(world, Vector3(x, 0.05, 0), Vector3(0.045, 0.01, length), white)
	for z in [-length / 2.0, 0.0, length / 2.0]:
		_box(world, Vector3(0, 0.05, z), Vector3(width, 0.01, 0.045), white)
	# Court markings and key: readable references for distance and positioning.
	_circle(world, Vector3(0, 0.056, 0), 1.8, white)
	_add_center_logo(world)
	for side in [-1.0, 1.0]:
		var end_z: float = -side * length * 0.5
		var free_z: float = end_z + side * 5.8
		var floor_col: Color = CourtStage.street_colours()["asphalt"] if outdoor else CourtStage.floor_colours()["base"]
		var paint_col: Color = CourtStage.street_colours()["key"] if outdoor else CourtStage.floor_colours()["paint"]
		var painted: Color = floor_col.blend(paint_col)
		painted.a = 1.0
		_box(world, Vector3(0, 0.044, (end_z + free_z) * 0.5), Vector3(4.90, 0.008, 5.8), painted)
		if outdoor:
			_street_semicircle(world, free_z, side)
		for x in [-2.45, 2.45]:
			_box(world, Vector3(x, 0.056, (end_z + free_z) * 0.5), Vector3(0.045, 0.01, 5.8), white)
		_box(world, Vector3(0, 0.056, free_z), Vector3(4.9, 0.01, 0.045), white)
		if outdoor:
			_street_free_throw_lines(world, free_z, side, white)
		else:
			_circle(world, Vector3(0, 0.057, free_z), 1.8, white)
		# Three point line: arc plus the short parallel sections near the baseline.
		var rim_z: float = -side * (Court.COURT_W * 0.5 - Court.FIBA_HOOP_INSET) * SCALE
		_three_point_line(world, rim_z, end_z, side, white)
		if outdoor:
			_street_lane_details(world, end_z, rim_z, side, white)
		_make_hoop(world, side)
	if outdoor:
		_add_asphalt_cracks(world)
	camera = Camera3D.new()
	camera.fov = 85.0
	camera.near = 0.05
	world.add_child(camera)
	camera.current = true
	# The dribbling body stays level with the court as the eyes tilt.
	body_rig = Node3D.new()
	camera.add_child(body_rig)
	ball = _sphere(world, 0.125, Color(0.78, 0.32, 0.09))
	hand_ball = _sphere(body_rig, 0.125, Color(0.78, 0.32, 0.09))
	var leather := _ball_material()
	for sphere in [ball, hand_ball]:
		sphere.material_override = leather
		var ball_mesh: SphereMesh = sphere.mesh
		ball_mesh.radial_segments = 24
		ball_mesh.rings = 12
	_ball_seams(ball)
	_ball_seams(hand_ball)
	var shadow_mesh := CylinderMesh.new()
	shadow_mesh.top_radius = 0.18
	shadow_mesh.bottom_radius = 0.18
	shadow_mesh.height = 0.005
	shadow_mesh.radial_segments = 20
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.02, 0.025, 0.03, 0.28)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mesh.material = shadow_mat
	ball_shadow = MeshInstance3D.new()
	ball_shadow.mesh = shadow_mesh
	ball_shadow.visible = false
	world.add_child(ball_shadow)
	player_shadow = _soft_shadow(world)
	# Two articulated arms are driven from the ball/shot/dunk state each frame.
	var skin: Color = Game.skin_color()
	_make_player_body(skin)
	for side in [-1.0, 1.0]:
		# One continuously tapered mesh bends through the elbow, rather than
		# showing detached ellipsoids. The hidden guides still drive the pose.
		var upper := _sphere(body_rig, 1.0, skin)
		var forearm := _sphere(body_rig, 1.0, skin)
		var elbow_joint := _sphere(body_rig, 0.085, skin)
		var wrist_joint := _sphere(body_rig, 0.070, skin)
		var smooth_arm := MeshInstance3D.new()
		smooth_arm.name = "SmoothArmLeft" if side < 0.0 else "SmoothArmRight"
		smooth_arm.mesh = ImmediateMesh.new()
		var arm_mat := _material(skin)
		arm_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		smooth_arm.material_override = arm_mat
		body_rig.add_child(smooth_arm)
		var palm := Node3D.new()
		palm.name = "LeftHand" if side < 0.0 else "RightHand"
		body_rig.add_child(palm)
		var palm_pad := _sphere(palm, 1.0, skin)
		palm_pad.scale = Vector3(0.071, 0.026, 0.087)
		# Tapered, gently fanned fingers, scaled in hand space rather than
		# distorted by the palm. Thumb is mirrored for the other hand.
		for i in 4:
			var finger := _sphere(palm, 1.0, skin)
			var finger_length: float = [0.060, 0.073, 0.071, 0.056][i]
			finger.scale = Vector3(0.013, 0.013, finger_length * 0.5)
			finger.position = Vector3((float(i) - 1.5) * 0.030, -0.001, -0.075 - finger_length * 0.36)
			finger.rotation_degrees.y = (float(i) - 1.5) * 5.0
		var thumb := _sphere(palm, 1.0, skin)
		thumb.scale = Vector3(0.018, 0.015, 0.040)
		thumb.position = Vector3(-side * 0.073, -0.004, -0.020)
		thumb.rotation_degrees.y = side * 48.0
		arms.append({"side": side, "upper": upper, "forearm": forearm, "elbow": elbow_joint, "wrist": wrist_joint, "palm": palm, "smooth": smooth_arm})

	for i in mini(court.npcs.size(), 3):
		var person = preload("res://src/scenes/SoloCompanion3D.gd").new()
		world.add_child(person)
		person.setup(court.npcs[i]["look"])
		people.append(person)
		var npc_ball := _sphere(world, 0.125, Color(0.78, 0.32, 0.09))
		npc_ball.material_override = leather
		_ball_seams(npc_ball)
		npc_ball.visible = false
		npc_balls.append(npc_ball)
	if court.has_method("_talk_to_nearby") and not court.pregame_warmup and not outdoor:
		_make_training_equipment(world, width, length)
	_update_lighting()

func _make_training_equipment(world: Node3D, width: float, length: float) -> void:
	# Just beyond the near sideline. Its front is the -X face, toward the
	# playing surface; both hinged doors swing out toward the player.
	locker_pos = Vector3(width * 0.5 + 0.52, 0, length * 0.22)
	var cabinet := Node3D.new()
	cabinet.name = "TrainingLocker"
	cabinet.position = locker_pos
	world.add_child(cabinet)
	var shell := Color(0.20, 0.24, 0.27)
	var trim := Color(0.31, 0.35, 0.37)
	_box(cabinet, Vector3(0.35, 0.73, 0), Vector3(0.06, 1.46, 1.04), shell)
	for z in [-0.49, 0.49]:
		_box(cabinet, Vector3(0, 0.73, z), Vector3(0.76, 1.46, 0.06), shell)
	for y in [0.04, 1.42]:
		_box(cabinet, Vector3(0, y, 0), Vector3(0.76, 0.08, 1.04), shell)
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "LockerDoorLeft" if side < 0 else "LockerDoorRight"
		hinge.position = Vector3(-0.39, 0, side * 0.5)
		cabinet.add_child(hinge)
		_box(hinge, Vector3(0, 0.73, -side * 0.25), Vector3(0.045, 1.36, 0.49), trim)
		_box(hinge, Vector3(-0.03, 0.75, -side * 0.43), Vector3(0.04, 0.10, 0.025), Color(0.12, 0.14, 0.15))
		for y in [1.03, 1.10, 1.17]:
			_box(hinge, Vector3(-0.027, y, -side * 0.25), Vector3(0.01, 0.012, 0.21), Color(0.12, 0.14, 0.15))
		locker_doors.append(hinge)
	# Only these objects use this hidden collision floor; normal court gameplay
	# remains in the original 2D simulation.
	var floor_body := StaticBody3D.new()
	world.add_child(floor_body)
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(width + 8.0, 0.1, length + 8.0)
	floor_shape.shape = floor_box
	floor_shape.position.y = -0.01
	floor_body.add_child(floor_shape)
	for i in 3:
		var cone := RigidBody3D.new()
		cone.name = "TrainingCone%d" % i
		cone.mass = 0.45
		cone.continuous_cd = true
		cone.freeze = true
		cone.set_meta("stored", true)
		world.add_child(cone)
		cone.position = locker_pos + Vector3(-0.13, 0.27, -0.30 + i * 0.30)
		cone.set_meta("slot", i)
		cone.visible = false
		var collision := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.14
		shape.height = 0.38
		collision.shape = shape
		cone.add_child(collision)
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.008
		mesh.bottom_radius = 0.13
		mesh.height = 0.34
		mesh.radial_segments = 24
		var cone_visual := MeshInstance3D.new()
		cone_visual.mesh = mesh
		cone_visual.material_override = _material(Color(1.0, 0.33, 0.025))
		cone_visual.position.y = 0.02
		cone.add_child(cone_visual)
		_box(cone, Vector3(0, -0.16, 0), Vector3(0.28, 0.045, 0.28), Color(0.95, 0.27, 0.02))
		training_cones.append(cone)
	_make_training_dummy(world)

func _make_training_dummy(world: Node3D) -> void:
	# Inspired by real basketball defender dummies: weighted base, support
	# pole, padded human-shaped target and raised arms; visual inspiration:
	# https://franklinsports.com/basketball-blocking-defender
	training_dummy = Node3D.new()
	training_dummy.name = "TrainingDefender"
	training_dummy.set_meta("stored", true)
	world.add_child(training_dummy)
	var dark := Color(0.14, 0.16, 0.19)
	var pad := Color(0.90, 0.36, 0.07)
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.28
	base_mesh.bottom_radius = 0.31
	base_mesh.height = 0.09
	base_mesh.radial_segments = 24
	var base := MeshInstance3D.new()
	base.mesh = base_mesh
	base.material_override = _material(dark)
	base.position.y = 0.045
	training_dummy.add_child(base)
	_line(training_dummy, Vector3(0, 0.08, 0), Vector3(0, 1.38, 0), 0.065, dark)
	var torso := _sphere(training_dummy, 1.0, pad)
	torso.scale = Vector3(0.26, 0.39, 0.09)
	torso.position.y = 1.27
	var head := _sphere(training_dummy, 1.0, pad)
	head.scale = Vector3(0.13, 0.17, 0.085)
	head.position.y = 1.80
	for side in [-1.0, 1.0]:
		_line(training_dummy, Vector3(side * 0.19, 1.49, 0), Vector3(side * 0.47, 1.93, 0), 0.10, pad)
		var hand := _sphere(training_dummy, 1.0, pad)
		hand.scale = Vector3(0.075, 0.095, 0.055)
		hand.position = Vector3(side * 0.47, 1.93, 0)
	_reset_stored_dummy()

func _reset_stored_dummy() -> void:
	training_dummy.set_meta("stored", true)
	training_dummy.position = locker_pos + Vector3(0.17, 0.09, 0)
	training_dummy.rotation = Vector3.ZERO
	training_dummy.scale = Vector3(0.30, 0.55, 0.33)
	training_dummy.visible = locker_is_open
	held_dummy = false

func return_held_equipment() -> bool:
	if not near_locker():
		return false
	if held_cone != null:
		var cone := held_cone
		cone.freeze = true
		cone.linear_velocity = Vector3.ZERO
		cone.angular_velocity = Vector3.ZERO
		cone.rotation = Vector3.ZERO
		cone.position = locker_pos + Vector3(-0.13, 0.27, -0.30 + int(cone.get_meta("slot")) * 0.30)
		cone.set_meta("stored", true)
		cone.visible = locker_is_open
		held_cone = null
		return true
	if held_dummy:
		_reset_stored_dummy()
		return true
	return false

func take_stored_dummy() -> bool:
	if held_cone != null or held_dummy or training_dummy == null or not training_dummy.get_meta("stored"):
		return false
	training_dummy.set_meta("stored", false)
	training_dummy.visible = true
	training_dummy.scale = Vector3.ONE
	held_dummy = true
	return true

func near_training_dummy() -> bool:
	if training_dummy == null or held_dummy or training_dummy.get_meta("stored"):
		return false
	var player := Vector2(court.player_pos.y * SCALE, -court.player_pos.x * SCALE)
	return player.distance_to(Vector2(training_dummy.global_position.x, training_dummy.global_position.z)) < 1.35

func sync_training_carry_2d() -> void:
	# 2D and 3D share world-space objects. Keep the carried object at the
	# player's side even while the 3D viewport is hidden.
	if court.first_person_on:
		return
	var hand := Vector3(court.player_pos.y * SCALE + 0.27, 0.78, -court.player_pos.x * SCALE - court.facing * 0.26)
	if held_cone != null:
		held_cone.global_position = hand
		held_cone.global_rotation = Vector3.ZERO
	elif held_dummy:
		training_dummy.global_position = hand - Vector3(0, 0.48, 0)
		training_dummy.global_rotation = Vector3.ZERO

func dummy_action() -> void:
	if training_dummy == null or held_cone != null:
		return
	if held_dummy:
		var forward := Vector3(view_direction.x, 0, view_direction.z).normalized() if court.first_person_on else Vector3(0, 0, -court.facing)
		if forward.length_squared() < 0.01: forward = Vector3.FORWARD
		var player := Vector3(court.player_pos.y * SCALE, 0, -court.player_pos.x * SCALE)
		var place := player + forward * 0.95
		place.x = clampf(place.x, -Court.COURT_H * SCALE * 0.5 + 0.35, Court.COURT_H * SCALE * 0.5 - 0.35)
		place.z = clampf(place.z, -Court.COURT_W * SCALE * 0.5 + 0.35, Court.COURT_W * SCALE * 0.5 - 0.35)
		training_dummy.global_position = Vector3(place.x, 0.04, place.z)
		training_dummy.rotation = Vector3(0, atan2(-forward.x, -forward.z), 0)
		training_dummy.scale = Vector3.ONE
		held_dummy = false
	elif near_training_dummy():
		held_dummy = true

func avoid_training_dummy(player: Vector2) -> Vector2:
	if training_dummy == null or held_dummy or training_dummy.get_meta("stored"):
		return player
	var center := Vector2(-training_dummy.global_position.z / SCALE, training_dummy.global_position.x / SCALE)
	var offset := player - center
	var radius := 0.43 / SCALE
	if offset.length_squared() < radius * radius:
		if offset.length_squared() < 0.001:
			offset = Vector2.RIGHT
		return center + offset.normalized() * radius
	return player

func set_locker_open(open: bool) -> void:
	locker_is_open = open
	if locker_tween != null and locker_tween.is_valid():
		locker_tween.kill()
	locker_tween = create_tween().set_parallel(true)
	for i in locker_doors.size():
		locker_tween.tween_property(locker_doors[i], "rotation:y", (-1.35 if i == 0 else 1.35) if open else 0.0, 0.3)
	for cone in training_cones:
		if bool(cone.get_meta("stored", false)):
			cone.visible = open
	if training_dummy != null and training_dummy.get_meta("stored"):
		training_dummy.visible = open

func _nearby_training_cone() -> RigidBody3D:
	if held_cone != null:
		return held_cone
	if held_dummy:
		return null
	var player := Vector3(court.player_pos.y * SCALE, 0, -court.player_pos.x * SCALE)
	var best: RigidBody3D
	var nearest := 1.35
	for cone in training_cones:
		if bool(cone.get_meta("stored", false)):
			continue
		var distance := Vector2(player.x - cone.global_position.x, player.z - cone.global_position.z).length()
		if distance < nearest:
			nearest = distance
			best = cone
	return best

func near_locker() -> bool:
	if locker_doors.is_empty():
		return false
	var player := Vector2(court.player_pos.y * SCALE, -court.player_pos.x * SCALE)
	return player.distance_to(Vector2(locker_pos.x, locker_pos.z)) < 1.65

func stored_cone_count() -> int:
	var count := 0
	for cone in training_cones:
		if bool(cone.get_meta("stored", false)):
			count += 1
	return count

func take_stored_cone() -> bool:
	if held_cone != null or held_dummy:
		return false
	for cone in training_cones:
		if bool(cone.get_meta("stored", false)):
			cone.set_meta("stored", false)
			cone.visible = true
			held_cone = cone
			return true
	return false

func training_action() -> void:
	var cone := _nearby_training_cone()
	if cone == null:
		return
	if held_cone != null:
		cone.freeze = false
		cone.linear_velocity = Vector3.ZERO
		cone.angular_velocity = Vector3(0.2, 0.0, 0.12)
		cone.sleeping = false
		held_cone = null
	else:
		cone.freeze = true
		cone.linear_velocity = Vector3.ZERO
		cone.angular_velocity = Vector3.ZERO
		held_cone = cone

# Native window resolution up to a sensible cap; the existing optional
# low-performance setting deliberately keeps a lighter target.
func _render_size_for(window_size: Vector2i, low: bool, mobile: bool) -> Vector2i:
	var cap := Vector2(960.0, 540.0) if low else (Vector2(1600.0, 900.0) if mobile else Vector2(1920.0, 1080.0))
	var width: float = maxf(float(window_size.x), 1.0)
	var height: float = maxf(float(window_size.y), 1.0)
	var factor: float = minf(1.0, minf(cap.x / width, cap.y / height))
	return Vector2i(maxi(roundi(width * factor), 1), maxi(roundi(height * factor), 1))

func _resize_render_target() -> void:
	if viewport == null:
		return
	var mobile: bool = OS.has_feature("mobile")
	viewport.size = _render_size_for(get_window().size, bool(Settings.get_v("lowgfx", false)), mobile)
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if bool(Settings.get_v("lowgfx", false)) else Viewport.SCREEN_SPACE_AA_FXAA

# Only a drag starting on empty space on the right can claim the camera.
# Existing HUD and joystick receive their own touch index unchanged.
func _over_button(node: Node, pos: Vector2) -> bool:
	if node is BaseButton or node is TouchButton:
		var control: Control = node as Control
		if control.is_visible_in_tree() and control.get_global_rect().has_point(pos):
			return true
	for child in node.get_children():
		if _over_button(child, pos):
			return true
	return false

func _can_look_at(pos: Vector2) -> bool:
	if pos.x < get_viewport().get_visible_rect().size.x * 0.5:
		return false
	var hud: Node = court.match_scene.get_node("HUD") if court.has_method("local_has_ball") else court.hud_layer
	return not _over_button(hud, pos)

func _apply_look_drag(relative: Vector2) -> void:
	if not free_initialized:
		_initialize_free_look()
	var size: Vector2 = get_viewport().get_visible_rect().size
	free_yaw -= relative.x / maxf(size.x, 1.0) * 4.0
	free_pitch = clampf(free_pitch - relative.y / maxf(size.y, 1.0) * 2.5, -0.85, 0.85)

func _initialize_free_look() -> void:
	var forward := view_direction.normalized()
	free_yaw = atan2(-forward.x, -forward.z)
	free_pitch = asin(clampf(forward.y, -1.0, 1.0))
	free_initialized = true

func _desktop_mouse() -> bool:
	return not OS.has_feature("mobile") and not OS.has_feature("web")

func _capture_mouse() -> void:
	if not _desktop_mouse():
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	mouse_captured = true

func _release_mouse() -> void:
	if mouse_captured:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		mouse_captured = false

func _input(event: InputEvent) -> void:
	if court.has_method("_cone_action") and court.locker_menu_open:
		return
	if not visible or viewport == null or viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and _desktop_mouse():
		_release_mouse()
		get_viewport().set_input_as_handled()
		return
	# Touch continues to work on Android, independently of desktop mouse mode.
	if event is InputEventScreenTouch and event.device != -1:
		if event.pressed and look_touch == -1 and _can_look_at(event.position):
			look_touch = event.index
		elif not event.pressed and event.index == look_touch:
			look_touch = -1
	elif event is InputEventScreenDrag and event.index == look_touch and event.device != -1:
		_apply_look_drag(event.relative)
	elif _desktop_mouse() and event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT:
		# ESC exposes the cursor for HUD/menu interactions. Click empty space
		# to resume looking; never recapture a click on an actual control.
		if event.pressed and not mouse_captured and _can_look_at(event.position):
			_capture_mouse()
			get_viewport().set_input_as_handled()
	elif _desktop_mouse() and event is InputEventMouseMotion and event.device != -1 and mouse_captured:
		_apply_look_drag(event.relative)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		look_touch = -1
		_release_mouse()

func _exit_tree() -> void:
	_release_mouse()

func movement_from_view(stick: Vector2) -> Vector2:
	var forward := Vector2(-view_direction.z, view_direction.x).normalized()
	if forward.length_squared() < 0.001:
		forward = Vector2.RIGHT
	return (Vector2(-forward.y, forward.x) * stick.x - forward * stick.y).limit_length(1.0)

func set_rendering(enabled: bool) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	if enabled:
		_resize_render_target()
		_capture_mouse()
	else:
		look_touch = -1
		_release_mouse()

func _add_center_logo(world: Node3D) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.5, 2.5)
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/center_logo.png")
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	plane.material = material
	var logo := MeshInstance3D.new()
	logo.mesh = plane
	logo.position = Vector3(0, 0.052, 0)
	# Court space: screen right is -Z in 3D; the near sideline is +X.
	# This is a fixed court marking, never a billboard facing the camera.
	logo.rotation.y = PI * 0.5
	center_logo = logo
	world.add_child(logo)

func _update_lighting() -> void:
	if not outdoor_view or sky_colors == null:
		return
	var night: float = CourtStage.night_amount()
	var weather: String = WeatherArt.weather()
	if absf(night - last_night) < 0.01 and weather == last_sky_weather:
		return
	last_night = night
	last_sky_weather = weather
	var cloudiness: float = 0.55 if weather in ["rain", "snow"] else (0.30 if weather == "cloudy" else 0.0)
	var day_top := Color(0.78, 0.48, 0.36).lerp(Color(0.44, 0.48, 0.53), cloudiness)
	var day_horizon := Color(0.98, 0.69, 0.51).lerp(Color(0.66, 0.68, 0.70), cloudiness)
	sky_colors.sky_top_color = day_top.lerp(Color(0.045, 0.06, 0.14), night)
	sky_colors.sky_horizon_color = day_horizon.lerp(Color(0.18, 0.16, 0.22), night)
	# Match both sides of the horizon, avoiding the pale green seam.
	sky_colors.ground_horizon_color = sky_colors.sky_horizon_color
	sky_colors.ground_bottom_color = Color(0.25, 0.34, 0.22).lerp(Color(0.045, 0.06, 0.10), night)
	# ProceduralSky renders a sun disc for directional lights by default;
	# at night keep the light but suppress that disc so only our moon is visible.
	sun_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY if night > 0.25 else DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	sun_light.light_energy = lerpf(0.8, 0.35, night)
	scene_environment.ambient_light_energy = lerpf(0.9, 0.65, night)
	_set_street_window_night(night)
	_set_street_night_lighting(night)

func _make_backdrop(world: Node3D, outdoor: bool, width: float, length: float) -> void:
	if outdoor:
		# Low-poly park silhouettes keep the horizon readable without expensive assets.
		var fence := Color(0.18, 0.22, 0.21)
		_make_lateral_wall(world, width, length, fence)
		_make_street_neighbourhood(world, width, length)
		_make_street_park(world, width, length)
		_make_street_park_boundary(world, width, length)
		_make_street_roads(world, width, length)
		_make_street_grass(world, width, length)
		_make_street_lamps(world)
		_make_street_moon(world)
		_make_street_stars(world)
		street_rain = preload("res://src/scenes/StreetRain3D.gd").new()
		street_rain.name = "StreetRain3D"
		world.add_child(street_rain)
		for side in [-1.0, 1.0]:
			var z: float = side * (length * 0.5 + 1.3)
			var night: float = CourtStage.night_amount()
			var wall_col := Color(0.60, 0.58, 0.55).lerp(Color(0.17, 0.18, 0.22), night)
			_box(world, Vector3(0, 0.48, z), Vector3(width + 1.7, 0.96, 0.16), wall_col)
			# The same muted city-block palette used by CourtStage.
			for k in 9:
				var bx: float = -18.0 + float(k) * 4.5
				var bh: float = 5.0 + float((k * 7) % 5) * 1.15
				var block: Color = _street_building_colour(k + (4 if side > 0.0 else 0), night)
				var bz: float = z + side * 14.0
				var tower := _box(world, Vector3(bx, bh * 0.5, bz), Vector3(3.8, bh, 3.0), block)
				tower.name = "StreetDistantBuilding"
				# Roof ledge and rows of windows face the court, behind the fence.
				_box(world, Vector3(bx, bh + 0.08, bz), Vector3(4.0, 0.16, 3.15), block.darkened(0.18))
				_box(world, Vector3(bx, 0.72, bz - side * 1.52), Vector3(3.5, 1.15, 0.07), block.darkened(0.24))
				for row in int((bh - 1.0) / 1.35):
					_box(world, Vector3(bx, 0.64 + row * 1.35, bz - side * 1.53), Vector3(3.65, 0.055, 0.06), block.lightened(0.15))
					for col in 3:
						_add_street_window(Vector3(bx - 1.05 + col * 1.05, 1.15 + row * 1.35, bz - side * 1.51), Vector3(0.52, 0.70, 0.035), k * 37 + row * 11 + col)
			# Small red, blue and gold street tags echo CourtStage's graffiti.
			for k in 3:
				var tag_color: Color = [Color(0.86, 0.25, 0.30), Color(0.25, 0.55, 0.82), Color(0.95, 0.72, 0.20)][k]
				# Flat paint on the court-facing wall, not a sphere poking out.
				var tag := _box(world, Vector3(1.0 + float(k) * 2.2, 0.48, z - side * 0.083), Vector3(0.42, 0.24, 0.004), tag_color.darkened(0.15 * night))
				tag.name = "StreetFlatTag"
			for i in 7:
				var x: float = -width * 0.5 - 0.8 + i * (width + 1.6) / 6.0
				_box(world, Vector3(x, 1.1, z), Vector3(0.09, 2.2, 0.09), fence)
			_box(world, Vector3(0, 2.1, z), Vector3(width + 1.7, 0.07, 0.07), fence)
			_box(world, Vector3(0, 0.12, z), Vector3(width + 1.7, 0.05, 0.05), fence)
			_fence_mesh(world, width + 1.6, z)
			# Benches and floodlights sit behind the fence, not on the court.
			for bx in [-5.4, 5.4]:
				var bz: float = z + side * 1.35
				_box(world, Vector3(bx, 0.50, bz), Vector3(2.0, 0.12, 0.48), Color(0.37, 0.28, 0.20))
				_box(world, Vector3(bx, 0.95, bz + side * 0.19), Vector3(2.0, 0.55, 0.10), Color(0.35, 0.26, 0.18))
				for dx in [-0.75, 0.75]:
					_box(world, Vector3(bx + dx, 0.23, bz), Vector3(0.08, 0.46, 0.08), fence)

			for i in 5:
				var x: float = -12.0 + float(i) * 6.0
				var tree_z: float = z + side * (3.5 + float(i % 2))
				_box(world, Vector3(x, 1.9, tree_z), Vector3(0.35, 3.8, 0.35), Color(0.34, 0.24, 0.17))
				var foliage: float = WeatherArt.foliage()
				if foliage > 0.05:
					var leaf: Color = WeatherArt.leaf_color().lerp(Color(0.04, 0.08, 0.07), night)
					var canopy := _faceted_tree_crown(world, 1.55, leaf)
					canopy.position = Vector3(x, 4.5, tree_z)
					canopy.scale = Vector3(1.15, 0.80, 0.90) * lerpf(0.35, 1.0, foliage)
					var upper := _faceted_tree_crown(world, 1.2, leaf.lightened(0.08))
					upper.position = Vector3(x - 0.55, 5.4, tree_z + 0.2 * side)
					upper.scale = Vector3.ONE * lerpf(0.35, 1.0, foliage)
				else:
					for branch in [-1.0, 1.0]:
						var limb := _box(world, Vector3(x + branch * 0.35, 4.0, tree_z), Vector3(0.11, 1.15, 0.11), Color(0.32, 0.23, 0.15))
						limb.rotation_degrees.z = branch * 35.0
	else:
		_make_indoor_arena(world, width, length)

# The same houses and trees seen in the 2D backdrop, behind the side fence.
func _make_street_neighbourhood(world: Node3D, width: float, length: float) -> void:
	var night: float = CourtStage.night_amount()
	var facade_x: float = -width * 0.5 - 11.0
	var palette := [Color(0.51, 0.34, 0.30), Color(0.46, 0.47, 0.48), Color(0.59, 0.51, 0.43)]
	for i in 7:
		var z: float = -length * 0.5 - 3.0 + float(i) * (length + 6.0) / 6.0
		var h: float = 5.3 + float((i * 7) % 4) * 1.2
		var col: Color = palette[i % palette.size()].lerp(Color(0.11, 0.12, 0.17), night * 0.75)
		var home := _box(world, Vector3(facade_x, h * 0.5, z), Vector3(3.4, h, 4.4), col)
		home.name = "StreetNeighbourhoodBuilding"
		# Recessed-looking windows, store fronts, roof cornices and floor bands
		# mirror the 2D neighbourhood rather than bare blocks.
		_box(world, Vector3(facade_x, h + 0.09, z), Vector3(3.65, 0.18, 4.55), col.darkened(0.25))
		_box(world, Vector3(facade_x + 1.72, 0.73, z - 0.65), Vector3(0.08, 1.25, 2.45), col.darkened(0.35))
		_box(world, Vector3(facade_x + 1.78, 0.68, z + 1.35), Vector3(0.05, 1.22, 0.58), Color(0.17, 0.18, 0.19))
		for row in int((h - 2.0) / 1.4):
			var y: float = 2.1 + row * 1.4
			_box(world, Vector3(facade_x + 1.74, y - 0.53, z), Vector3(0.08, 0.07, 4.3), col.lightened(0.17))
			for column in 3:
				var wz: float = z - 1.30 + column * 1.30
				_add_street_window(Vector3(facade_x + 1.76, y, wz), Vector3(0.035, 0.85, 0.70), i * 31 + row * 7 + column)
				_box(world, Vector3(facade_x + 1.79, y, wz), Vector3(0.04, 0.85, 0.035), col.lightened(0.24))
	for i in 6:
		var z: float = -length * 0.5 + float(i) * length / 5.0
		var x: float = -width * 0.5 - 2.5
		_add_street_tree(world, Vector3(x, 0, z), 1.0, night)

# Place the park on the opposite (near) sideline, corresponding to the two
# benches and bins drawn in SoloCourt._draw_park in 2D.
func _make_street_park(world: Node3D, width: float, length: float) -> void:
	var edge: float = width * 0.5
	# The park is part of the continuous ground; no raised slab or floating edge.
	var lawn := Node3D.new()
	lawn.name = "StreetParkLawn"
	world.add_child(lawn)
	_box(world, Vector3(edge + 2.4, -0.02, 0), Vector3(1.8, 0.025, length + 7.0), Color(0.48, 0.46, 0.39))
	for z in [-5.28, 5.28]:
		var x: float = edge + 3.9
		var bench := _box(world, Vector3(x, 0.48, z), Vector3(0.46, 0.10, 2.1), Color(0.58, 0.42, 0.26))
		bench.name = "StreetParkBenchRight" if z > 0.0 else "StreetParkBenchLeft"
		for y in [0.75, 0.94]:
			_box(world, Vector3(x + 0.20, y, z), Vector3(0.09, 0.12, 2.1), Color(0.52, 0.37, 0.22))
		for dz in [-0.75, 0.75]:
			_box(world, Vector3(x, 0.24, z + dz), Vector3(0.08, 0.48, 0.08), Color(0.24, 0.25, 0.25))
	for z in [-11.5, 11.5]:
		var bin := _box(world, Vector3(edge + 4.5, 0.4, z), Vector3(0.5, 0.8, 0.5), Color(0.16, 0.30, 0.22))
		bin.name = "StreetParkBin"
		_box(world, Vector3(edge + 4.5, 0.83, z), Vector3(0.57, 0.07, 0.57), Color(0.13, 0.26, 0.19))
	for i in 11:
		var x: float = edge + 8.0 + float(i % 3) * 3.7
		var z: float = -length * 0.7 + float(i) * length * 1.4 / 10.0
		_add_street_tree(world, Vector3(x, 0, z), 0.9 + float(i % 3) * 0.12, CourtStage.night_amount())

# The far edge is a real park boundary rather than grass disappearing to an
# empty horizon: a low fence/hedge, trees and a street with varied buildings.
# These are scenery outside the playable court, so gameplay bounds stay intact.
func _make_street_park_boundary(world: Node3D, width: float, length: float) -> void:
	var edge: float = width * 0.5
	var far_x: float = edge + 26.0
	var half_z: float = length * 0.5 + 13.0
	var night: float = CourtStage.night_amount()
	var boundary := _box(world, Vector3(far_x, 0.43, 0), Vector3(0.24, 0.86, half_z * 2.0), Color(0.24, 0.28, 0.22))
	boundary.name = "StreetParkFarBoundary"
	_box(world, Vector3(far_x, 1.20, 0), Vector3(0.10, 0.10, half_z * 2.0), Color(0.20, 0.23, 0.21))
	for i in 15:
		var z: float = lerpf(-half_z, half_z, float(i) / 14.0)
		_box(world, Vector3(far_x, 0.94, z), Vector3(0.10, 1.15, 0.10), Color(0.20, 0.23, 0.21))
	for side in [-1.0, 1.0]:
		var end_z: float = side * half_z
		var rail := _box(world, Vector3(edge + 16.0, 0.40, end_z), Vector3(20.0, 0.80, 0.20), Color(0.24, 0.28, 0.22))
		rail.name = "StreetParkSideBoundary"
	# Path and road behind the park put the buildings on a street, not grass.
	var road := _box(world, Vector3(far_x + 3.0, -0.003, 0), Vector3(4.5, 0.025, half_z * 2.0 + 6.0), Color(0.25, 0.25, 0.24))
	road.name = "StreetParkFarRoad"
	_box(world, Vector3(far_x + 5.6, 0.01, 0), Vector3(0.8, 0.05, half_z * 2.0 + 6.0), Color(0.49, 0.47, 0.42))
	for i in 11:
		var z: float = lerpf(-half_z - 2.0, half_z + 2.0, float(i) / 10.0)
		_box(world, Vector3(far_x + 3.0, 0.014, z), Vector3(0.10, 0.008, 1.0), Color(0.82, 0.77, 0.64))
	# Staggered park trees add a near/middle/far rhythm before the skyline.
	for i in 11:
		var z: float = lerpf(-half_z + 0.7, half_z - 0.7, float(i) / 10.0)
		_add_street_tree(world, Vector3(far_x - 2.0 - float(i % 2), 0, z), 0.95 + 0.10 * float(i % 3), night)
	var facade_x: float = far_x + 8.1
	for i in 11:
		var z: float = lerpf(-half_z, half_z, float(i) / 10.0)
		var h: float = 6.4 + float((i * 7) % 5) * 1.10
		var block: Color = _street_building_colour(i + 2, night)
		var building := _box(world, Vector3(facade_x, h * 0.5, z), Vector3(3.4, h, 5.5), block)
		building.name = "StreetParkEdgeBuilding"
		_box(world, Vector3(facade_x, h + 0.08, z), Vector3(3.6, 0.16, 5.65), block.darkened(0.18))
		_box(world, Vector3(facade_x - 1.72, 0.70, z), Vector3(0.06, 1.10, 5.0), block.darkened(0.26))
		for row in int((h - 1.4) / 1.4):
			var y: float = 1.45 + row * 1.4
			_box(world, Vector3(facade_x - 1.73, y - 0.45, z), Vector3(0.05, 0.06, 5.3), block.lightened(0.12))
			for col in 3:
				_add_street_window(Vector3(facade_x - 1.75, y, z - 1.65 + col * 1.65), Vector3(0.035, 0.72, 0.65), 123 + i * 31 + row * 7 + col)

# Keep distinct brick, plaster and stone colours even after night tinting.
func _street_building_colour(index: int, night: float) -> Color:
	var palette := [Color(0.53, 0.35, 0.31), Color(0.46, 0.47, 0.48),
		Color(0.62, 0.52, 0.42), Color(0.43, 0.40, 0.48), Color(0.53, 0.47, 0.38)]
	var base: Color = palette[posmod(index, palette.size())]
	return base.lerp(Color(0.12, 0.13, 0.19), clampf(night, 0.0, 1.0) * 0.42)

# Clustered angular canopies and angled branches retain the low-poly style,
# but no longer read as one small polygon on a stick.
func _add_street_tree(parent: Node3D, at: Vector3, scale_factor: float, night: float) -> void:
	var trunk_color := Color(0.32, 0.23, 0.15)
	var trunk := _box(parent, at + Vector3(0, 1.7 * scale_factor, 0), Vector3(0.40, 3.4, 0.40) * scale_factor, trunk_color)
	trunk.name = "StreetTreeTrunk"
	for side in [-1.0, 1.0]:
		var branch := _box(parent, at + Vector3(side * 0.40, 3.0, 0) * scale_factor, Vector3(0.18, 1.65, 0.18) * scale_factor, trunk_color.lightened(0.08))
		branch.rotation_degrees.z = side * -35.0
	var foliage: float = WeatherArt.foliage()
	if foliage <= 0.05:
		return
	var leaf: Color = WeatherArt.leaf_color().lerp(Color(0.04, 0.08, 0.07), night * 0.65)
	# Stable per-tree variation: no random changes between frames or runs.
	var seed_value: float = absf(sin(at.x * 1.37 + at.z * 2.11))
	var spread: float = lerpf(0.82, 1.24, seed_value)
	var offsets := [Vector3(0, 4.0, 0), Vector3(-0.95 * spread, 3.7, 0.10), Vector3(0.90 * spread, 3.75, -0.15), Vector3(0.20 * (seed_value - 0.5), 4.55 + seed_value * 0.4, 0.15)]
	for i in offsets.size():
		var crown := _faceted_tree_crown(parent, (1.4 if i == 0 else 1.05) * scale_factor, leaf.lightened(float(i % 3) * 0.045))
		crown.position = at + offsets[i] * scale_factor
		crown.rotation.y = seed_value * TAU + float(i) * 0.7
		crown.scale = Vector3(lerpf(0.88, 1.14, seed_value), 0.84 + seed_value * 0.16, 1.0) * lerpf(0.35, 1.0, foliage)

func _street_grass_material() -> StandardMaterial3D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var noise: float = float((x * 53 + y * 107 + x * y * 11) % 43) / 42.0
			var patch: float = float(((x / 16) * 13 + (y / 16) * 7) % 9) / 8.0
			image.set_pixel(x, y, Color(0.21, 0.34, 0.17).lerp(Color(0.29, 0.43, 0.22), patch * 0.45 + noise * 0.30))
	image.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.uv1_scale = Vector3(25, 25, 1)
	mat.roughness = 1.0
	return mat

func _make_street_roads(parent: Node3D, width: float, length: float) -> void:
	var edge: float = width * 0.5
	# Between the court fence and the houses, with sidewalks on both sides.
	var road := _box(parent, Vector3(-edge - 5.7, -0.005, 0), Vector3(4.0, 0.022, length + 22.0), Color(0.25, 0.25, 0.24))
	road.name = "StreetNeighbourhoodRoad"
	for x in [-edge - 3.3, -edge - 8.2]:
		_box(parent, Vector3(x, 0.015, 0), Vector3(0.80, 0.05, length + 22.0), Color(0.49, 0.47, 0.42))
	for i in 12:
		_box(parent, Vector3(-edge - 5.7, 0.010, -length * 0.5 - 9.0 + i * (length + 18.0) / 11.0), Vector3(0.10, 0.008, 1.0), Color(0.82, 0.77, 0.64))

func _make_street_grass(parent: Node3D, width: float, length: float) -> void:
	# One MultiMesh for hundreds of low-cost little blades. Avoid the court,
	# road, path and building footprint instead of drawing tufts through them.
	var blade := QuadMesh.new()
	blade.size = Vector2(0.12, 0.22)
	var mat := _material(Color(0.31, 0.46, 0.23))
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade.material = mat
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = blade
	var transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 423819
	for i in 900:
		var x: float = rng.randf_range(-27, 30)
		var z: float = rng.randf_range(-32, 32)
		if absf(x) < width * 0.5 + 0.7 and absf(z) < length * 0.5 + 1.0:
			continue
		if x < -width * 0.5 - 2.9 and x > -width * 0.5 - 13.5:
			continue
		if x > width * 0.5 + 1.2 and x < width * 0.5 + 4.9 and absf(z) < length * 0.5 + 4.0:
			continue
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.65, 1.2))
		transforms.append(Transform3D(basis, Vector3(x, 0.095, z)))
	instances.instance_count = transforms.size()
	for i in transforms.size():
		instances.set_instance_transform(i, transforms[i])
	var grass := MultiMeshInstance3D.new()
	grass.name = "StreetGrassTufts"
	grass.multimesh = instances
	parent.add_child(grass)

func _make_street_lamps(parent: Node3D) -> void:
	# Convert the same four 2D court-space lamp positions to world 3D.
	var poles := [Vector2(-Court.COURT_W * 0.42, -Court.COURT_H * 0.48), Vector2(Court.COURT_W * 0.42, -Court.COURT_H * 0.48), Vector2(-Court.COURT_W * 0.18, Court.COURT_H * 0.48), Vector2(Court.COURT_W * 0.18, Court.COURT_H * 0.48)]
	street_lamp_material = _material(Color(0.73, 0.74, 0.68))
	street_lamp_material.emission_enabled = true
	street_lamp_material.emission = Color(1.0, 0.91, 0.66)
	for i in poles.size():
		var p: Vector2 = poles[i]
		var x: float = p.y * SCALE + signf(p.y) * 0.42
		var z: float = -p.x * SCALE
		var pole := _box(parent, Vector3(x, 2.5, z), Vector3(0.11, 5.0, 0.11), Color(0.28, 0.28, 0.30))
		pole.name = "StreetCourtLamp%d" % i
		var head := _box(parent, Vector3(x - signf(x) * 0.30, 4.96, z), Vector3(0.70, 0.14, 0.38), Color.WHITE)
		head.material_override = street_lamp_material
		var light := OmniLight3D.new()
		light.name = "StreetCourtLight%d" % i
		light.position = Vector3(x - signf(x) * 0.30, 4.7, z)
		light.light_color = Color(1.0, 0.91, 0.72)
		light.omni_range = 12.0
		light.shadow_enabled = false
		parent.add_child(light)
		street_lamps.append(light)

func _make_street_moon(parent: Node3D) -> void:
	street_moon = _sphere(parent, 1.55, Color(1.0, 0.84, 0.48))
	street_moon.name = "StreetNightMoon"
	var mat := _material(Color(1.0, 0.84, 0.48))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	street_moon.material_override = mat
	street_moon.visible = false

func _make_street_stars(parent: Node3D) -> void:
	var star_mesh := QuadMesh.new()
	star_mesh.size = Vector2(0.16, 0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.90, 0.93, 1.0, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	star_mesh.material = mat
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = star_mesh
	multi.instance_count = 100
	var rng := RandomNumberGenerator.new()
	rng.seed = 71503
	for i in multi.instance_count:
		var angle: float = rng.randf_range(0.0, TAU)
		var elevation: float = rng.randf_range(0.18, 1.28)
		var pos := Vector3(cos(angle) * cos(elevation), sin(elevation), sin(angle) * cos(elevation)) * 95.0
		var size: float = rng.randf_range(0.65, 1.6)
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), pos))
	street_stars = MultiMeshInstance3D.new()
	street_stars.name = "StreetNightStars"
	street_stars.multimesh = multi
	street_stars.visible = false
	parent.add_child(street_stars)

func _set_street_night_lighting(night: float) -> void:
	var amount: float = clampf(night, 0.0, 1.0)
	if street_moon != null:
		street_moon.visible = amount > 0.25
	if street_stars != null:
		street_stars.visible = amount > 0.35
	if street_lamp_material != null:
		street_lamp_material.emission_energy_multiplier = amount * 1.2
	for light in street_lamps:
		light.light_energy = amount * 0.85
		light.visible = amount > 0.04

func _add_street_window(pos: Vector3, size: Vector3, seed: int) -> void:
	var transform := Transform3D(Basis.IDENTITY.scaled(size), pos)
	if seed % 4 == 0 or seed % 7 == 0:
		street_lit_windows.append(transform)
	else:
		street_dark_windows.append(transform)

func _finish_street_windows(world: Node3D) -> void:
	street_window_dark_mat = _material(Color(0.12, 0.15, 0.19))
	street_window_lit_mat = _material(Color(0.12, 0.15, 0.19))
	street_window_lit_mat.emission_enabled = true
	street_window_lit_mat.emission = Color(1.0, 0.72, 0.35)
	for group in [0, 1]:
		var transforms: Array[Transform3D] = street_dark_windows if group == 0 else street_lit_windows
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = street_window_dark_mat if group == 0 else street_window_lit_mat
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = mesh
		instances.instance_count = transforms.size()
		for i in transforms.size():
			instances.set_instance_transform(i, transforms[i])
		var windows := MultiMeshInstance3D.new()
		windows.name = "StreetWindowsLit" if group == 1 else "StreetWindowsDark"
		windows.multimesh = instances
		world.add_child(windows)

func _set_street_window_night(night: float) -> void:
	if street_window_lit_mat == null or street_window_dark_mat == null:
		return
	var amount: float = clampf(night, 0.0, 1.0)
	street_window_dark_mat.albedo_color = Color(0.12, 0.15, 0.19).lerp(Color(0.035, 0.045, 0.065), amount)
	street_window_lit_mat.albedo_color = Color(0.12, 0.15, 0.19).lerp(Color(1.0, 0.72, 0.38), amount)
	street_window_lit_mat.emission_energy_multiplier = amount * 1.5

func _street_free_throw_lines(parent: Node3D, free_z: float, side: float, color: Color) -> void:
	for i in 32:
		if i >= 16 and i % 2 == 0:
			continue
		var a: float = TAU * float(i) / 32.0
		var b: float = TAU * float(i + 1) / 32.0
		_line(parent, Vector3(cos(a) * 1.8, 0.058, free_z + side * sin(a) * 1.8),
			Vector3(cos(b) * 1.8, 0.058, free_z + side * sin(b) * 1.8), 0.035, color)

func _street_lane_details(parent: Node3D, end_z: float, rim_z: float, side: float, color: Color) -> void:
	for i in 4:
		var z: float = end_z + side * (80.0 + i * 62.0) * SCALE
		for xside in [-1.0, 1.0]:
			_line(parent, Vector3(xside * 2.45, 0.058, z), Vector3(xside * (2.45 + 12.0 * SCALE), 0.058, z), 0.035, color)
	var r: float = Court.FIBA_RESTRICTED * SCALE
	for i in 24:
		var a: float = PI * float(i) / 24.0
		var b: float = PI * float(i + 1) / 24.0
		_line(parent, Vector3(cos(a) * r, 0.058, rim_z + side * sin(a) * r),
			Vector3(cos(b) * r, 0.058, rim_z + side * sin(b) * r), 0.035, color)

# Faceted icosahedron: flat normals keep the trees visibly low-poly.
# Used only by the outdoor 3D view, never by the ball or indoor court.
func _faceted_tree_crown(parent: Node3D, radius: float, color: Color) -> MeshInstance3D:
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var v := [Vector3(-1, phi, 0), Vector3(1, phi, 0), Vector3(-1, -phi, 0), Vector3(1, -phi, 0),
		Vector3(0, -1, phi), Vector3(0, 1, phi), Vector3(0, -1, -phi), Vector3(0, 1, -phi),
		Vector3(phi, 0, -1), Vector3(phi, 0, 1), Vector3(-phi, 0, -1), Vector3(-phi, 0, 1)]
	var faces := [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11], [1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8], [3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9], [4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for face in faces:
		var a: Vector3 = v[face[0]].normalized() * radius
		var b: Vector3 = v[face[1]].normalized() * radius
		var c: Vector3 = v[face[2]].normalized() * radius
		var normal: Vector3 = (b - a).cross(c - a).normalized()
		vertices.append_array(PackedVector3Array([a, b, c]))
		normals.append_array(PackedVector3Array([normal, normal, normal]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := _material(color)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var instance := MeshInstance3D.new()
	instance.name = "StreetLowPolyTree"
	instance.mesh = mesh
	parent.add_child(instance)
	return instance

func _street_semicircle(parent: Node3D, free_z: float, side: float) -> void:
	var verts := PackedVector3Array()
	for i in 24:
		var a: float = PI * float(i) / 24.0
		var b: float = PI * float(i + 1) / 24.0
		verts.append_array(PackedVector3Array([Vector3(0, 0.050, free_z),
			Vector3(cos(a) * 1.8, 0.050, free_z + side * sin(a) * 1.8),
			Vector3(cos(b) * 1.8, 0.050, free_z + side * sin(b) * 1.8)]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := _material(CourtStage.street_colours()["semicircle"])
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(0, mat)
	var instance := MeshInstance3D.new()
	instance.name = "StreetPaintSemicircle"
	instance.mesh = mesh
	parent.add_child(instance)

func _make_indoor_arena(world: Node3D, width: float, length: float) -> void:
	# CourtVisual's arena has an empty eight-row FAR stand (negative 2D y),
	# benches and scorer's table in front, and a low ad wall on the near side.
	# Build those same landmarks as fixed 3D geometry, not a crowd or backdrop.
	var arena := Node3D.new()
	arena.name = "HCLIndoorArena"
	world.add_child(arena)
	var dark := Color(0.09, 0.10, 0.15)
	var wall := Color(0.12, 0.13, 0.17)
	var far_x: float = -width * 0.5 - 7.25
	var near_x: float = width * 0.5 + 2.0
	var room_width: float = near_x - far_x
	var room_center: float = (near_x + far_x) * 0.5
	_box(arena, Vector3(room_center, -0.10, 0), Vector3(room_width, 0.12, length + 5.0), dark)
	_box(arena, Vector3(far_x, 4.2, 0), Vector3(0.18, 8.4, length + 5.0), wall)
	_box(arena, Vector3(near_x, 4.2, 0), Vector3(0.18, 8.4, length + 5.0), wall)
	for side in [-1.0, 1.0]:
		_box(arena, Vector3(room_center, 4.2, side * (length * 0.5 + 2.4)), Vector3(room_width, 8.4, 0.18), wall)
	# Ceiling is enclosed and uses a small number of static girders/lights.
	_box(arena, Vector3(room_center, 8.35, 0), Vector3(room_width, 0.14, length + 5.0), Color(0.08, 0.09, 0.12))
	for z in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		_box(arena, Vector3(room_center, 8.15, z), Vector3(room_width, 0.14, 0.18), Color(0.19, 0.20, 0.24))
		for x in [-3.0, 3.0]:
			_box(arena, Vector3(x, 8.02, z), Vector3(1.7, 0.06, 0.23), Color(0.88, 0.87, 0.78))
	# Two broad, shadowless warm fixtures add soft highlights without costly
	# real-time shadows or screen-space reflections on mobile devices.
	for z in [-6.0, 6.0]:
		var fill := OmniLight3D.new()
		fill.name = "GymSoftFill"
		fill.position = Vector3(0.0, 6.8, z)
		fill.light_color = Color(1.0, 0.91, 0.78)
		fill.light_energy = 0.55
		fill.omni_range = 13.0
		fill.shadow_enabled = false
		arena.add_child(fill)
	# Each tier is a solid step, with empty blue-grey seats instanced in one
	# draw call. No invented spectators in the user's solo gym.
	var seats := MultiMesh.new()
	seats.transform_format = MultiMesh.TRANSFORM_3D
	var seat_mesh := BoxMesh.new()
	seat_mesh.size = Vector3(0.38, 0.35, 0.40)
	seat_mesh.material = _material(Color(0.19, 0.21, 0.28))
	seats.mesh = seat_mesh
	var seats_per_row := 38
	seats.instance_count = 8 * seats_per_row
	for row in 8:
		var x: float = -width * 0.5 - 2.55 - float(row) * 0.52
		var tier_height: float = 0.25 + float(row) * 0.33
		var tier := _box(arena, Vector3(x, tier_height * 0.5, 0), Vector3(0.52, tier_height, length + 1.2), Color(0.10, 0.11, 0.16).lerp(Color(0.055, 0.06, 0.09), float(row) / 8.0))
		tier.name = "BleacherTier%d" % row
		for col in seats_per_row:
			var z: float = lerpf(-length * 0.5 + 0.2, length * 0.5 - 0.2, float(col) / float(seats_per_row - 1))
			seats.set_instance_transform(row * seats_per_row + col, Transform3D(Basis.IDENTITY, Vector3(x, tier_height + 0.18, z)))
	var seats_instance := MultiMeshInstance3D.new()
	seats_instance.name = "EmptyBleacherSeats"
	seats_instance.multimesh = seats
	arena.add_child(seats_instance)
	# Walkway and rail between seating and team benches.
	var rail_x: float = -width * 0.5 - 1.48
	_box(arena, Vector3(rail_x, 0.40, 0), Vector3(0.12, 0.80, length + 0.8), Color(0.13, 0.14, 0.19))
	_box(arena, Vector3(rail_x + 0.08, 0.82, 0), Vector3(0.07, 0.05, length + 0.8), Color(0.72, 0.49, 0.23))
	var bench_x: float = -width * 0.5 - 0.70
	for z in [-6.4, 6.4]:
		var bench := _box(arena, Vector3(bench_x, 0.32, z), Vector3(0.45, 0.30, 5.8), Color(0.19, 0.21, 0.28))
		bench.name = "TeamBench"
		_box(arena, Vector3(bench_x, 0.51, z), Vector3(0.48, 0.09, 5.8), Color(0.32, 0.34, 0.42))
	var table := _box(arena, Vector3(bench_x, 0.50, 0), Vector3(0.58, 0.90, 3.8), Color(0.42, 0.12, 0.16))
	table.name = "ScorersTable"
	_box(arena, Vector3(bench_x, 0.98, 0), Vector3(0.64, 0.08, 3.9), Color(0.82, 0.84, 0.87))
	# The opposite sideline has the 2D broadcast wall, not another crowd.
	var ad_x: float = width * 0.5 + 0.72
	# Leave an actual opening in the ad rail for the equipment locker.
	var gap_center: float = length * 0.22
	var gap_half := 0.63
	var left_len: float = gap_center - gap_half + length * 0.5
	var right_len: float = length * 0.5 - gap_center - gap_half
	_box(arena, Vector3(ad_x, 0.40, -length * 0.5 + left_len * 0.5), Vector3(0.16, 0.8, left_len), Color(0.10, 0.11, 0.15))
	_box(arena, Vector3(ad_x, 0.40, gap_center + gap_half + right_len * 0.5), Vector3(0.16, 0.8, right_len), Color(0.10, 0.11, 0.15))
	for i in 12:
		var z: float = -length * 0.5 + (float(i) + 0.5) * length / 12.0
		if absf(z - gap_center) < gap_half + length / 24.0:
			continue
		_box(arena, Vector3(ad_x - 0.09, 0.45, z), Vector3(0.025, 0.40, length / 12.0 - 0.12), Color(0.38, 0.22, 0.15) if i % 2 == 0 else Color(0.31, 0.32, 0.36))
	# The speaker blocks are the same minimal dark hanging decor as the 2D.
	for z in [-length * 0.36, length * 0.36]:
		_box(arena, Vector3(far_x + 0.4, 6.5, z), Vector3(0.55, 0.85, 0.70), Color(0.12, 0.13, 0.16))

func _make_lateral_wall(world: Node3D, width: float, length: float, fence: Color) -> void:
	# SoloCourt's graffiti is on negative court-Y: the LEFT of the player
	# when looking towards the right hoop. It remains fixed in world space.
	var wall_root := Node3D.new()
	wall_root.name = "HCLSideWall"
	wall_root.position = Vector3(-width * 0.5 - 1.3, 0, 0)
	wall_root.rotation.y = PI * 0.5
	world.add_child(wall_root)
	var night: float = CourtStage.night_amount()
	var wall_col := Color(0.60, 0.58, 0.55).lerp(Color(0.17, 0.18, 0.22), night)
	_box(wall_root, Vector3(0, 0.48, 0), Vector3(length + 2.6, 0.96, 0.16), wall_col)
	_fence_mesh(wall_root, length + 2.6, 0)
	_box(wall_root, Vector3(0, 2.1, 0), Vector3(length + 2.6, 0.07, 0.07), fence)
	for k in 10:
		var x: float = -(length + 2.6) * 0.5 + float(k) * (length + 2.6) / 9.0
		_box(wall_root, Vector3(x, 1.1, 0), Vector3(0.09, 2.2, 0.09), fence)
	var career_name: String = String(Game.profile.get("name", "")).to_upper().strip_edges()
	if not career_name.is_empty():
		var graffiti := Label3D.new()
		graffiti.name = "CareerGraffiti"
		graffiti.text = career_name.left(18)
		graffiti.font_size = 64
		graffiti.pixel_size = clampf(0.020 - career_name.length() * 0.00055, 0.010, 0.016)
		graffiti.modulate = Color(0.92, 0.92, 0.90)
		graffiti.outline_modulate = Color(0.06, 0.06, 0.07)
		graffiti.outline_size = 9
		graffiti.position = Vector3(0, 0.55, 0.10)
		wall_root.add_child(graffiti)
		side_graffiti = graffiti
	for k in 6:
		var tag_color: Color = [Color(0.86, 0.25, 0.30), Color(0.25, 0.55, 0.82), Color(0.95, 0.72, 0.20)][k % 3]
		var tag_x: float = (-10.0 + float(k) * 4.0) if k < 3 else (-2.0 + float(k) * 4.0)
		var tag := _box(wall_root, Vector3(tag_x, 0.48, 0.083), Vector3(0.42, 0.24, 0.004), tag_color.darkened(0.15 * night))
		tag.name = "StreetFlatTag"

func _fence_mesh(world: Node3D, width: float, z: float) -> void:
	# A single lightweight wire grid mesh, rather than hundreds of draw calls.
	var wires := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.31, 0.34, 0.32, 0.48)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wires.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in 57:
		var x: float = -width * 0.5 + width * float(i) / 56.0
		wires.surface_add_vertex(Vector3(x, 0.15, z))
		wires.surface_add_vertex(Vector3(x, 2.1, z))
	for i in 9:
		var y: float = 0.15 + float(i) * 0.24
		wires.surface_add_vertex(Vector3(-width * 0.5, y, z))
		wires.surface_add_vertex(Vector3(width * 0.5, y, z))
	wires.surface_end()
	var instance := MeshInstance3D.new()
	instance.mesh = wires
	world.add_child(instance)

func _ball_material() -> StandardMaterial3D:
	# Fine leather-like stipple; the seam geometry remains a separate mesh.
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var n: float = float((x * 83 + y * 71 + x * y * 19) % 37) / 36.0
			var d: float = 0.84 + n * 0.16
			image.set_pixel(x, y, Color(0.77 * d, 0.30 * d, 0.075 * d))
	image.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.roughness = 0.82
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat

## A single lightweight mesh, drawn above asphalt and paint but below the
## white court markings. Coordinates are shared with the 2D outdoor court.
func _add_asphalt_cracks(parent: Node3D) -> void:
	var vertices := PackedVector3Array()
	for line in CourtStage.asphalt_cracks(Court.COURT_W, Court.COURT_H):
		for i in range(1, line.size()):
			var a: Vector2 = line[i - 1]
			var b: Vector2 = line[i]
			var start := Vector3(a.y * SCALE, 0.050, -a.x * SCALE)
			var end := Vector3(b.y * SCALE, 0.050, -b.x * SCALE)
			var perpendicular := Vector3(-(end.z - start.z), 0, end.x - start.x).normalized() * 0.009
			vertices.append_array(PackedVector3Array([start - perpendicular, end - perpendicular, end + perpendicular, start - perpendicular, end + perpendicular, start + perpendicular]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 0.15, 0.16, 0.54)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = "OutdoorAsphaltCracks"
	instance.mesh = mesh
	parent.add_child(instance)

func _floor_material(outdoor: bool) -> StandardMaterial3D:
	# Small deterministic repeating texture, generated once; no large image assets.
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var colours: Dictionary = CourtStage.floor_colours()
	var base: Color = CourtStage.street_colours()["asphalt"] if outdoor else colours["base"]
	var alternate: Color = base.lightened(0.035) if outdoor else colours["plank"]
	for y in 256:
		for x in 256:
			var noise: float = float((x * 73 + y * 151 + x * y * 17) % 29) / 28.0
			var c: Color
			if outdoor:
				c = base.lerp(alternate, noise)
				c = c * (0.94 + noise * 0.12)
			else:
				# Narrow maple strips with staggered end joints, rather than large tiles.
				# The pattern repeats seamlessly; variation stays subtle like HCL's floor.
				var board: int = x / 8
				var offset: int = (board * 37 % 4) * 16
				var piece: int = (y + offset) / 64
				var tone: float = float((board * 17 + piece * 11) % 9) / 8.0
				c = base.lerp(alternate, 0.20 + tone * 0.55)
				c = c * (0.97 + noise * 0.06)
				if x % 8 == 0 or (y + offset) % 64 == 0:
					c = c.darkened(0.12)
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(img)
	material.uv1_scale = Vector3(5.0, 8.0, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.roughness = 0.92 if outdoor else 0.42
	if not outdoor:
		material.metallic_specular = 0.5
	return material

func _three_point_line(world: Node3D, rim_z: float, end_z: float, side: float, color: Color) -> void:
	# Same FIBA arc/corner intersection as CourtVisual._draw_lines, mapped
	# from court X/Y to 3D -Z/X. The straight pieces start at the baseline.
	var radius: float = Court.FIBA_ARC_R * SCALE
	var corner_x: float = (Court.COURT_H * 0.5 - Court.FIBA_CORNER_INSET) * SCALE
	var dz: float = sqrt(maxf(radius * radius - corner_x * corner_x, 0.0))
	var start_angle: float = acos(clampf(corner_x / radius, -1.0, 1.0))
	var end_angle: float = PI - start_angle
	for i in 28:
		var a: float = lerpf(start_angle, end_angle, float(i) / 28.0)
		var b: float = lerpf(start_angle, end_angle, float(i + 1) / 28.0)
		var p := Vector3(cos(a) * radius, 0.058, rim_z + side * sin(a) * radius)
		var q := Vector3(cos(b) * radius, 0.058, rim_z + side * sin(b) * radius)
		_line(world, p, q, 0.035, color)
	var join_z: float = rim_z + side * dz
	for x_side in [-1.0, 1.0]:
		var segment := _box(world, Vector3(x_side * corner_x, 0.058, (join_z + end_z) * 0.5), Vector3(0.035, 0.01, absf(join_z - end_z) + 0.02), color)
		segment.name = "ThreeCorner_%s_%s" % ["R" if side > 0 else "L", "P" if x_side > 0 else "N"]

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
		var a: float = TAU * float(i) / 36.0
		var b := TAU * float(i + 1) / 36.0
		_line(parent, center + Vector3(cos(a) * radius, 0, sin(a) * radius), center + Vector3(cos(b) * radius, 0, sin(b) * radius), 0.04, color)

func _ball_seams(parent: Node3D) -> void:
	for i in 3:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.124
		mesh.outer_radius = 0.127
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
	# Front face touches the rear of the orange ring (and the matching
	# 3D collision plane accounts for the ball radius).
	var board_z: float = rim_z - side * 0.28
	# Upright sits behind the backboard, with an angled steel gooseneck and
	# a subtle padded base, like the street hoop in the reference photo.
	var pole_z: float = board_z - side * 1.20
	var steel := Color(0.14, 0.16, 0.18)
	var pad := Color(0.12, 0.14, 0.17)
	_box(world, Vector3(0, 1.15, pole_z), Vector3(0.15, 2.30, 0.15), steel)
	_box(world, Vector3(0, 0.56, pole_z), Vector3(0.29, 1.12, 0.29), pad)
	_box(world, Vector3(0, 0.04, pole_z), Vector3(0.42, 0.08, 0.42), steel)
	# Angled boom and the short horizontal arm stay entirely behind glass.
	var bend_z: float = board_z - side * 0.55
	_line(world, Vector3(0, 2.05, pole_z), Vector3(0, height + 0.06, bend_z), 0.13, steel)
	_line(world, Vector3(0, height + 0.06, bend_z), Vector3(0, height + 0.06, board_z - side * 0.035), 0.13, steel)
	# Slender brace follows the back of the glass without crossing its face.
	_line(world, Vector3(0, height + 0.06, bend_z), Vector3(0, height + 0.88, board_z - side * 0.035), 0.025, Color(0.35, 0.38, 0.38))
	# A lightly tinted translucent panel keeps the surroundings visible,
	# with bright court markings and a darker protective bottom edge.
	var board := _box(world, Vector3(0, height + 0.45, board_z), Vector3(1.8, 1.05, 0.025), Color.WHITE)
	board.name = "GlassBackboardRight" if side > 0.0 else "GlassBackboardLeft"
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.76, 0.86, 0.89, 0.30)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.28
	glass.metallic = 0.04
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	board.material_override = glass
	var front_z: float = board_z + side * 0.047
	var border := Color(0.91, 0.93, 0.92)
	var frame := Color(0.20, 0.22, 0.24)
	for x in [-0.90, 0.90]:
		_box(world, Vector3(x, height + 0.45, board_z), Vector3(0.035, 1.08, 0.075), border)
	_box(world, Vector3(0, height + 0.975, board_z), Vector3(1.83, 0.035, 0.075), border)
	_box(world, Vector3(0, height - 0.07, board_z), Vector3(1.84, 0.09, 0.09), frame)
	var mark := Color(0.93, 0.95, 0.94)
	for x in [-0.29, 0.29]:
		_box(world, Vector3(x, height + 0.23, front_z + side * 0.01), Vector3(0.025, 0.42, 0.015), mark)
	for y in [height + 0.03, height + 0.43]:
		_box(world, Vector3(0, y, front_z + side * 0.01), Vector3(0.60, 0.025, 0.015), mark)
	# Red breakaway mount bridges glass and iron; the animated pivot remains
	# at the board so a hanging dunk bends the rim and net together.
	var rim_back: float = rim_z - side * 0.20
	var bracket := _box(world, Vector3(0, height - 0.015, (rim_back + front_z) * 0.5), Vector3(0.15, 0.08, absf(rim_back - front_z) + 0.04), Color(0.76, 0.19, 0.10))
	bracket.name = "RimBracketRight" if side > 0.0 else "RimBracketLeft"
	_box(world, Vector3(0, height - 0.035, front_z), Vector3(0.22, 0.16, 0.035), Color(0.76, 0.19, 0.10))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.21
	ring.outer_radius = 0.24
	ring.rings = 24
	ring.ring_segments = 8
	ring.material = _material(Color(0.90, 0.28, 0.08))
	var rim := MeshInstance3D.new()
	rim.mesh = ring
	if side > 0.0:
		rim_pivot = Node3D.new()
		rim_pivot.name = "MovingRim"
		rim_pivot.position = Vector3(0, height, front_z)
		world.add_child(rim_pivot)
		rim.position = Vector3(0, height, rim_z) - rim_pivot.position
		rim_pivot.add_child(rim)
	else:
		rim.position = Vector3(0, height, rim_z)
		world.add_child(rim)
	# Interlaced, slightly tapered net. Segments deform with the existing 2D
	# ball/net contact and wobble rather than blocking the ball at the rim.
	if side > 0.0:
		net_rim = Vector3(0, height, rim_z)
	else:
		left_net_rim = Vector3(0, height, rim_z)
	for i in 12:
		for row in 3:
			for direction in [-1.0, 1.0]:
				var strand_parent: Node3D = rim_pivot if side > 0.0 else world
				var strand := _box(strand_parent, Vector3.ZERO, Vector3.ONE, Color(0.90, 0.90, 0.84))
				if side > 0.0:
					net_strands.append({"mesh": strand, "index": i, "row": row, "direction": direction})
				else:
					left_net_strands.append({"mesh": strand, "index": i, "row": row, "direction": direction})

func _segment(mesh: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	mesh.position = (a + b) * 0.5
	var distance := a.distance_to(b)
	mesh.scale = Vector3(radius, radius, maxf(distance, 0.001))
	if distance > 0.001:
		var direction := (b - a).normalized()
		mesh.basis = Basis.looking_at(direction, Vector3.UP if absf(direction.y) < 0.99 else Vector3.FORWARD)
		mesh.scale = Vector3(radius, radius, maxf(distance, 0.001))

func _soft_shadow(parent: Node3D) -> MeshInstance3D:
	# A soft, cheap contact shadow, independent of mobile GPU shadow maps.
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2((x - 31.5) / 31.5, (y - 31.5) / 31.5).length()
			var alpha: float = pow(maxf(1.0 - d, 0.0), 1.5) * 0.48
			image.set_pixel(x, y, Color(0.015, 0.02, 0.025, alpha))
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(1.20, 1.65)
	quad.material = material
	var result := MeshInstance3D.new()
	result.name = "PlayerSoftShadow"
	result.mesh = quad
	result.rotation.x = -PI * 0.5
	parent.add_child(result)
	return result

func _make_player_body(skin: Color) -> void:
	# Simple continuous body in the player's outfit, anchored below the eyes.
	var colours: Dictionary = Avatar.colours(true)
	lower_body = Node3D.new()
	lower_body.name = "PlayerBody"
	body_rig.add_child(lower_body)
	# No chest surface in front of the eye: it would occlude the shoes when
	# looking down. Sleeves connect the arms at the edge of the view instead.
	for side in [-1.0, 1.0]:
		var sleeve := _sphere(lower_body, 1.0, colours["jersey"])
		sleeve.position = Vector3(side * 0.31, -0.62, 0.04)
		sleeve.scale = Vector3(0.105, 0.11, 0.105)
		var shorts := _sphere(lower_body, 1.0, colours["shorts"])
		var shin := _sphere(lower_body, 1.0, skin)
		var shoe := _sphere(lower_body, 1.0, colours["shoes"])
		shoe.name = "LeftShoe" if side < 0.0 else "RightShoe"
		# Dark outsole and laces give the foot a sneaker silhouette.
		var sole := _sphere(shoe, 1.0, Color(0.22, 0.23, 0.26))
		sole.position = Vector3(0, -0.60, 0)
		sole.scale = Vector3(0.98, 0.25, 0.98)
		for j in 3:
			var lace := _box(shoe, Vector3(0, 0.88, -0.26 + j * 0.24), Vector3(1.0, 0.09, 0.09), Color(0.72, 0.74, 0.76))
		legs.append({"side": side, "shorts": shorts, "shin": shin, "shoe": shoe})

func _update_player_legs() -> void:
	# Alternate steps in player space. Feet rest at the actual court height,
	# not at a fixed camera offset (the eyes bob while walking).
	var ground_y: float = 0.08 - view_pos.y
	for leg in legs:
		var side: float = leg["side"]
		var step: float = sin(stride_phase + (PI if side > 0.0 else 0.0)) * stride_amount
		var foot_y: float = ground_y + maxf(step, 0.0) * 0.09
		var hip := Vector3(side * 0.17, -0.94, 0.04)
		var knee := Vector3(side * 0.17, lerpf(-0.94, ground_y, 0.48), -0.01 - step * 0.08)
		var ankle := Vector3(side * 0.17, foot_y + 0.08, -0.03 - step * 0.20)
		_limb(leg["shorts"], hip, knee, 0.105)
		_limb(leg["shin"], knee, ankle, 0.075)
		leg["shoe"].position = Vector3(ankle.x, foot_y, ankle.z - 0.09)
		leg["shoe"].scale = Vector3(0.095, 0.065, 0.18)
		# A slight heel-to-toe roll instead of sliding rigidly across the floor.
		leg["shoe"].rotation.x = -step * 0.14

func _limb(mesh: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	# Sphere meshes are elongated into softly rounded segments along local Z.
	mesh.position = (a + b) * 0.5
	var distance := a.distance_to(b)
	mesh.scale = Vector3(radius, radius, maxf(distance * 0.5, 0.001))
	if distance > 0.001:
		var direction := (b - a).normalized()
		mesh.basis = Basis.looking_at(direction, Vector3.UP if absf(direction.y) < 0.99 else Vector3.FORWARD)
		mesh.scale = Vector3(radius, radius, maxf(distance * 0.5, 0.001))

func _smooth_arm(mesh_instance: MeshInstance3D, shoulder: Vector3, elbow: Vector3, wrist: Vector3) -> void:
	# A low-poly smooth tube along a quadratic curve; only two lightweight
	# meshes update, and the wrist/elbow never separate as the pose changes.
	var mesh: ImmediateMesh = mesh_instance.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 12
	var segments := 12
	var vertices: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for r in rings:
		var t: float = float(r) / float(rings - 1)
		var center: Vector3 = shoulder * (1.0 - t) * (1.0 - t) + elbow * 2.0 * (1.0 - t) * t + wrist * t * t
		var tangent: Vector3 = ((elbow - shoulder) * (1.0 - t) + (wrist - elbow) * t).normalized()
		if tangent.length_squared() < 0.01:
			tangent = Vector3.FORWARD
		var ref: Vector3 = Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var u: Vector3 = tangent.cross(ref).normalized()
		var v: Vector3 = tangent.cross(u).normalized()
		var radius: float = lerpf(0.105, 0.052, t) + sin(t * PI) * 0.008
		for j in segments:
			var angle: float = TAU * float(j) / float(segments)
			var normal: Vector3 = u * cos(angle) + v * sin(angle)
			vertices.append(center + normal * radius)
			normals.append(normal)
	for r in rings - 1:
		for j in segments:
			var a: int = r * segments + j
			var b: int = r * segments + (j + 1) % segments
			var c: int = (r + 1) * segments + j
			var d: int = (r + 1) * segments + (j + 1) % segments
			for idx in [a, c, b, b, c, d]:
				mesh.surface_set_normal(normals[idx])
				mesh.surface_add_vertex(vertices[idx])
	mesh.surface_end()

func _update_net() -> void:
	# Swish follows the existing ball/net contact, while a rim hit still gives
	# the net a shorter residual shake. Visual only: never affects ball physics.
	# The attachment stays fixed at the board; iron and net tilt together.
	var bend: float = clampf(float(court.court_art.rim_bend[1]), 0.0, 1.0)
	rim_pivot.rotation.x = bend * 0.28
	var wobble: float = court.net_wobble
	var contact: Vector2 = court.court_art.solo_net_contact
	if court.dunk_phase in ["hang", "drop"] and court.dunk_ball_t < 0.55:
		contact = Vector2(clampf(court.dunk_ball_t / 0.45, 0.0, 1.0), 0.0)
	_update_net_strands(net_strands, net_rim, rim_pivot.position, wobble, contact)
	_update_net_strands(left_net_strands, left_net_rim, Vector3.ZERO, float(court.court_art.net_wobble[0]), court.court_art.solo_net_contact_left)

func _update_net_strands(strands: Array[Dictionary], center: Vector3, origin: Vector3, wobble: float, contact: Vector2) -> void:
	for piece in strands:
		var i: int = piece["index"]
		var row: int = piece["row"]
		var direction: float = piece["direction"]
		var endpoints: Array[Vector3] = []
		for j in 2:
			var level: float = float(row + j) / 3.0
			var angle: float = TAU * float(i) / 12.0 + direction * float((row + j) % 2) * TAU / 24.0
			var push := 0.0
			if contact.x >= 0.0:
				push = maxf(0.0, 1.0 - absf(level - contact.x) * 2.5) * smoothstep(0.0, 0.33, level)
			# The mouth stays anchored; the middle opens around the ball and
			# the lower strands pull down, then settle as the 2D reaction fades.
			var r: float = lerpf(0.22, 0.14, level) + push * 0.075
			var sway: float = sin(court.net_t * 13.0 + level * 3.0 + angle) * wobble * level * 0.045
			var sideways: float = contact.y * push * 0.035 if contact.x >= 0.0 else 0.0
			endpoints.append(center + Vector3(cos(angle) * r + sway + sideways, -0.44 * level - push * 0.045, sin(angle) * r + sway * 0.55))
		_segment(piece["mesh"], endpoints[0] - origin, endpoints[1] - origin, 0.006)

func sync() -> void:
	if not visible or camera == null:
		return
	var p: Vector2 = court.player_pos
	var delta: float = minf(get_process_delta_time(), 0.05)
	# Follow actual player displacement, so keyboard, mouse and touch all use
	# the same restrained stride, and standing/dribbling never bobs the view.
	var distance: float = p.distance_to(last_player_pos) * SCALE if motion_initialized else 0.0
	last_player_pos = p
	motion_initialized = true
	var walking: bool = distance > 0.0005 and court.dunk_phase == "" and court.layup_left <= 0.0
	stride_phase += minf(distance, 0.20) * 5.5
	stride_amount = move_toward(stride_amount, 1.0 if walking else 0.0, delta * 5.0)
	if (previous_dunk_phase == "drop" and court.dunk_phase == "") or (previous_layup_left > 0.0 and court.layup_left <= 0.0):
		landing_pulse = 1.0
	previous_dunk_phase = court.dunk_phase
	previous_layup_left = court.layup_left
	landing_pulse = move_toward(landing_pulse, 0.0, delta * 3.5)
	var toward: Vector2 = (court.RIM - p).normalized()
	if toward.length_squared() < 0.01:
		toward = Vector2.RIGHT
	var near_rim: Vector2 = court.RIM - toward * (1.05 / SCALE)
	var lift := 0.0
	if court.dunk_phase == "rise":
		var f: float = court._dunk_prog()
		p = p.lerp(near_rim, smoothstep(0.0, 0.8, f))
		lift = court._meter_lift() * SCALE
	elif court.dunk_phase == "hang":
		p = near_rim
		lift = court._meter_lift() * SCALE
	elif court.dunk_phase == "drop":
		var f: float = clampf(court.dunk_anim / 0.5, 0.0, 1.0)
		p = near_rim.lerp(p, f)
		lift = court._meter_lift() * SCALE * (1.0 - f)
	elif court.layup_left > 0.0:
		lift = sin((1.0 - court.layup_left / 0.8) * PI) * 0.32
	var bob: float = sin(stride_phase * 2.0) * 0.012 * stride_amount - sin(landing_pulse * PI) * 0.035
	# Eyes stay below the ring; reaching up is done by the arms, not by
	# raising the camera above the backboard and looking down on the basket.
	if court.dunk_phase != "":
		lift = minf(lift, maxf(Court.RIM_HEIGHT * SCALE - 0.42 - 1.65, 0.0))
	var desired := Vector3(p.y * SCALE, 1.65 + lift + bob, -p.x * SCALE)
	if court.dunk_phase == "hang":
		desired.x += sin(court.hang_swing_t * 2.0) * 0.045
	var snap_view: bool = not camera_initialized
	if snap_view:
		view_pos = desired
		camera_initialized = true
	else:
		view_pos = view_pos.lerp(desired, clampf(delta * 15.0, 0.0, 1.0))
	camera.position = view_pos
	if street_moon != null:
		# Fixed direction in world space, follows translation but not camera rotation.
		street_moon.position = view_pos + Vector3(42, 65, -48)
	if street_stars != null:
		street_stars.position = view_pos
	if street_rain != null:
		street_rain.advance(delta, view_pos, WeatherArt.weather() == "rain")
	var target_court: Vector2 = court._first_person_target()
	var target := Vector3(target_court.y * SCALE, 1.65, -target_court.x * SCALE)
	var shot_assist: bool = court.charging or (court.shot_anim > 0.0 and not court.layup_shot)
	if shot_assist or court.dunk_phase != "" or court.layup_left > 0.0 or court.fp_layup_tracking:
		# Track the real basket from the player's approach, tilting upward to
		# see the finish. Position and direction ease back after landing.
		var rim := Vector3(court.RIM.y * SCALE, Court.RIM_HEIGHT * SCALE + 0.10, -court.RIM.x * SCALE)
		var horizontal := Vector3(rim.x - view_pos.x, 0.0, rim.z - view_pos.z)
		if horizontal.length() < 0.18:
			horizontal = Vector3(toward.y, 0.0, -toward.x) * 0.18
		target = view_pos + horizontal + Vector3(0.0, maxf(rim.y - view_pos.y, 0.10), 0.0)
	var assisted: bool = shot_assist or court.dunk_phase != "" or court.layup_left > 0.0 or court.fp_layup_tracking
	# Keep the actual final assisted orientation rather than returning to the
	# stale pre-shot free-look angles. The player can still look around normally.
	if previous_assisted and not assisted:
		_initialize_free_look()
	previous_assisted = assisted
	var look: Vector3 = target - view_pos
	if not free_initialized and look.length_squared() > 0.0025:
		view_direction = look.normalized()
		_initialize_free_look()
	if not assisted:
		look = Vector3(-sin(free_yaw) * cos(free_pitch), sin(free_pitch), -cos(free_yaw) * cos(free_pitch))
	if look.length_squared() > 0.0025:
		look = look.normalized()
		if snap_view or view_direction.length_squared() < 0.1:
			view_direction = look
		else:
			var turn_speed: float = 7.0 if shot_assist else (court.view_turn_speed() if court.has_method("view_turn_speed") else 11.0)
			var weight: float = 1.0 - exp(-delta * turn_speed)
			# Interpolate angles rather than vectors: even looking exactly away
			# from the basket has a stable, smooth direction to turn.
			var yaw_now := atan2(-view_direction.x, -view_direction.z)
			var yaw_target := atan2(-look.x, -look.z)
			var pitch_now := asin(clampf(view_direction.y, -1.0, 1.0))
			var pitch_target := asin(clampf(look.y, -1.0, 1.0))
			var yaw := lerp_angle(yaw_now, yaw_target, weight)
			var pitch := lerpf(pitch_now, pitch_target, weight)
			view_direction = Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		camera.look_at(view_pos + view_direction, Vector3.UP)

	# Game physics, timing and scoring still belong to SoloCourt. The visual
	# hands complete a brief release and blend into that existing flight path.
	var is_jump_shot: bool = court.shot_anim > 0.0 and court.dunk_phase == "" and court.layup_left <= 0.0 and not court.layup_shot
	var shooting_side: float = -1.0 if Game.shooting_hand() < 0.0 else 1.0
	if is_jump_shot and not shot_visual_active:
		shot_release_start = last_loaded_ball if had_shot_load else Vector3(shooting_side * 0.24, 0.02, -0.88)
		var release_tip := Vector3(shooting_side * 0.17, 0.28, -1.08)
		shot_release_world = camera.to_global(release_tip)
		shot_visual_active = true
	elif not is_jump_shot:
		shot_visual_active = false
		if not court.charging:
			had_shot_load = false
	var layup_active: bool = court.layup_left > 0.0
	var layup_progress: float = clampf((0.8 - court.layup_left) / 0.38, 0.0, 1.0) if layup_active else 0.0
	var layup_tip := Vector3(shooting_side * 0.28, 0.36, -1.05)
	var in_hand_release: bool = is_jump_shot and court.shot_anim < 0.12
	var dunk_drop: bool = court.dunk_phase in ["hang", "drop"] and not court.ball_live
	ball.visible = (court.ball_live or court.ball_recall or dunk_drop) and not in_hand_release
	hand_ball.visible = (not ball.visible and not court.solo_loose) or in_hand_release
	if court.has_method("local_has_ball") and not court.local_has_ball():
		hand_ball.visible = false
	if court.ball_live or court.ball_recall:
		var real_ball := Vector3(court.ball_pos.y * SCALE, maxf(court.ball_h, 0.0) * SCALE + 0.125, -court.ball_pos.x * SCALE)
		if layup_active and court.layup_left <= 0.42:
			var blend: float = smoothstep(0.0, 0.18, 0.42 - court.layup_left)
			ball.position = camera.to_global(layup_tip).lerp(real_ball, blend)
		elif is_jump_shot and court.shot_anim < 0.32:
			var blend: float = smoothstep(0.12, 0.32, court.shot_anim)
			ball.position = shot_release_world.lerp(real_ball, blend)
		else:
			ball.position = real_ball
		ball.rotation.z = court.ball_spin
	elif dunk_drop:
		var fall: float = clampf(court.dunk_ball_t * 1.7, 0.0, 1.0)
		ball.position = Vector3(0, lerpf(Court.RIM_HEIGHT * SCALE, 0.125, fall * fall), -court.RIM.x * SCALE)
	ball_shadow.visible = ball.visible or hand_ball.visible
	if ball_shadow.visible:
		var shadow_ball: Vector3 = ball.global_position if ball.visible else hand_ball.global_position
		ball_shadow.position = Vector3(shadow_ball.x, 0.058, shadow_ball.z)
		var shadow_size: float = clampf(1.0 - shadow_ball.y * 0.16, 0.35, 1.0)
		ball_shadow.scale = Vector3(shadow_size, 1.0, shadow_size)
	var shadow_forward := Vector3(view_direction.x, 0.0, view_direction.z).normalized()
	player_shadow.position = Vector3(p.y * SCALE, 0.065, -p.x * SCALE) + shadow_forward * 0.27
	player_shadow.rotation.z = atan2(-view_direction.x, -view_direction.z)
	var shadow_spread: float = clampf(1.0 - lift * 0.20, 0.55, 1.0)
	player_shadow.scale = Vector3(shadow_spread, shadow_spread, 1.0)

	var side: float = -1.0 if court.hand_left else 1.0
	# Exact same phase and cadence as Avatar.DRIBBLE in the 2D court.
	var bounce: float = absf(sin(court.dribble_t * 1.15))
	var ball_x: float = side * 0.48
	var dribble_side: float = side
	var switching: bool = court.trick_t > 0.0 and court.trick_kind in ["hand_switch", "crossover", "behind", "spin", "dropstep"]
	if switching:
		var duration: float = 0.80 if court.trick_kind == "spin" else 0.45
		var trick_progress: float = clampf(1.0 - court.trick_t / duration, 0.0, 1.0)
		ball_x = lerpf(-side * 0.48, side * 0.48, smoothstep(0.0, 1.0, trick_progress))
		# Ball crosses independently, hitting the floor halfway between hands.
		bounce = absf(cos(trick_progress * PI))
		dribble_side = -side if trick_progress < 0.5 else side
	var hold_position := Vector3(ball_x, -1.48 + 0.78 * bounce, -1.25 + 0.37 * bounce)
	if court.charging and court.layup_left <= 0.0:
		# Gather at the strong side, then lift to the set point by the face.
		var load: float = clampf(court.charge / maxf(court.ideal * 0.85, 0.20), 0.0, 1.0)
		var gather := Vector3(shooting_side * 0.40, -0.72, -1.12)
		var pocket := Vector3(shooting_side * 0.28, -0.32, -0.91)
		var set_point := Vector3(shooting_side * 0.23, 0.06, -0.84)
		if load < 0.42:
			hold_position = gather.lerp(pocket, smoothstep(0.0, 0.42, load))
		else:
			hold_position = pocket.lerp(set_point, smoothstep(0.42, 1.0, load))
		last_loaded_ball = hold_position
		had_shot_load = true
	elif court.pump_t > 0.0:
		var fake: float = 1.0 - absf((1.0 - court.pump_t / 0.35) * 2.0 - 1.0)
		hold_position = Vector3(shooting_side * 0.31, lerpf(-0.62, -0.05, fake), -0.95)
	elif in_hand_release:
		var extend: float = smoothstep(0.0, 0.12, court.shot_anim)
		hold_position = shot_release_start.lerp(Vector3(shooting_side * 0.17, 0.28, -1.08), extend)
	elif layup_active:
		hold_position = Vector3(shooting_side * 0.40, -0.72, -1.05).lerp(layup_tip, smoothstep(0.0, 1.0, layup_progress))
	elif court.dunk_phase == "rise":
		var f: float = smoothstep(0.0, 1.0, court._dunk_prog())
		hold_position = Vector3(side * lerpf(0.38, 0.16, f), lerpf(-0.65, 0.32, f), lerpf(-1.15, -0.85, f))

	var dunk_active: bool = court.dunk_phase != ""
	# Shots and finishes retain their authored camera-relative arm poses; the
	# ordinary dribble belongs to the level body, not to the eyes' pitch.
	var body_locked: bool = not (court.charging or court.pump_t > 0.0 or is_jump_shot or layup_active or dunk_active)
	body_rig.rotation.x = -asin(clampf(view_direction.y, -1.0, 1.0)) if body_locked else 0.0
	lower_body.visible = body_locked
	_update_player_legs()
	var dunk_sample: Dictionary = DunkStyle.sample(court.dunk_style, court._dunk_prog() if court.dunk_phase == "rise" else 1.0) if dunk_active else {}
	var dunk_both: bool = bool(dunk_sample.get("both", false))
	if court.dunk_phase == "rise" and dunk_both:
		hold_position.x = 0.0

	hand_ball.position = hold_position
	hand_ball.rotation.z = court.dribble_t * 0.7
	if hand_ball.visible and not ball.visible:
		var held_position: Vector3 = hand_ball.global_position
		ball_shadow.position = Vector3(held_position.x, 0.065, held_position.z)
		var held_shadow_size: float = clampf(1.0 - held_position.y * 0.16, 0.35, 1.0)
		ball_shadow.scale = Vector3(held_shadow_size, 1.0, held_shadow_size)

	for arm in arms:
		var arm_side: float = arm["side"]
		var strong: bool = arm_side == shooting_side
		var single_hand: bool = not (is_jump_shot or layup_active or court.charging or court.pump_t > 0.0 or court.dunk_phase != "")
		var empty_hands: bool = body_locked and not hand_ball.visible
		var show_arm: bool = body_locked or not single_hand or arm_side == dribble_side
		if dunk_active and not dunk_both:
			show_arm = arm_side == side
		for key in ["upper", "forearm", "elbow", "wrist"]:
			arm[key].visible = false
		arm["smooth"].visible = show_arm
		arm["palm"].visible = show_arm
		var shoulder := Vector3(arm_side * 0.31, -0.62, 0.04) if body_locked else Vector3(arm_side * 0.50, -0.88, -0.48)
		var rest := Vector3(arm_side * 0.42, -1.04, -0.95)
		if body_locked and (empty_hands or arm_side != dribble_side):
			rest = Vector3(arm_side * 0.39, -1.20, -0.12 + sin(stride_phase + (PI if arm_side > 0.0 else 0.0)) * 0.12 * stride_amount)
		var palm_target := rest
		var wrist_angle := 0.0
		if is_jump_shot:
			var elapsed: float = court.shot_anim
			var start_hand: Vector3 = shot_release_start + (Vector3(0, -0.13, 0.04) if strong else Vector3(arm_side * 0.14, -0.02, 0.03))
			var follow := Vector3(shooting_side * 0.17, 0.20, -1.04)
			if strong:
				var extension: float = smoothstep(0.0, 0.14, elapsed)
				palm_target = start_hand.lerp(follow, extension)
				wrist_angle = -45.0 * smoothstep(0.08, 0.22, elapsed)
				var settle: float = smoothstep(0.42, 0.88, elapsed)
				palm_target = palm_target.lerp(rest, settle)
				wrist_angle *= 1.0 - settle
			else:
				palm_target = start_hand.lerp(rest, smoothstep(0.06, 0.45, elapsed))
		elif layup_active:
			if strong:
				var raised: Vector3 = hold_position + Vector3(0, -0.12, 0.06)
				var follow: float = smoothstep(0.06, 0.42, 0.42 - court.layup_left)
				palm_target = raised.lerp(rest, follow)
				wrist_angle = -25.0 * smoothstep(0.0, 0.12, 0.42 - court.layup_left) * (1.0 - follow)
		elif hand_ball.visible:
			if court.charging or court.pump_t > 0.0:
				# Shooting hand supports under/behind the ball; guide hand is
				# on its side and does not push it on release.
				palm_target = hold_position + (Vector3(0, -0.13, 0.04) if strong else Vector3(arm_side * 0.14, -0.02, 0.03))
			elif court.dunk_phase == "rise":
				palm_target = hold_position + (Vector3(arm_side * 0.14, -0.02, 0.04) if dunk_both else Vector3(0.0, -0.12, 0.04))
			elif dribble_side == arm_side:
				# Stay on the active side as the ball travels on its own.
				var hand_x: float = arm_side * 0.48 if switching else ball_x
				palm_target = Vector3(hand_x, maxf(hold_position.y + 0.17, -1.06), lerpf(-0.52, hold_position.z + 0.10, smoothstep(0.35, 1.0, bounce)))
		elif court.dunk_phase == "hang":
			var grip: Vector3 = camera.to_local(rim_pivot.to_global(net_rim - rim_pivot.position + Vector3(arm_side * 0.16, 0.02, 0.17)))
			palm_target = grip
		if (held_cone != null or held_dummy) and body_locked and arm_side != dribble_side:
			palm_target = Vector3(arm_side * 0.32, -0.82, -0.48)
			if held_cone != null:
				held_cone.global_position = body_rig.to_global(palm_target + Vector3(0, -0.12, -0.03))
				held_cone.global_rotation = Vector3.ZERO
			elif held_dummy:
				training_dummy.global_position = body_rig.to_global(palm_target + Vector3(0, -0.48, -0.1))
				training_dummy.global_rotation = Vector3(0, free_yaw, 0)
		var elbow: Vector3 = shoulder.lerp(palm_target, 0.50) + Vector3(arm_side * 0.08, -0.12, 0.10)
		if body_locked and not empty_hands and arm_side == dribble_side:
			# Bend outward and back at the elbow, with a subtle dribble flex.
			elbow = shoulder.lerp(palm_target, 0.46) + Vector3(arm_side * 0.20, -0.18 + 0.06 * bounce, 0.22)
		elif body_locked:
			elbow = shoulder.lerp(palm_target, 0.54) + Vector3(arm_side * 0.05, 0.0, 0.04)
		_limb(arm["upper"], shoulder, elbow, 0.105)
		_limb(arm["forearm"], elbow, palm_target, 0.085)
		arm["elbow"].position = elbow
		arm["wrist"].position = palm_target
		if show_arm:
			_smooth_arm(arm["smooth"], shoulder, elbow, palm_target)
		arm["palm"].position = palm_target
		arm["palm"].rotation_degrees.x = wrist_angle

	if held_dummy and not body_locked:
		training_dummy.global_position = camera.to_global(Vector3(-0.32, -1.10, -0.60))
		training_dummy.global_rotation = Vector3(0, free_yaw, 0)
	if held_cone != null and not body_locked:
		held_cone.global_position = camera.to_global(Vector3(-0.32, -0.78, -0.60))
		held_cone.global_rotation = Vector3.ZERO
	_update_net()
	_update_lighting()
	for i in mini(people.size(), court.npcs.size()):
		var n: Dictionary = court.npcs[i]
		var npc_pos: Vector2 = n["pos"]
		people[i].update_pose(n, court.player_pos, court.ball_pos, court.ball_h, delta, SCALE, court.LEFT_RIM)
		var state: String = n["state"]
		npc_balls[i].visible = state in ["windup", "shoot", "fall", "chase"]
		if state == "windup":
			n.erase("shot_release_world")
			var left_hand: Node3D = people[i].limbs[0]["hand"]
			var right_hand: Node3D = people[i].limbs[1]["hand"]
			npc_balls[i].global_position = (left_hand.global_position + right_hand.global_position) * 0.5 + Vector3.UP * 0.07
		elif state == "shoot":
			var t: float = clampf(float(n["t"]), 0.0, 1.0)
			if not n.has("shot_release_world"):
				var left_hand: Node3D = people[i].limbs[0]["hand"]
				var right_hand: Node3D = people[i].limbs[1]["hand"]
				n["shot_release_world"] = (left_hand.global_position + right_hand.global_position) * 0.5 + Vector3.UP * 0.07
			var release: Vector3 = n["shot_release_world"]
			var rim := Vector3(court.LEFT_RIM.y * SCALE, Court.RIM_HEIGHT * SCALE, -court.LEFT_RIM.x * SCALE)
			npc_balls[i].global_position = release.lerp(rim, t) + Vector3.UP * sin(t * PI) * 2.0
		elif state == "fall":
			var t: float = clampf(float(n["t"]) / 0.9, 0.0, 1.0)
			var q: Vector2 = court.LEFT_RIM.lerp(Vector2(n["target"]), minf(t / 0.65, 1.0))
			var height: float = lerpf(Court.RIM_HEIGHT * SCALE, 0.125, minf(t / 0.65, 1.0)) + sin(clampf((t - 0.65) / 0.35, 0.0, 1.0) * PI) * 0.35
			npc_balls[i].position = Vector3(q.y * SCALE, height, -q.x * SCALE)
		elif state == "chase":
			var q: Vector2 = n["target"]
			npc_balls[i].position = Vector3(q.y * SCALE, 0.125, -q.x * SCALE)
