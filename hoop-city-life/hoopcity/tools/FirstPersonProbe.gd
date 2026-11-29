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
	get_viewport().get_texture().get_image().save_png("/tmp/first-person-preview.png")
	scene.ball_live = true
	scene.ball_pos = Vector2(500, 25)
	scene.ball_h = 110.0
	scene.first_person.sync()
	assert(scene.first_person.ball.visible and not scene.first_person.hand_ball.visible)
	assert(absf(scene.first_person.ball.position.x - 0.4) < 0.01)
	scene._toggle_first_person()
	assert(not scene.first_person_on and not scene.first_person.visible)
	assert(scene.first_person.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	print("FIRST PERSON PROBE OK")
	get_tree().quit()
