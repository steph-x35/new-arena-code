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
