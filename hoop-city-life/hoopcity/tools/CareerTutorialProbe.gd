extends Node
var fails := 0
func check(label: String, ok: bool) -> void:
	print(("OK " if ok else "FAIL ") + label)
	if not ok: fails += 1

func snapshot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.resize(320, 180)
	var encoded := Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.34))
	for offset in range(0, encoded.length(), 2800):
		print("::notice::HCL_SHOT_" + label + "_" + str(offset) + " " + encoded.substr(offset, 2800))

func _ready() -> void:
	Game.profile = Game.default_profile()
	Game.profile["intro_tutorial_pending"] = true
	var tutorial = load("res://src/scenes/CareerTutorial.tscn").instantiate()
	add_child(tutorial)
	await get_tree().process_frame
	check("opening hides controls", tutorial.chapter == 0 and not tutorial.btn_shoot.visible and not tutorial.btn_crossover.visible and not tutorial.joystick.visible)
	check("tutorial takes place outside", tutorial.outdoor and tutorial.court_art.env == "street")
	check("coach approaches the player", not tutorial.coach_arrived and tutorial.next_button.disabled)
	tutorial._process(3.0)
	check("coach arrives and can speak", tutorial.coach_arrived and not tutorial.next_button.disabled)
	await get_tree().create_timer(0.8).timeout
	await snapshot("COURT")
	tutorial._next_cinematic()
	check("city shot uses the game city", tutorial.cinematic_page == 1 and tutorial.city_camera != null and tutorial.city_layer.visible and tutorial.city_view.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	await get_tree().create_timer(0.8).timeout
	await snapshot("CITY")
	tutorial._next_cinematic()
	check("returns to coach and court", tutorial.cinematic_page == 2 and not tutorial.city_layer.visible)
	tutorial._next_cinematic()
	check("movement first", tutorial.chapter == 1 and tutorial.joystick.visible and not tutorial.btn_shoot.visible)
	tutorial.player_pos = tutorial.target
	tutorial._process(0.0)
	check("shooting destination shown", tutorial.chapter == 2 and not tutorial.btn_shoot.visible)
	tutorial.player_pos = tutorial.target
	tutorial._process(0.0)
	check("shoot button unlocked", tutorial.chapter == 3 and tutorial.btn_shoot.visible and not tutorial.btn_crossover.visible)
	tutorial._shoot_down()
	tutorial.charge = tutorial.ideal
	tutorial._shoot_up()
	check("shot launches before trick", tutorial.chapter == 6 and tutorial.ball_live)
	tutorial._process(2.0)
	check("trick unlocked after shot", tutorial.chapter == 4 and tutorial.btn_crossover.visible and not tutorial.ball_live)
	tutorial._do_trick()
	tutorial._process(0.01)
	check("trick completes prologue", tutorial.chapter == 5)
	check("coach speech bubble stays at bottom", tutorial.dialogue.anchor_top == 1.0 and tutorial.message.get_parent() == tutorial.dialogue)
	check("street has no indoor parquet reflection", tutorial.floor_reflection != null and not tutorial.floor_reflection.visible)
	print("CAREER TUTORIAL OK=", fails == 0)
	get_tree().quit(0 if fails == 0 else 1)
