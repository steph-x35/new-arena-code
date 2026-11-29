extends Node2D

func _ready() -> void:
	Game.profile = Game.default_profile()
	Game.profile["last_building"] = "park"
	var scene = load("res://src/scenes/SoloCourt.tscn").instantiate()
	add_child(scene)
	await get_tree().process_frame
	assert(scene.first_person == null)
	scene._toggle_first_person()
	for i in 30:
		await get_tree().process_frame
	assert(scene.first_person_on and scene.first_person.visible)
	assert(scene.first_person.camera.current)
	assert(scene.first_person.hand_ball.visible)
	# Sample the bounce on the same 0.42-second clock as the dribble thud.
	scene.set_process(false)
	scene._drib_t = 0.42
	scene.first_person.sync()
	var low: float = scene.first_person.hand_ball.position.y
	scene._drib_t = 0.21
	scene.first_person.sync()
	var high: float = scene.first_person.hand_ball.position.y
	assert(high - low > 0.7)
	assert(scene.first_person.hand_ball.position.z > -1.5)
	assert(scene._first_person_target() == scene.RIM)
	assert(scene.first_person.arms.size() == 2)
	assert(scene.first_person.arms[0]["forearm"].position.length() > 0.1)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/first-person-preview.png")
	# Exercise the actual touch actions and the first-person shot pose over time.
	scene._shoot_down()
	assert(scene.charging)
	scene.charge = 0.20
	scene.first_person.sync()
	var pocket: Vector3 = scene.first_person.hand_ball.position
	scene.charge = scene.ideal
	scene.first_person.sync()
	var loaded: Vector3 = scene.first_person.hand_ball.position
	assert(loaded.y > pocket.y + 0.2)
	assert(scene.first_person.hand_ball.visible)
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/shot-load.png")
	scene._shoot_up()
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
	scene.shot_anim = 0.0
	scene.ball_live = false
	scene.solo_loose = false
	scene.first_person.sync()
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
	# The visual camera actually travels toward the rim and rises in a dunk.
	scene.dunk_phase = "rise"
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
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/first-person-dunk.png")
	scene.dunk_phase = "hang"
	scene.dunk_ball_t = 0.15
	scene.first_person.sync()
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
	scene._toggle_first_person()
	assert(not scene.first_person_on and not scene.first_person.visible)
	assert(scene.first_person.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	print("FIRST PERSON PROBE OK")
	get_tree().quit()
