extends Node2D

func _ready() -> void:
	# The featured news is translated in both supported languages.
	var saved_lang: String = Loc.lang
	for language in ["en", "it"]:
		Loc.lang = language
		assert(Loc.t("news.first_person") != "news.first_person")
		assert(Loc.t("news.first_person.b") != "news.first_person.b")
	Loc.lang = saved_lang
	# Existing probe exercises explicit view switching and indoor equipment.
	Settings.data["court_default_3d"] = false
	Settings.data["shot_meter_style"] = "arc"
	Game.profile = Game.default_profile()
	Game.profile["last_building"] = "park"
	Game.profile["name"] = "SAKER"
	var scene = load("res://src/scenes/SoloCourt.tscn").instantiate()
	add_child(scene)
	await get_tree().process_frame
	assert(scene.first_person == null)
	scene._toggle_first_person()
	for i in 30:
		await get_tree().process_frame
	assert(scene.first_person_on and scene.first_person.visible)
	assert(scene.first_person.camera.current)
	assert(scene.first_person.viewport.find_child("StreetLowPolyTree", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetPaintSemicircle", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetNeighbourhoodBuilding", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetParkLawn", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetParkFarBoundary", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetParkFarRoad", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetParkEdgeBuilding", true, false) != null)
	assert(scene.first_person._street_building_colour(0, 1.0) != scene.first_person._street_building_colour(1, 1.0))
	assert(scene.first_person.viewport.find_children("StreetParkBench*", "MeshInstance3D", true, false).size() == 2)
	assert(scene.first_person.viewport.find_child("StreetParkBin", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetContinuousGround", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetNeighbourhoodRoad", true, false) != null)
	assert(scene.first_person.viewport.find_child("StreetGrassTufts", true, false) != null)
	assert(scene.first_person.street_lamps.size() == 4)
	assert(scene.first_person.street_moon != null)
	assert(scene.first_person.street_stars != null)
	assert(scene.first_person.street_stars.multimesh.instance_count == 100)
	var rain = scene.first_person.street_rain
	assert(rain != null and rain.drops.multimesh.instance_count == 240)
	rain.advance(0.0, Vector3.ZERO, true)
	rain.splash_cursor = 0
	rain.drop_positions[0] = Vector3(0, 0.07, 0)
	var previous_impacts: int = rain.impact_count
	rain.advance(0.05, Vector3.ZERO, true)
	assert(rain.impact_count > previous_impacts)
	assert(absf(rain.splash_positions[0].y - rain.ground_height(Vector3.ZERO)) < 0.001)
	rain.advance(0.01, Vector3.ZERO, false)
	assert(not rain.visible)
	var old_minutes: int = int(Game.profile["minutes"])
	Game.profile["minutes"] = 23 * 60
	scene.first_person.last_night = -1.0
	scene.first_person._update_lighting()
	assert(scene.first_person.sun_light.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_ONLY)
	assert(scene.first_person.street_moon.visible and scene.first_person.street_stars.visible)
	Game.profile["minutes"] = old_minutes
	scene.first_person.last_night = -1.0
	scene.first_person._update_lighting()
	scene.first_person._set_street_night_lighting(0.0)
	assert(not scene.first_person.street_moon.visible and not scene.first_person.street_stars.visible and not scene.first_person.street_lamps[0].visible)
	scene.first_person._set_street_night_lighting(1.0)
	assert(scene.first_person.street_moon.visible and scene.first_person.street_stars.visible and scene.first_person.street_lamps[0].visible)
	assert(scene.first_person.street_lamps[0].light_energy > 0.0)
	var lit_windows: MultiMeshInstance3D = scene.first_person.viewport.find_child("StreetWindowsLit", true, false)
	assert(lit_windows != null and lit_windows.multimesh.instance_count > 0)
	assert(scene.first_person.street_dark_windows.size() > 0)
	scene.first_person._set_street_window_night(0.0)
	assert(scene.first_person.street_window_lit_mat.emission_energy_multiplier == 0.0)
	scene.first_person._set_street_window_night(1.0)
	assert(scene.first_person.street_window_lit_mat.emission_energy_multiplier > 1.0)
	scene.first_person.last_night = -1.0
	scene.first_person._update_lighting()
	assert(CourtStage.street_colours()["asphalt"] == Color(0.27, 0.26, 0.24))
	assert(CourtStage.street_colours()["key"] == Color(0.62, 0.27, 0.17))
	# No training locker or equipment is created in the outdoor court.
	assert(scene.first_person.training_cones.is_empty())
	assert(scene.first_person.locker_doors.is_empty())
	assert(scene.first_person.training_dummy == null)
	assert(scene.first_person._render_size_for(Vector2i(1920, 1080), false, false) == Vector2i(1920, 1080))
	assert(scene.first_person._render_size_for(Vector2i(2400, 1080), false, true) == Vector2i(1600, 720))
	assert(scene.first_person._render_size_for(Vector2i(1920, 1080), true, false) == Vector2i(960, 540))
	assert(scene.first_person.viewport.size == scene.first_person._render_size_for(get_window().size, bool(Settings.get_v("lowgfx", false)), OS.has_feature("mobile")))
	var fp_picture: TextureRect = scene.first_person.find_child("FirstPersonPicture", true, false)
	assert(fp_picture != null and fp_picture.texture == scene.first_person.viewport.get_texture())
	assert(not scene.court_art.visible)
	assert(scene.first_person.hand_ball.visible)
	assert(scene.first_person.people.size() == scene.npcs.size())
	var companion = scene.first_person.people[0]
	assert(companion is Node3D and companion.limbs.size() == 2)
	assert(companion.torso.mesh is ArrayMesh and companion.torso.scale.z > 0.1)
	# A reachable or distant target may move, but bone lengths never change.
	for target in [Vector3(0, -0.2, -0.1), Vector3(2, -3, 1), Vector3(0, 0, 0)]:
		var joints: Array[Vector3] = companion._two_bone(Vector3.ZERO, target, 0.34, 0.31, Vector3.RIGHT)
		assert(absf(joints[0].length() - 0.34) < 0.001)
		assert(absf(joints[1].distance_to(joints[0]) - 0.31) < 0.001)
	assert(scene.solo_weather_layer.layer == 11)
	assert(scene.solo_weather.get("first_person_mode"))
	assert(not Sfx._streams.has("rim_creak") and Sfx.DUNK_HEY != null)
	Sfx.dunk_exclamation()
	assert(Sfx._vpool.back().stream == Sfx.DUNK_HEY and Sfx._vpool.back().bus == "Voice")
	# Outdoor dribbles remain on the normal dry SFX pool.
	Sfx.dribble_thud(not scene.outdoor)
	assert(AudioServer.get_bus_index(Sfx.GYM_BUS) == -1)
	assert(Sfx._pool.back().bus == "SFX")
	# All four corners reach both the baseline and the true arc endpoint.
	var width: float = Court.COURT_H * scene.first_person.SCALE
	var length: float = Court.COURT_W * scene.first_person.SCALE
	var radius: float = Court.FIBA_ARC_R * scene.first_person.SCALE
	var corner_x: float = (Court.COURT_H * 0.5 - Court.FIBA_CORNER_INSET) * scene.first_person.SCALE
	var dz: float = sqrt(radius * radius - corner_x * corner_x)
	for side in [-1.0, 1.0]:
		for x_side in [-1.0, 1.0]:
			var node_name: String = "ThreeCorner_%s_%s" % ["R" if side > 0 else "L", "P" if x_side > 0 else "N"]
			var corner: MeshInstance3D = scene.first_person.viewport.find_child(node_name, true, false)
			assert(corner != null)
			var mesh: BoxMesh = corner.mesh
			var baseline: float = -side * length * 0.5
			var rim_z: float = -side * (Court.COURT_W * 0.5 - Court.FIBA_HOOP_INSET) * scene.first_person.SCALE
			var join: float = rim_z + side * dz
			assert(absf(corner.position.x - x_side * corner_x) < 0.001)
			assert(absf(corner.position.z - (baseline + join) * 0.5) < 0.001)
			assert(absf(mesh.size.z - absf(join - baseline)) < 0.03)
			assert(absf(corner.position.x) < width * 0.5)
	assert(absf(scene.first_person.center_logo.rotation.y - PI * 0.5) < 0.001)
	assert(scene.first_person.side_graffiti.text == "SAKER")
	assert(scene.first_person.side_graffiti.global_position.x < -Court.COURT_H * 0.5 * scene.first_person.SCALE)
	# Exactly the same phase as the 2D Avatar dribble.
	scene.set_process(false)
	scene.dribble_t = 0.0
	scene.first_person.sync()
	var low: float = scene.first_person.hand_ball.position.y
	scene.dribble_t = PI / (2.0 * 1.15)
	scene.first_person.sync()
	var high: float = scene.first_person.hand_ball.position.y
	assert(high - low > 0.7)
	# The eyes may pitch, but the dribble stays at the same world height.
	scene.dribble_t = 0.0
	scene.first_person.free_yaw = 0.0
	scene.first_person.free_pitch = 0.0
	scene.first_person.camera_initialized = false
	scene.first_person.sync()
	var dribble_ground_height: float = scene.first_person.hand_ball.global_position.y
	for pitch in [-0.85, 0.85]:
		scene.first_person.free_pitch = pitch
		scene.first_person.camera_initialized = false
		scene.first_person.sync()
		assert(absf(scene.first_person.hand_ball.global_position.y - dribble_ground_height) < 0.01)
		assert(scene.first_person.hand_ball.global_position.y >= 0.125)
		if pitch < 0.0:
			assert(scene.first_person.lower_body.visible and scene.first_person.legs.size() == 2)
			var shoe: MeshInstance3D = scene.first_person.legs[0]["shoe"]
			var shoe_screen: Vector2 = scene.first_person.camera.unproject_position(shoe.global_position)
			assert(not scene.first_person.camera.is_position_behind(shoe.global_position))
			assert(shoe_screen.y > 0.0 and shoe_screen.y < scene.first_person.viewport.size.y)
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("/tmp/first-person-feet.png")
		if pitch > 0.0:
			var screen_ball: Vector2 = scene.first_person.camera.unproject_position(scene.first_person.hand_ball.global_position)
			assert(scene.first_person.camera.is_position_behind(scene.first_person.hand_ball.global_position) or screen_ball.y > scene.first_person.viewport.size.y)
	scene.first_person.stride_amount = 1.0
	scene.first_person.stride_phase = PI * 0.5
	scene.first_person._update_player_legs()
	var left_step: float = scene.first_person.legs[0]["shoe"].position.z
	var right_step: float = scene.first_person.legs[1]["shoe"].position.z
	assert(absf(left_step - right_step) > 0.3)
	scene.first_person.stride_amount = 0.0
	scene.first_person._update_player_legs()
	assert(absf(scene.first_person.legs[0]["shoe"].position.z - scene.first_person.legs[1]["shoe"].position.z) < 0.001)
	scene.first_person.free_pitch = 0.0
	scene.first_person.camera_initialized = false
	scene.dribble_t = PI / (2.0 * 1.15)
	scene.first_person.sync()
	assert(scene.first_person.hand_ball.position.z > -1.5)
	assert(scene.first_person.hand_ball.position.x > 0.45)
	scene.hand_left = true
	scene.first_person.sync()
	assert(scene.first_person.hand_ball.position.x < -0.45)
	scene.hand_left = false
	scene.first_person.sync()
	# No ball: both arms hang at the sides, and a soft body shadow remains.
	scene.solo_loose = true
	scene.first_person.sync()
	assert(not scene.first_person.hand_ball.visible)
	assert(scene.first_person.arms[0]["smooth"].visible and scene.first_person.arms[1]["smooth"].visible)
	assert(scene.first_person.arms[0]["palm"].position.y < -1.1)
	assert(scene.first_person.player_shadow.visible)
	scene.solo_loose = false
	scene.first_person.sync()
	# Crossover switches visible hands and moves independently of the palm.
	assert(scene.first_person.arms[1]["palm"].visible and scene.first_person.arms[0]["palm"].visible)
	scene.trick_kind = "hand_switch"
	scene.hand_left = true
	scene.trick_t = 0.40
	scene.first_person.sync()
	assert(scene.first_person.arms[1]["palm"].visible and scene.first_person.arms[0]["palm"].visible)
	assert(scene.first_person.hand_ball.position.x > 0.3)
	scene.trick_t = 0.225
	scene.first_person.sync()
	assert(scene.first_person.arms[0]["palm"].visible and scene.first_person.arms[1]["palm"].visible)
	assert(absf(scene.first_person.hand_ball.position.x) < 0.03)
	assert(scene.first_person.hand_ball.position.distance_to(scene.first_person.arms[0]["palm"].position) > 0.4)
	scene.trick_t = 0.02
	scene.first_person.sync()
	assert(scene.first_person.hand_ball.position.x < -0.4)
	# Switch back and non-switching stepback both use the correct hand.
	scene.hand_left = false
	scene.trick_t = 0.02
	scene.first_person.sync()
	assert(scene.first_person.arms[1]["palm"].visible and scene.first_person.arms[0]["palm"].visible)
	scene.trick_kind = "stepback"
	scene.trick_t = 0.4
	scene.first_person.sync()
	assert(scene.first_person.hand_ball.position.x > 0.45)
	scene.trick_t = 0.0
	scene.first_person.sync()
	assert(scene._first_person_target() == scene.RIM)
	assert(scene.first_person.arms.size() == 2)
	assert(scene.first_person.arms[0]["forearm"].position.length() > 0.1)
	assert(scene.first_person.arms[1]["smooth"].mesh.get_surface_count() == 1)
	assert(scene.first_person.arms[1]["smooth"].visible)
	assert(not scene.first_person.arms[1]["forearm"].visible)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/first-person-preview.png")
	# Look from the 2D near sideline: logo must read upright on the floor.
	var camera: Camera3D = scene.first_person.camera
	camera.position = Vector3(4.0, 6.0, 0.0)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/hcl-logo.png")
	camera.position = Vector3(0.0, 1.65, -4.5)
	camera.look_at(scene.first_person.side_graffiti.global_position, Vector3.UP)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/hcl-wall.png")
	scene.first_person.camera_initialized = false
	scene.first_person.sync()
	# Verify the swish deformation follows contact without changing physics.
	scene.net_wobble = 0.0
	scene.court_art.solo_net_contact = Vector2(-1, 0)
	scene.first_person._update_net()
	var strand: MeshInstance3D = scene.first_person.net_strands[0]["mesh"]
	var resting: Vector3 = strand.position
	scene.court_art.solo_net_contact = Vector2(0.5, 0.5)
	scene.first_person._update_net()
	assert(strand.position.distance_to(resting) > 0.005)
	assert(scene.first_person.net_strands.size() == 72)
	assert(scene.first_person.left_net_strands.size() == 72)
	var left_strand: MeshInstance3D = scene.first_person.left_net_strands[0]["mesh"]
	scene.court_art.solo_net_contact_left = Vector2(-1, 0)
	scene.first_person._update_net()
	var left_resting: Vector3 = left_strand.position
	var right_before: Vector3 = strand.position
	scene.court_art.solo_net_contact_left = Vector2(0.5, 0.0)
	scene.first_person._update_net()
	assert(left_strand.position.distance_to(left_resting) > 0.005)
	assert(strand.position.distance_to(right_before) < 0.001)
	scene.court_art.solo_net_contact_left = Vector2(-1, 0)
	var bracket: MeshInstance3D = scene.first_person.viewport.find_child("RimBracketRight", true, false)
	assert(bracket != null)
	var glass_board: MeshInstance3D = scene.first_person.viewport.find_child("GlassBackboardRight", true, false)
	assert(glass_board != null)
	var glass_material: StandardMaterial3D = glass_board.material_override
	assert(glass_material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
	assert(glass_material.albedo_color.a > 0.1 and glass_material.albedo_color.a < 0.5)
	var bracket_mesh: BoxMesh = bracket.mesh
	assert(bracket_mesh.size.z < 0.12)
	assert(absf(scene.first_person.net_rim.z - scene.first_person.rim_pivot.position.z - 0.233) < 0.01)
	# Side-on view shows the board, ring bracket, and pole as one assembly.
	camera.position = scene.first_person.net_rim + Vector3(2.7, -0.9, 1.0)
	camera.look_at(scene.first_person.net_rim, Vector3.UP)
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/hoop-side.png")
	camera.position = scene.first_person.net_rim + Vector3(0, -0.8, 4.5)
	camera.look_at(scene.first_person.net_rim, Vector3.UP)
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/hoop-front.png")
	scene.first_person.camera_initialized = false
	scene.first_person.sync()
	scene.court_art.solo_net_contact = Vector2(-1, 0)
	scene.first_person._update_net()
	# The HCL companion has real volume, not a camera-facing billboard.
	var original_pos: Vector2 = scene.npcs[0]["pos"]
	var original_state: String = scene.npcs[0]["state"]
	scene.npcs[0]["pos"] = Vector2(430, -90)
	scene.npcs[0]["state"] = "wait"
	scene.first_person.sync()
	for i in 5: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/hcl-characters.png")
	scene.npcs[0]["pos"] = original_pos
	scene.npcs[0]["state"] = original_state
	scene.first_person.sync()
	# Shooting turns a free camera back to the basket in the same frame.
	scene.first_person.view_direction = Vector3(0, 0, 1)
	scene.first_person.free_yaw = PI
	scene._shoot_down()
	scene.first_person.sync()
	var shot_rim := Vector3(scene.RIM.y * scene.first_person.SCALE, Court.RIM_HEIGHT * scene.first_person.SCALE + 0.10, -scene.RIM.x * scene.first_person.SCALE)
	var first_turn: float = scene.first_person.view_direction.dot((shot_rim - scene.first_person.view_pos).normalized())
	assert(first_turn < 0.95)
	for i in 90:
		await get_tree().process_frame
		scene.first_person.sync()
	assert(scene.first_person.view_direction.dot((shot_rim - scene.first_person.view_pos).normalized()) > 0.98)
	# Exercise the actual touch actions and the first-person shot pose over time.
	assert(scene.charging)
	scene.charge = 0.20
	scene.first_person.sync()
	var pocket: Vector3 = scene.first_person.hand_ball.position
	scene.charge = scene.ideal
	scene._place_meter()
	assert(scene.meter.size == Vector2(200, 130))
	assert(absf(scene.meter.position.x + 100.0 - get_viewport_rect().size.x * 0.5) < 1.0)
	assert(scene.meter.position.y == 58.0)
	scene.first_person.sync()
	var loaded: Vector3 = scene.first_person.hand_ball.position
	assert(loaded.y > pocket.y + 0.2)
	assert(scene.first_person.hand_ball.visible)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/shot-load.png")
	scene._shoot_up()
	assert(scene.fp_make_effect.kind == "green" and scene.fp_make_effect.remaining > 0.0)
	assert(scene.ball_live and scene.shot_anim > 0.0)
	var game_ball_pos: Vector2 = scene.ball_pos
	scene.shot_anim = 0.06
	scene.first_person.sync()
	assert(scene.first_person.hand_ball.visible and not scene.first_person.ball.visible)
	assert(scene.ball_pos == game_ball_pos)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/shot-release.png")
	scene.shot_anim = 0.18
	scene.first_person.sync()
	assert(scene.first_person.ball.visible and not scene.first_person.hand_ball.visible)
	var shooting_arm: Dictionary = scene.first_person.arms[0] if Game.shooting_hand() < 0.0 else scene.first_person.arms[1]
	var extended: Vector3 = shooting_arm["palm"].position
	assert(extended.y > 0.1)
	assert(shooting_arm["palm"].rotation_degrees.x < -30.0)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/shot-follow.png")
	scene.shot_anim = 0.85
	scene.first_person.sync()
	assert(shooting_arm["palm"].position.y < -0.90)
	var end_shot_direction: Vector3 = scene.first_person.view_direction
	scene.shot_anim = 0.0
	scene.ball_live = false
	scene.solo_loose = false
	scene.first_person.sync()
	for i in 20:
		await get_tree().process_frame
		scene.first_person.sync()
	assert(scene.first_person.view_direction.dot(end_shot_direction) > 0.999)
	var kept_yaw: float = scene.first_person.free_yaw
	scene.first_person._apply_look_drag(Vector2(100, 0))
	assert(scene.first_person.free_yaw != kept_yaw)
	# A left-handed profile must load on the left; a short tap is still a fake.
	Game.profile["hand"] = "L"
	scene._shoot_down()
	scene.charge = scene.ideal
	scene.first_person.sync()
	assert(scene.first_person.hand_ball.position.x < 0.0)
	scene.charge = 0.08
	scene._shoot_up()
	assert(scene.pump_t > 0.0 and not scene.ball_live)
	Game.profile["hand"] = "R"
	scene.pump_t = 0.0
	scene.first_person.sync()
	# Layup gathers with one arm and blends into the original bank-shot flight.
	scene.player_pos = scene.RIM + Vector2(-125, 0)
	scene.solo_loose = false
	scene.ball_live = false
	scene._shoot_down()
	assert(scene.layup_left > 0.0)
	scene.layup_left = 0.76
	scene.first_person.sync()
	var layup_low: float = scene.first_person.hand_ball.position.y
	scene.layup_left = 0.43
	scene.first_person.camera_initialized = false
	scene.first_person.sync()
	assert(-scene.first_person.camera.global_basis.z.y > 0.25)
	assert(scene.first_person.hand_ball.position.y > layup_low + 0.6)
	var weak: Dictionary = scene.first_person.arms[0]
	assert(weak["palm"].position.y < -0.9)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/fp-layup.png")
	scene._release_layup()
	scene.layup_left = 0.38
	scene.first_person.sync()
	assert(scene.ball_live and scene.layup_bank and scene.first_person.ball.visible)
	assert(scene.fp_layup_tracking and scene.layup_shot)
	scene.layup_left = 0.0
	scene.first_person.camera_initialized = false
	scene.first_person.sync()
	assert(-scene.first_person.camera.global_basis.z.y > 0.25)
	assert(scene.first_person.ball.visible and not scene.first_person.hand_ball.visible)
	# The released 3D bank shot must actually reach the board and a made
	# attempt must pass through the hoop, including when starting close.
	scene.shot_made = true
	for i in 150:
		scene._step_ball(1.0 / 60.0)
		if scene.scored_this_shot: break
	assert(not scene.layup_bank and scene.scored_this_shot)
	scene.fp_layup_tracking = false
	scene.layup_shot = false
	scene.ball_live = false
	scene.solo_loose = false
	scene.shot_anim = 0.0
	scene.player_pos = Vector2.ZERO
	# The visual camera actually travels toward the rim and rises in a dunk.
	scene.dunk_phase = "rise"
	scene.dunk_style = DunkStyle.TOMAHAWK
	scene.hand_left = false
	scene.dunk_rise_t = 0.7
	scene.dunk_anim = 0.0
	scene.first_person.camera_initialized = false
	scene.first_person.sync()
	var start_position: Vector3 = scene.first_person.camera.position
	scene.dunk_anim = 0.69
	scene.first_person.camera_initialized = false
	scene.first_person.sync()
	assert(scene.first_person.camera.position.y > start_position.y + 0.25)
	assert(scene.first_person.camera.position.z < start_position.z - 1.0)
	assert(scene.first_person.camera.position.y < Court.RIM_HEIGHT * scene.first_person.SCALE - 0.3)
	assert(-scene.first_person.camera.global_basis.z.y > 0.15)
	# A one-handed dunk uses the actual dribbling hand, a two-handed dunk
	# raises both, and left-handed finishes mirror the same pose.
	assert(scene.first_person.arms[1]["palm"].visible and not scene.first_person.arms[0]["palm"].visible)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/first-person-one-dunk.png")
	scene.hand_left = true
	scene.first_person.sync()
	assert(scene.first_person.arms[0]["palm"].visible and not scene.first_person.arms[1]["palm"].visible)
	scene.hand_left = false
	scene.dunk_style = DunkStyle.TWO_HAND
	scene.first_person.sync()
	assert(scene.first_person.arms[0]["palm"].visible and scene.first_person.arms[1]["palm"].visible)
	assert(absf(scene.first_person.hand_ball.position.x) < 0.01)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/first-person-dunk.png")
	scene.dunk_style = DunkStyle.TOMAHAWK
	scene._dunk_throw()
	assert(scene.fp_make_effect.kind == "dunk")
	assert(scene.dunk_physical_ball and scene.ball_live and scene.ball_vh < 0.0)
	scene.dunk_phase = "hang"
	scene.dunk_ball_t = 0.15
	scene.court_art.rim_bend[1] = 0.8
	scene.first_person.sync()
	assert(scene.first_person.arms[1]["palm"].visible and not scene.first_person.arms[0]["palm"].visible)
	assert(scene.first_person.rim_pivot.rotation.x > 0.2)
	scene.court_art.rim_bend[1] = 0.0
	scene.first_person._update_net()
	assert(scene.first_person.rim_pivot.rotation.x == 0.0)
	assert(scene.first_person.ball.visible and not scene.first_person.hand_ball.visible)
	scene.dunk_phase = ""
	scene.ball_live = true
	scene.ball_pos = Vector2(500, 25)
	scene.ball_h = 110.0
	scene.first_person.sync()
	assert(scene.first_person.ball.visible and not scene.first_person.hand_ball.visible)
	assert(absf(scene.first_person.ball.position.x - 0.4) < 0.01)
	scene.solo_loose = true
	scene._pick_ok = true
	scene.ball_h = 1.0
	scene.ball_pos = Vector2(-450, 25)
	assert(scene._first_person_target() == scene.ball_pos)
	# Contact with visible iron produces a small continuous upward rebound.
	scene.scored_this_shot = false
	scene.shot_made = false
	scene.ball_ghost_rim = false
	scene.through_rim = false
	scene.ball_live = true
	scene.ball_recall = false
	scene.solo_loose = true
	scene.prev_pos = scene.RIM + Vector2(-18, 0)
	scene.ball_pos = scene.prev_pos + Vector2(1, 0)
	scene.prev_h = scene.RIM_HEIGHT + 1.0
	scene.ball_h = scene.RIM_HEIGHT - 1.0
	scene.ball_vel = Vector2(140, 0)
	scene.ball_vh = -240.0
	var before_iron: Vector2 = scene.ball_pos
	scene._collide_rim()
	assert(scene.ball_pos.distance_to(before_iron) < 3.0)
	assert(scene.ball_vh > 0.0 and scene.ball_vel.x < 0.0)
	assert(not scene.through_rim)
	assert(Sfx._streams.has("outdoor_rim_miss"))
	assert(Sfx._pool.back().stream == Sfx._streams["outdoor_rim_miss"] and Sfx._pool.back().bus == "SFX")
	# 2D outdoor, indoor, made attempts, swishes and airballs each choose
	# the correct stream. They all use the real rim-collision routine.
	Sfx._trial_miss_i = 0
	Sfx._trial_swish_i = 0
	for test_case in [
		{"outdoor": true, "made": false, "distance": 48.0, "sound": "outdoor_rim_miss"},
		{"outdoor": false, "made": false, "distance": 48.0, "sound": "trial_miss6"},
		{"outdoor": true, "made": true, "distance": 48.0, "sound": "rim"},
		{"outdoor": true, "made": true, "distance": 0.0, "sound": "trial_swish_old"},
	]:
		scene.first_person_on = false
		scene.outdoor = test_case["outdoor"]
		scene.shot_made = test_case["made"]
		scene.scored_this_shot = false
		scene.ball_ghost_rim = false
		scene.through_rim = false
		scene.ball_rattled = false
		scene.prev_pos = scene.RIM + Vector2(test_case["distance"], 0)
		scene.ball_pos = scene.prev_pos
		scene.prev_h = scene.RIM_HEIGHT + 1.0
		scene.ball_h = scene.RIM_HEIGHT - 1.0
		scene.ball_vel = Vector2(140, 0)
		scene.ball_vh = -240.0
		scene._collide_rim()
		assert(Sfx._pool.back().stream == Sfx._streams[test_case["sound"]])
	var last_audio: AudioStreamPlayer = Sfx._pool.back()
	scene.outdoor = true
	scene.shot_made = false
	scene.prev_pos = scene.RIM + Vector2(150, 0)
	scene.ball_pos = scene.prev_pos
	scene.prev_h = scene.RIM_HEIGHT + 1.0
	scene.ball_h = scene.RIM_HEIGHT - 1.0
	scene.ball_vh = -240.0
	scene._collide_rim()
	assert(Sfx._pool.back() == last_audio) # airball: no collision or sound
	scene.first_person_on = true
	# Backboard contact reflects only inside its visible width.
	scene.layup_bank = false
	scene.ball_pos = scene.RIM + Vector2(43, 0)
	scene.ball_h = scene.RIM_HEIGHT + 20
	scene.ball_vel = Vector2(180, 30)
	scene._collide_backboard()
	assert(scene.ball_vel.x < 0 and absf(scene.ball_pos.x - scene.RIM.x - scene._backboard_ball_plane()) < 0.01)
	scene.ball_pos = scene.RIM + Vector2(43, 100)
	scene.ball_vel = Vector2(180, 0)
	scene._collide_backboard()
	assert(scene.ball_vel.x > 0)
	# Follow an actual missed flight: finite positions, bounded steps, and
	# dissipating floor bounces without being falsely counted as a swish.
	scene.ball_ghost_rim = false
	scene.shot_made = false
	scene._launch_ball(scene.RIM + Vector2(-300, 0), scene.RIM + Vector2(17, 0))
	var saw_impact := false
	for i in 240:
		var before: Vector2 = scene.ball_pos
		var previous_height: float = scene.ball_h
		var previous_vh: float = scene.ball_vh
		scene._step_ball(1.0 / 60.0)
		assert(scene.ball_pos.is_finite() and is_finite(scene.ball_h))
		assert(scene.ball_pos.distance_to(before) < 20.0)
		assert(scene.ball_h >= 0.0)
		if previous_vh < 0.0 and scene.ball_vh > 0.0 and previous_height > 1.0:
			saw_impact = true
	assert(saw_impact and not scene.through_rim)
	assert(scene.ball_h < 20.0)
	# Repeated iron contacts used to trap the yellow ball above the rim.
	# Sweep angles, speeds and frame rates; all must eventually fall.
	for fps in [30.0, 60.0, 120.0]:
		for a in 12:
			var angle: float = TAU * float(a) / 12.0
			var radial := Vector2(cos(angle), sin(angle))
			scene._launch_ball(scene.RIM - radial * 300.0, scene.RIM - radial * (13.0 + float(a % 6)))
			scene.shot_made = false
			scene.ball_ghost_rim = false
			for tick in int(fps * 4.0):
				scene._step_ball(1.0 / fps)
				assert(scene.ball_pos.is_finite() and is_finite(scene.ball_h))
			assert(scene.ball_h < 35.0)
	# Falling from rim height yields multiple genuine rebounds, with the
	# rendered ball lifting smoothly above its radius at the floor.
	scene.ball_live = true
	scene.solo_loose = true
	scene.first_floor_contact = false
	scene.floor_pickup_delay = 0.0
	scene.ball_pos = scene.RIM + Vector2(-120, 0)
	scene.ball_h = scene.RIM_HEIGHT
	scene.ball_vh = 0.0
	scene.ball_vel = Vector2(20, 0)
	var bounces := 0
	var max_after_first := 0.0
	for i in 150:
		var v_before: float = scene.ball_vh
		scene._step_ball(1.0 / 60.0)
		if v_before < -60.0 and scene.ball_vh > 0.0:
			bounces += 1
		if bounces == 1:
			max_after_first = maxf(max_after_first, scene.ball_h)
	assert(bounces >= 2 and max_after_first > 40.0)
	scene.ball_h = 4.0
	scene.shot_anim = 0.0
	scene.first_person.sync()
	assert(absf(scene.first_person.ball.position.y - (0.125 + 4.0 * scene.first_person.SCALE)) < 0.001)
	scene._toggle_first_person()
	assert(not scene.first_person_on and not scene.first_person.visible)
	scene._place_meter()
	assert(scene.meter.size == Vector2(120, 78))
	assert(scene.court_art.visible)
	assert(scene.first_person.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	assert(scene.solo_weather_layer.layer == 8)
	assert(not scene.solo_weather.get("first_person_mode"))
	# Indoor floor must use the selected HCL parquet palette (including black).
	var old_floor: int = int(Settings.get_v("floor_style", 0))
	Settings.set_v("floor_style", 1)
	var material: StandardMaterial3D = scene.first_person._floor_material(false)
	var sample: Color = material.albedo_texture.get_image().get_pixel(5, 5)
	assert(sample.r < 0.25 and sample.g < 0.25 and sample.b < 0.25)
	Settings.set_v("floor_style", old_floor)
	scene.queue_free()
	await get_tree().process_frame
	Game.profile["last_building"] = "court"
	var indoor = load("res://src/scenes/SoloCourt.tscn").instantiate()
	add_child(indoor)
	await get_tree().process_frame
	assert(not indoor.outdoor)
	# Only ball and shoes in this gym use a gentle, SFX-controlled reverb.
	Sfx.dribble_thud(not indoor.outdoor)
	var gym_bus: int = AudioServer.get_bus_index(Sfx.GYM_BUS)
	assert(gym_bus >= 0 and AudioServer.get_bus_send(gym_bus) == "SFX")
	assert(AudioServer.get_bus_effect_count(gym_bus) == 1)
	var echo: AudioEffectReverb = AudioServer.get_bus_effect(gym_bus, 0)
	assert(echo != null and echo.wet > 0.0 and echo.wet <= 0.15 and echo.dry == 1.0)
	assert(AudioServer.is_bus_effect_enabled(gym_bus, 0))
	assert(Sfx._gym_pool.back().bus == Sfx.GYM_BUS)
	Sfx._squeak_cd = 0.0
	Sfx.squeak(not indoor.outdoor)
	assert(Sfx._gym_pool.back().stream in [Sfx._streams["squeak1"], Sfx._streams["squeak2"], Sfx._streams["squeak3"]])
	assert(Sfx.music.bus == "Music" and Sfx.ambient.bus == "SFX")
	# Indoor starts in 2D, with the same persistent world of equipment later
	# shown by first person. Exercise menu, touch-equivalent actions and keys.
	assert(indoor.first_person != null and not indoor.first_person_on)
	var shared = indoor.first_person
	assert(shared.training_cones.size() == 3 and not shared.visible)
	indoor.set_process(false)
	var initial_pos: Vector2 = indoor.player_pos
	indoor.player_pos = Vector2(-shared.locker_pos.z / shared.SCALE, Court.COURT_H * 0.5 - 40.0)
	indoor._update_cone_button()
	assert(indoor.locker_button.visible and indoor.locker_button.text.contains("G"))
	indoor.get_node("Camera2D").position = indoor._screen(indoor.player_pos)
	indoor.queue_redraw()
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/locker-2d.png")
	var open_key := InputEventKey.new()
	open_key.keycode = KEY_G
	open_key.pressed = true
	indoor._input(open_key)
	assert(indoor.locker_menu_open and shared.locker_is_open)
	var take_2d: Button = indoor.locker_panel.body.find_child("TakeCone", false, false)
	take_2d.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert(shared.held_cone != null and shared.stored_cone_count() == 2)
	indoor.player_pos = Vector2(0, 0)
	shared.sync_training_carry_2d()
	var shared_cone: RigidBody3D = shared.held_cone
	indoor._update_cone_button()
	var place_key := InputEventKey.new()
	place_key.keycode = KEY_F
	place_key.pressed = true
	indoor._input(place_key)
	assert(shared.held_cone == null and not shared_cone.freeze)
	await get_tree().create_timer(1.2).timeout
	var dropped_pos: Vector3 = shared_cone.global_position
	assert(dropped_pos.y > 0.12 and dropped_pos.y < 0.35)
	indoor.queue_redraw()
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/equipment-2d.png")
	indoor._toggle_first_person()
	assert(indoor.first_person == shared and not shared_cone.get_meta("stored"))
	assert(shared_cone.global_position.distance_to(dropped_pos) < 0.1)
	# Take in 3D, carry back to 2D, and return to the same locker.
	indoor._cone_action()
	assert(shared.held_cone == shared_cone)
	indoor._toggle_first_person()
	assert(not indoor.first_person_on and shared.held_cone == shared_cone)
	indoor.player_pos = Vector2(-shared.locker_pos.z / shared.SCALE, Court.COURT_H * 0.5 - 40.0)
	shared.sync_training_carry_2d()
	indoor._open_training_locker()
	var return_2d: Button = indoor.locker_panel.body.find_child("ReturnEquipment", false, false)
	assert(return_2d != null)
	return_2d.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert(shared.stored_cone_count() == 3 and shared.held_cone == null)
	# A dummy placed in 2D remains in the same world position on switching.
	indoor._open_training_locker()
	var dummy_2d: Button = indoor.locker_panel.body.find_child("TakeDummy", false, false)
	dummy_2d.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert(shared.held_dummy)
	indoor.player_pos = Vector2(0, 0)
	shared.sync_training_carry_2d()
	indoor._cone_action()
	assert(not shared.held_dummy and not shared.training_dummy.get_meta("stored"))
	var placed_dummy: Vector3 = shared.training_dummy.global_position
	indoor.get_node("Camera2D").position = indoor._screen(indoor.player_pos)
	indoor.queue_redraw()
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/defender-2d.png")
	indoor._toggle_first_person()
	assert(shared.training_dummy.global_position.distance_to(placed_dummy) < 0.001)
	indoor._cone_action()
	assert(shared.held_dummy)
	indoor._toggle_first_person()
	indoor.player_pos = Vector2(-shared.locker_pos.z / shared.SCALE, Court.COURT_H * 0.5 - 40.0)
	indoor._open_training_locker()
	return_2d = indoor.locker_panel.body.find_child("ReturnEquipment", false, false)
	return_2d.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert(shared.training_dummy.get_meta("stored") and not shared.held_dummy)
	indoor.player_pos = initial_pos
	indoor.set_process(true)
	indoor._toggle_first_person()
	for i in 20: await get_tree().process_frame
	assert(indoor.first_person.people.size() == 2)
	# The locker is beyond the sideline, front facing the court; closed doors
	# conceal all three cones. Its action is reachable from the painted court.
	var fp = indoor.first_person
	assert(fp.training_cones.size() == 3 and fp.locker_doors.size() == 2)
	assert(fp.locker_pos.x - 0.38 > Court.COURT_H * fp.SCALE * 0.5)
	for cone in fp.training_cones:
		assert(not cone.visible and cone.freeze and cone.get_meta("stored"))
	var saved_player: Vector2 = indoor.player_pos
	indoor.set_process(false)
	indoor.player_pos = Vector2(-fp.locker_pos.z / fp.SCALE, Court.COURT_H * 0.5 - 40.0)
	fp.camera_initialized = false
	fp.sync()
	indoor._update_cone_button()
	assert(indoor.locker_button.visible and indoor.locker_button.text.contains("LOCKER"))
	assert(fp.mouse_captured)
	# Capture the two door states from the court-facing side for review.
	fp.camera.position = fp.locker_pos + Vector3(-2.4, 1.3, 0)
	fp.camera.look_at(fp.locker_pos + Vector3(0, 0.7, 0), Vector3.UP)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/locker-closed.png")
	indoor._open_training_locker()
	assert(indoor.locker_menu_open and fp.locker_is_open and not fp.mouse_captured)
	assert(fp.stored_cone_count() == 3)
	for cone in fp.training_cones: assert(cone.visible)
	await get_tree().create_timer(0.35).timeout
	assert(fp.locker_doors[0].rotation.y < -1.0 and fp.locker_doors[1].rotation.y > 1.0)
	var panel: GamePanel = indoor.locker_panel
	assert(panel != null and panel.name == "TrainingLockerMenu")
	panel.visible = false
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/locker-open.png")
	panel.visible = true
	var take: Button = panel.body.find_child("TakeCone", false, false)
	assert(take != null and not take.disabled)
	take.pressed.emit()
	assert(fp.held_cone != null and fp.stored_cone_count() == 2)
	await get_tree().create_timer(0.3).timeout
	assert(not indoor.locker_menu_open and not fp.locker_is_open and fp.mouse_captured)
	for cone in fp.training_cones:
		if cone.get_meta("stored"): assert(not cone.visible)
	fp.sync()
	var released: RigidBody3D = fp.held_cone
	assert(released.global_position.y > 0.3)
	indoor._cone_action()
	assert(fp.held_cone == null and not released.freeze)
	await get_tree().create_timer(1.5).timeout
	assert(released.global_position.y > 0.12 and released.global_position.y < 0.35)
	assert(fp._nearby_training_cone() == released)
	indoor._cone_action()
	assert(fp.held_cone == released)
	indoor._cone_action()
	# Return the recovered cone from the menu and verify it returns to its slot.
	indoor._cone_action()
	assert(fp.held_cone == released)
	indoor._open_training_locker()
	var return_button: Button = indoor.locker_panel.body.find_child("ReturnEquipment", false, false)
	assert(return_button != null)
	assert(indoor.locker_panel.body.find_child("TakeDummy", false, false).disabled)
	return_button.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert(fp.held_cone == null and fp.stored_cone_count() == 3 and not released.visible)
	# Take the defender, place upright, retrieve and return it.
	indoor._open_training_locker()
	var take_dummy: Button = indoor.locker_panel.body.find_child("TakeDummy", false, false)
	assert(take_dummy != null and not take_dummy.disabled)
	take_dummy.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert(fp.held_dummy and not fp.training_dummy.get_meta("stored"))
	assert(not fp.take_stored_cone() and not fp.take_stored_dummy())
	fp.sync()
	assert(fp.training_dummy.visible)
	indoor._cone_action()
	assert(not fp.held_dummy and absf(fp.training_dummy.global_position.y - 0.04) < 0.001)
	fp.camera.position = fp.training_dummy.global_position + Vector3(0, 1.5, 3.1)
	fp.camera.look_at(fp.training_dummy.global_position + Vector3(0, 1.1, 0), Vector3.UP)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/training-defender.png")
	# The player can pick up and put away the same placed mannequin.
	assert(fp.near_training_dummy())
	var dummy_center := Vector2(-fp.training_dummy.global_position.z / fp.SCALE, fp.training_dummy.global_position.x / fp.SCALE)
	assert(fp.avoid_training_dummy(dummy_center).distance_to(dummy_center) > 20.0)
	indoor._cone_action()
	assert(fp.held_dummy)
	indoor._open_training_locker()
	return_button = indoor.locker_panel.body.find_child("ReturnEquipment", false, false)
	assert(return_button != null)
	return_button.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert(not fp.held_dummy and fp.training_dummy.get_meta("stored") and not fp.training_dummy.visible)
	# Check the exit/back path, too: nothing taken and doors close together.
	indoor.player_pos.x -= 55
	indoor._open_training_locker()
	assert(indoor.locker_menu_open)
	indoor.locker_panel.close()
	await get_tree().create_timer(0.3).timeout
	assert(not indoor.locker_menu_open and not fp.locker_is_open and fp.stored_cone_count() == 3)
	indoor.player_pos = saved_player
	indoor.set_process(true)
	# Every 3D shooter must face the hoop even when the user is elsewhere.
	for person in fp.people:
		var shooter := {"pos": Vector2(-400, 100), "state": "shoot", "moving": false}
		person.update_pose(shooter, Vector2(500, -200), Vector2.ZERO, 0.0, 0.016, fp.SCALE, indoor.LEFT_RIM)
		var rim_dir: Vector2 = (indoor.LEFT_RIM - Vector2(shooter["pos"])).normalized()
		assert(person.facing_dir.dot(rim_dir) > 0.999)
		var facing3: Vector3 = -person.basis.z
		assert(facing3.dot(Vector3(rim_dir.y, 0, -rim_dir.x)) > 0.999)
		shooter["state"] = "windup"
		shooter["shot_duration"] = 0.6
		shooter["t"] = 0.0
		person.update_pose(shooter, Vector2.ZERO, Vector2.ZERO, 0.0, 0.016, fp.SCALE, indoor.LEFT_RIM)
		var low_hand: Vector3 = person.limbs[0]["hand"].position
		shooter["t"] = 0.6
		person.update_pose(shooter, Vector2.ZERO, Vector2.ZERO, 0.0, 0.016, fp.SCALE, indoor.LEFT_RIM)
		assert(person.limbs[0]["hand"].position.y > low_hand.y + 0.4)
		assert(person.limbs[0]["hand"].position.y > 1.75)
	# Windup precedes flight, and a made NPC shot only reacts on its own net.
	var saved_npcs: Array = indoor.npcs
	indoor.npcs = [{"pos": Vector2(-400, 100), "state": "wait", "t": 0.0, "moving": false}]
	indoor._update_npcs(0.01)
	assert(indoor.npcs[0]["state"] == "windup")
	indoor.npcs[0]["t"] = indoor.npcs[0]["shot_duration"]
	indoor._update_npcs(0.01)
	assert(indoor.npcs[0]["state"] == "shoot")
	indoor.npcs[0]["made"] = true
	indoor.npcs[0]["t"] = 0.99
	indoor.npc_net_reaction_left = 0.0
	indoor._update_npcs(0.02)
	assert(indoor.npcs[0]["state"] == "fall" and indoor.npc_net_reaction_left > 0.0)
	indoor._step_net_contact(0.12)
	assert(indoor.court_art.solo_net_contact_left.x >= 0.0)
	indoor.npcs = saved_npcs
	# Captured mouse: approach, see the E prompt, open dialogue, then use the
	# freed pointer for the choices and regain capture on closing.
	indoor.player_pos = indoor.npcs[0]["pos"] + Vector2(70, 0)
	indoor._update_talk_button()
	assert(indoor.talk_button.visible and indoor.talk_button.text.contains("E"))
	# Capture a close front view with the interaction prompt for visual review.
	indoor.set_process(false)
	indoor.first_person.sync()
	var close_person: Node3D = indoor.first_person.people[0]
	close_person.rotation.y = 0.0
	indoor.first_person.camera.position = close_person.global_position + Vector3(0, 1.45, -2.6)
	indoor.first_person.camera.look_at(close_person.global_position + Vector3(0, 1.05, 0), Vector3.UP)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/companion-close.png")
	assert(indoor.first_person.mouse_captured)
	var talk_key := InputEventKey.new()
	talk_key.keycode = KEY_E
	talk_key.pressed = true
	indoor._input(talk_key)
	assert(indoor.talking and not indoor.first_person.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var dialog: Control = indoor.hud_layer.find_child("CompanionDialog", false, false)
	assert(dialog != null)
	dialog.queue_free()
	await get_tree().process_frame
	assert(not indoor.talking and indoor.first_person.mouse_captured)
	indoor.set_process(true)
	indoor.player_pos = Vector2(0, 0)
	indoor._update_talk_button()
	assert(not indoor.talk_button.visible)
	var arena: Node3D = indoor.first_person.viewport.find_child("HCLIndoorArena", true, false)
	assert(arena != null)
	var gym_fill: OmniLight3D = arena.find_child("GymSoftFill", true, false)
	assert(gym_fill != null and not gym_fill.shadow_enabled and gym_fill.light_energy > 0.0)
	for row in 8:
		assert(arena.find_child("BleacherTier%d" % row, true, false) != null)
	var seats: MultiMeshInstance3D = arena.find_child("EmptyBleacherSeats", true, false)
	assert(seats.multimesh.instance_count == 304)
	assert(arena.find_child("ScorersTable", true, false) != null)
	assert(arena.find_child("TeamBench", true, false) != null)
	get_viewport().get_texture().get_image().save_png("/tmp/hcl-indoor.png")
	indoor.set_process(false)
	var indoor_camera: Camera3D = indoor.first_person.camera
	indoor_camera.position = Vector3(0.0, 2.1, 0.0)
	indoor_camera.look_at(Vector3(-width * 0.5 - 4.0, 2.0, 0.0), Vector3.UP)
	for i in 5: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/hcl-indoor-stands.png")
	# An elevated view includes both complete corners and the indoor floor.
	indoor_camera.position = Vector3(0.0, 7.7, -length * 0.48)
	indoor_camera.look_at(Vector3(0.0, 0.0, -length * 0.22), Vector3.UP)
	for i in 5: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/hcl-indoor-corner.png")
	# Rebound helper approaches the real ball, crouches to gather it, then
	# releases a physical pass; no teleport to the user's hands.
	indoor.rebound_helper = 0
	indoor.npcs[0]["state"] = "rebound"
	indoor.npcs[0]["pos"] = Vector2(350, 0)
	indoor.player_pos = Vector2(0, 0)
	indoor.ball_pos = Vector2(365, 0)
	indoor.ball_h = 4.0
	indoor.ball_live = true
	indoor.solo_loose = true
	indoor._pick_ok = true
	indoor.floor_pickup_delay = 0.0
	indoor._update_npcs(0.016)
	assert(indoor.npcs[0]["state"] == "rebound_pickup")
	var pickup_start: Vector2 = indoor.ball_pos
	indoor._step_ball(0.2)
	assert(indoor.ball_pos == pickup_start)
	indoor._update_npcs(0.35)
	indoor.first_person.sync()
	assert(indoor.first_person.people[0].torso.position.y < 1.00)
	var helper_model = indoor.first_person.people[0]
	var ball_in_world := Vector3(indoor.ball_pos.y * indoor.first_person.SCALE, indoor.ball_h * indoor.first_person.SCALE + 0.125, -indoor.ball_pos.x * indoor.first_person.SCALE)
	for limb in helper_model.limbs:
		assert(limb["hand"].global_position.distance_to(ball_in_world) < 0.24)
		assert(absf(limb["upper"].scale.y / 0.54 - 0.34) < 0.001)
		assert(absf(limb["forearm"].scale.y / 0.54 - 0.31) < 0.001)
		assert(absf(limb["thigh"].scale.y / 0.54 - 0.43) < 0.001)
		assert(absf(limb["shin"].scale.y / 0.54 - 0.43) < 0.001)
	var helper: Node3D = indoor.first_person.people[0]
	indoor_camera.position = helper.global_position + Vector3(2.2, 1.5, 2.2)
	indoor_camera.look_at(helper.global_position + Vector3(0, 0.8, 0), Vector3.UP)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/companion-pickup.png")
	assert(not indoor.ball_recall and indoor.ball_live)
	indoor._update_npcs(0.41)
	assert(indoor.npcs[0]["state"] == "rebound_pass" and indoor.ball_recall)
	assert(indoor.ball_pos.distance_to(indoor.player_pos) > 100.0)
	indoor._process(0.2)
	assert(indoor.ball_recall and indoor.ball_pos.distance_to(indoor.player_pos) > 10.0)
	indoor._process(0.2)
	assert(not indoor.ball_recall and not indoor.solo_loose and not indoor.ball_live)
	# Stopping the helper mid-gather releases the ball for manual recovery.
	indoor.npcs[0]["state"] = "rebound_pickup"
	indoor.rebound_helper = 0
	indoor._pick_ok = false
	indoor.ball_live = true
	indoor.solo_loose = true
	indoor._stop_rebound_helper()
	assert(indoor.rebound_helper == -1 and indoor._pick_ok and indoor.ball_live and indoor.solo_loose)
	# Trick labels clear after one second without erasing a newer verdict.
	indoor._show_trick_caption("HAND SWITCH")
	assert(indoor.lbl_mid.text == "HAND SWITCH")
	await get_tree().create_timer(1.1).timeout
	assert(indoor.lbl_mid.text == "")
	indoor._show_trick_caption("SPIN MOVE")
	indoor.lbl_mid.text = "GREEN"
	await get_tree().create_timer(1.1).timeout
	assert(indoor.lbl_mid.text == "GREEN")
	indoor.queue_free()
	await get_tree().process_frame
	assert(not AudioServer.is_bus_effect_enabled(gym_bus, 0))
	for player in Sfx._gym_pool:
		assert(not player.playing)
	# The dry outdoor pool is unchanged and the bus can be reused next visit.
	Sfx._trial_dribble_i = 0
	for n in ["trial_dribble1", "trial_dribble2", "trial_dribble3"]:
		Sfx.trial_dribble(false)
		assert(Sfx._pool.back().stream == Sfx._streams[n])
	assert(Sfx._pool.back().bus == "SFX" and not AudioServer.is_bus_effect_enabled(gym_bus, 0))
	Sfx.dribble_thud(true)
	assert(AudioServer.is_bus_effect_enabled(gym_bus, 0))
	Sfx.stop_gym_echo()
	# PC keyboard bindings must work regardless of the dynamic dunk caption.
	Game.profile = Game.default_profile()
	Game.profile["last_building"] = "park"
	var pc = load("res://src/scenes/SoloCourt.tscn").instantiate()
	add_child(pc)
	await get_tree().process_frame
	pc._toggle_first_person()
	for i in 5: await get_tree().process_frame
	var forward_key := InputEventKey.new()
	forward_key.keycode = KEY_W
	forward_key.pressed = true
	pc.joystick._input(forward_key)
	assert(pc.joystick.output == Vector2.UP)
	var pc_view = pc.first_person
	assert(not pc.btn_shoot.visible and not pc.btn_crossover.visible and not pc.btn_post.visible)
	assert(pc.btn_shoot.keyboard_when_hidden and pc.btn_crossover.keyboard_when_hidden and pc.btn_post.keyboard_when_hidden)
	assert(pc_view._can_look_at(pc.btn_shoot.get_global_rect().get_center()))
	assert(not pc_view._can_look_at(pc.btn_view.get_global_rect().get_center()))
	assert(not pc_view._can_look_at(Vector2(100, 300)))
	var free_spot := Vector2(700, 250)
	assert(pc_view._can_look_at(free_spot))
	# Desktop FPS controls: mouse captured on entry, free motion looks around.
	assert(pc_view.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var old_yaw: float = pc_view.free_yaw
	var drag := InputEventMouseMotion.new()
	drag.device = 0
	drag.relative = Vector2(100, -30)
	pc_view._input(drag)
	assert(absf(pc_view.free_yaw - old_yaw) > 0.01 and pc_view.free_pitch > 0.0)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	pc_view._input(escape)
	assert(not pc_view.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	old_yaw = pc_view.free_yaw
	pc_view._input(drag)
	assert(pc_view.free_yaw == old_yaw)
	var mouse_down := InputEventMouseButton.new()
	mouse_down.device = 0
	mouse_down.button_index = MOUSE_BUTTON_LEFT
	mouse_down.pressed = true
	mouse_down.position = pc.btn_view.get_global_rect().get_center()
	pc_view._input(mouse_down)
	assert(not pc_view.mouse_captured)
	mouse_down.position = free_spot
	pc_view._input(mouse_down)
	assert(pc_view.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	pc_view._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not pc_view.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	pc_view._input(mouse_down)
	assert(pc_view.mouse_captured)
	var touch := InputEventScreenTouch.new()
	touch.device = 0
	touch.index = 5
	touch.position = free_spot
	touch.pressed = true
	pc_view._input(touch)
	assert(pc_view.look_touch == 5)
	var touch_drag := InputEventScreenDrag.new()
	touch_drag.device = 0
	touch_drag.index = 6
	touch_drag.relative = Vector2(80, 0)
	old_yaw = pc_view.free_yaw
	pc_view._input(touch_drag)
	assert(pc_view.free_yaw == old_yaw)
	touch_drag.index = 5
	pc_view._input(touch_drag)
	assert(pc_view.free_yaw != old_yaw)
	touch.pressed = false
	pc_view._input(touch)
	assert(pc_view.look_touch == -1)
	var old_position: Vector2 = pc.player_pos
	for i in 8: await get_tree().process_frame
	assert(pc.player_pos.distance_to(old_position) > 0.01)
	forward_key.pressed = false
	pc.joystick._input(forward_key)
	assert(pc.joystick.output == Vector2.ZERO)
	var post_key := InputEventKey.new()
	post_key.keycode = KEY_V
	post_key.pressed = true
	pc.btn_post._input(post_key)
	assert(pc.posting)
	post_key.pressed = false
	pc.btn_post._input(post_key)
	post_key.pressed = true
	pc.btn_post._input(post_key)
	assert(not pc.posting)
	post_key.pressed = false
	pc.btn_post._input(post_key)
	var trick_key := InputEventKey.new()
	trick_key.keycode = KEY_X
	trick_key.pressed = true
	pc.btn_crossover._input(trick_key)
	assert(pc.trick_t > 0.0)
	trick_key.pressed = false
	pc.btn_crossover._input(trick_key)
	pc.trick_t = 0.0
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	pc.btn_shoot._input(space)
	assert(pc.charging)
	space.pressed = false
	pc.btn_shoot._input(space)
	assert(not pc.charging)
	pc._toggle_first_person()
	assert(not pc_view.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	pc.queue_free()
	await get_tree().process_frame
	var dunk_pc = load("res://src/scenes/SoloCourt.tscn").instantiate()
	add_child(dunk_pc)
	await get_tree().process_frame
	dunk_pc._toggle_first_person()
	dunk_pc.player_pos = dunk_pc.RIM - Vector2(50.0, 0.0)
	for i in 3: await get_tree().process_frame
	assert(dunk_pc.btn_shoot.text == "DUNK")
	space.pressed = true
	dunk_pc.btn_shoot._input(space)
	assert(dunk_pc.dunk_phase == "rise")
	space.pressed = false
	dunk_pc.btn_shoot._input(space)
	dunk_pc.dunk_phase = "hang"
	dunk_pc.btn_shoot.text = "LET GO"
	space.pressed = true
	dunk_pc.btn_shoot._input(space)
	space.pressed = false
	dunk_pc.btn_shoot._input(space)
	assert(dunk_pc.dunk_phase == "drop")
	dunk_pc.queue_free()
	# Switching back to 2D must not remove the solo dunk action.
	var dunk_2d = load("res://src/scenes/SoloCourt.tscn").instantiate()
	add_child(dunk_2d)
	await get_tree().process_frame
	Game.profile["energy"] = 0.0
	dunk_2d.player_pos = dunk_2d.RIM - Vector2(105, 0)
	for i in 3: await get_tree().process_frame
	assert(not dunk_2d.can_dunk())
	# Simulate the mobile presentation on this desktop test runner.
	for pad in [dunk_2d.btn_shoot, dunk_2d.btn_crossover, dunk_2d.btn_post]:
		pad.visible = true
		pad.keyboard_when_hidden = false
	var dunk_touch := InputEventScreenTouch.new()
	dunk_touch.index = 7
	dunk_touch.position = dunk_2d.btn_shoot.get_global_rect().get_center()
	dunk_touch.pressed = true
	dunk_2d.btn_shoot._input(dunk_touch)
	assert(dunk_2d.dunk_phase == "" and dunk_2d.energy_warning.text == Loc.t("match.energy_low"))
	await get_tree().create_timer(0.25).timeout
	assert(dunk_2d.energy_warning.modulate.a > 0.5)
	await get_tree().create_timer(1.8).timeout
	assert(dunk_2d.energy_warning.modulate.a < 0.05)
	dunk_touch.pressed = false
	dunk_2d.btn_shoot._input(dunk_touch)
	dunk_2d.layup_left = 0.0
	Game.profile["energy"] = 100.0
	dunk_touch.pressed = true
	dunk_2d.btn_shoot._input(dunk_touch)
	assert(dunk_2d.dunk_phase == "rise")
	dunk_touch.pressed = false
	dunk_2d.btn_shoot._input(dunk_touch)
	dunk_2d.queue_free()
	await get_tree().process_frame
	# Offline teammate 1v1: render the real opponent and one authoritative ball.
	Game.profile = Game.default_profile()
	Game.profile["next_match_mode"] = "1v1"
	Game.profile["last_building"] = "park"
	SceneRouter.friendly_1v1 = true
	var duel = load("res://src/match/MatchScene.tscn").instantiate()
	add_child(duel)
	for i in 5: await get_tree().process_frame
	assert(duel.court.friendly_1v1 and duel.court.players.size() == 2)
	# This mode remains 2D; the experimental 3D toggle is unavailable.
	assert(not duel.has_method("_toggle_duel_view"))
	# 2D offline 1v1: the same button offers and starts a dunk near the rim.
	var user: BallPlayer = duel.court.user
	user.global_position = duel.court.hoop_for(user.team) - Vector2(105, 0)
	user.stamina = 0.0
	user.posting = false
	duel.court.ball.attach(user)
	assert(not user.can_dunk())
	duel._set_phase(true)
	dunk_touch.position = duel.btn_shoot.get_global_rect().get_center()
	dunk_touch.pressed = true
	duel.btn_shoot._input(dunk_touch)
	assert(not user.dunking and duel.energy_warning.text == Loc.t("match.energy_low"))
	dunk_touch.pressed = false
	duel.btn_shoot._input(dunk_touch)
	user.layup_t = 0.0
	user.jumping = false
	user.stamina = 100.0
	assert(user.can_dunk())
	dunk_touch.pressed = true
	duel.btn_shoot._input(dunk_touch)
	assert(user.dunking)
	dunk_touch.pressed = false
	duel.btn_shoot._input(dunk_touch)
	duel.queue_free()
	SceneRouter.friendly_1v1 = false
	await get_tree().process_frame
	print("FIRST PERSON PROBE OK")
	get_tree().quit()
