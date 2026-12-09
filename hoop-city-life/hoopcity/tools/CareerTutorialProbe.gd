extends Node
var fails := 0
func check(label: String, ok: bool) -> void:
	print(("OK " if ok else "FAIL ") + label)
	if not ok: fails += 1

func _ready() -> void:
	Game.profile = Game.default_profile()
	Game.profile["intro_tutorial_pending"] = true
	var tutorial = load("res://src/scenes/CareerTutorial.tscn").instantiate()
	add_child(tutorial)
	await get_tree().process_frame
	check("opening hides controls", tutorial.chapter == 0 and not tutorial.btn_shoot.visible and not tutorial.btn_crossover.visible and not tutorial.joystick.visible)
	check("ball rests on floor during welcome", tutorial.ball_live and tutorial.solo_loose and tutorial.ball_h == tutorial.BALL_R and not tutorial.joystick.visible)
	check("original court ambience layered with street", Sfx.amb != null and Sfx.amb.playing and Sfx.amb.stream == Sfx._streams.get("court_amb"))
	check("all three dribble samples loaded", Sfx._streams.has("trial_dribble1") and Sfx._streams.has("trial_dribble2") and Sfx._streams.has("trial_dribble3"))
	Sfx.dribble_thud(false)
	check("outdoor uses original dribble", Sfx._pool.back().playing and Sfx._pool.back().stream == Sfx._streams.get("bounce1"))
	Sfx.dribble_thud(true)
	check("indoor uses original dribble with gym echo", Sfx._gym_pool.back().playing and Sfx._gym_pool.back().stream == Sfx._streams.get("bounce1") and Sfx._gym_pool.back().bus == Sfx.GYM_BUS)
	check("city ambience starts without jazz", Sfx.ambient.playing and Sfx.ambient.stream == Sfx._streams.get("nyc_street") and not Sfx.music.playing)
	check("tutorial takes place outside", tutorial.outdoor and tutorial.court_art.env == "street")
	check("coach approaches the player", not tutorial.coach_arrived and not tutorial.continue_hint.visible)
	tutorial._process(3.0)
	check("coach arrives and can speak", tutorial.coach_arrived and tutorial.continue_hint.visible)
	await get_tree().create_timer(0.2).timeout
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = Vector2(700, 350)
	Input.parse_input_event(tap)
	await get_tree().process_frame
	check("city shot uses the game city", tutorial.cinematic_page == 1 and tutorial.city_camera != null and tutorial.city_layer.visible and tutorial.city_view.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	await get_tree().create_timer(0.2).timeout
	tutorial._next_cinematic()
	check("returns to coach and court", tutorial.cinematic_page == 2 and not tutorial.city_layer.visible)
	tutorial._next_cinematic()
	check("ball pickup begins before movement", tutorial.chapter == 7 and tutorial.ball_live and not tutorial.joystick.visible)
	tutorial._process(0.35)
	check("player bends toward floor", tutorial.tutorial_pickup_bend > 0.0 and tutorial.ball_live)
	tutorial._process(0.6)
	check("movement first", tutorial.chapter == 1 and tutorial.joystick.visible and not tutorial.btn_shoot.visible)
	tutorial.player_pos = tutorial.target
	tutorial._process(0.0)
	check("shooting destination shown", tutorial.chapter == 2 and not tutorial.btn_shoot.visible)
	tutorial.player_pos = tutorial.target
	tutorial._process(0.0)
	check("shoot button unlocked", tutorial.chapter == 3 and tutorial.btn_shoot.visible and not tutorial.btn_crossover.visible)
	check("dialogue is above the court", tutorial.dialogue.anchor_top == 0.0 and tutorial.dialogue.offset_top >= 0.0)
	tutorial._shoot_down()
	tutorial.charge = tutorial.ideal
	tutorial._shoot_up()
	check("shot launches before trick", tutorial.chapter == 6 and tutorial.ball_live)
	tutorial._process(2.0)
	check("trick unlocked after shot", tutorial.chapter == 4 and tutorial.btn_crossover.visible and not tutorial.ball_live)
	check("dialogue stays at top during trick", tutorial.dialogue.anchor_top == 0.0 and tutorial.dialogue.offset_bottom <= 160)
	tutorial._do_trick()
	tutorial._process(0.01)
	check("trick completes prologue", tutorial.chapter == 5)
	check("ball is on floor during farewell", tutorial.ball_live and tutorial.solo_loose and tutorial.ball_h == tutorial.BALL_R)
	check("coach speech bubble stays at top", tutorial.dialogue.anchor_top == 0.0 and tutorial.message.get_parent() == tutorial.dialogue)
	check("tap hint replaces button", tutorial.continue_hint.visible and tutorial.continue_hint.text.contains(" "))
	check("street has no indoor parquet reflection", tutorial.floor_reflection != null and not tutorial.floor_reflection.visible)
	check("default vertical shot meter", Settings.get_v("shot_meter_style", "vertical") == "vertical")
	var close_window: Dictionary = ShotSystem.shot_windows(9.0, false, 60.0)
	var deep_window: Dictionary = ShotSystem.shot_windows(25.0, false, 60.0)
	check("green target narrows with distance", deep_window["perfect"] < close_window["perfect"])
	for style in ["vertical", "arc", "horizontal"]:
		Settings.data["shot_meter_style"] = style
		tutorial.meter.visible = true
		tutorial.meter.queue_redraw()
		await get_tree().process_frame
	Settings.data["shot_meter_style"] = "vertical"
	var paths: Array = CourtStage.asphalt_cracks(Court.COURT_W, Court.COURT_H)
	check("shared asphalt cracks are stable", paths.size() > 24 and paths == CourtStage.asphalt_cracks(Court.COURT_W, Court.COURT_H))
	tutorial._ensure_first_person()
	check("outdoor 3D has one crack mesh", tutorial.first_person.viewport.find_child("OutdoorAsphaltCracks", true, false) is MeshInstance3D)
	var pedestrian = preload("res://src/city/Pedestrian.gd").new()
	pedestrian.setup(0.0, 1.0)
	pedestrian.crossing_state = 1
	pedestrian.position.y = 325.0
	var wait_pos: Vector2 = pedestrian.position
	var wait_phase: float = pedestrian.t
	for i in 30:
		pedestrian._advance(0.1, false)
	check("pedestrian remains still at red light", pedestrian.crossing_state == 1 and pedestrian.position == wait_pos and not pedestrian.is_walking and pedestrian.t == wait_phase)
	pedestrian._advance(0.1, true)
	pedestrian._advance(0.1, true)
	check("walking animation resumes after light", pedestrian.crossing_state == 2 and pedestrian.is_walking and pedestrian.t > wait_phase)
	pedestrian.crossing_state = 1
	pedestrian.position.y = 325.0
	pedestrian._crossing_step(0.1, true)
	pedestrian._crossing_step(3.0, false)
	check("pedestrian crosses both lanes", pedestrian.crossing_state == 3 and pedestrian.position.y == 580.0)
	var far_start: float = pedestrian.position.x
	pedestrian._crossing_step(1.0, false)
	check("pedestrian walks on far sidewalk instead of disappearing", pedestrian.crossing_state == 3 and pedestrian.position.x > far_start and pedestrian.position.y == 580.0)
	pedestrian._crossing_step(30.0, false)
	check("pedestrian reaches next crossing", pedestrian.crossing_state == 5 and pedestrian.position.x == 900.0)
	var far_wait_pos: Vector2 = pedestrian.position
	var far_wait_phase: float = pedestrian.t
	pedestrian._advance(1.0, false)
	check("far-side pedestrian also waits motionless", pedestrian.crossing_state == 5 and pedestrian.position == far_wait_pos and not pedestrian.is_walking and pedestrian.t == far_wait_phase)
	pedestrian._crossing_step(0.1, true)
	pedestrian._crossing_step(3.0, false)
	check("pedestrian returns to sidewalk", pedestrian.crossing_state == 0 and pedestrian.position.y == 310.0)
	pedestrian.free()
	check("2D is the default on new settings", not bool(Settings.get_v("court_default_3d", false)))
	var solo = load("res://src/scenes/SoloCourt.tscn").instantiate()
	Settings.data["court_default_3d"] = true
	Game.profile["last_building"] = "park"
	add_child(solo)
	await get_tree().process_frame
	check("normal court defaults to 3D", solo.first_person_on and solo.first_person.visible)
	solo._toggle_first_person()
	check("2D remains available", not solo.first_person_on and solo.court_art.visible)
	solo.queue_free()
	var builder = preload("res://src/ui/AttributeBuilder.gd").new()
	add_child(builder)
	Game.profile = Game.default_profile()
	Game.ensure_attribute_builder()
	Game.profile["attr_points"] = 50
	builder.build(2, false)
	check("creator shows ten-segment controls", builder.segments.size() == Game.ATTRS.size() and builder.sliders.is_empty())
	var base: int = Game.attr("close")
	builder._change("close", 1)
	check("segment controls spend real attribute points", Game.attr("close") > base and int(Game.profile["attr_points"]) < 50)
	Game.profile["beard_style"] = 2
	Game.profile["eye_color"] = 2
	var appearance: Dictionary = Avatar.colours(true)
	check("face choices reach in-game avatar", appearance["beard_style"] == 2 and appearance["eye_color"] == 2)
	var face = preload("res://src/ui/FacePreview.gd").new()
	add_child(face)
	face.size = Vector2(330, 300)
	await get_tree().process_frame
	face.play_change_effect()
	check("face selection has feedback", face.change_glow > 0.0)
	face.queue_free()
	var original_lang: String = Loc.lang
	Loc.lang = "en"
	check("English attribute labels", Game.attribute_label("dunk") == "Dunk")
	var creator = load("res://src/scenes/CharacterCreator.tscn").instantiate()
	add_child(creator)
	await get_tree().process_frame
	check("hand remains available", creator.root.find_child("HandBtn", true, false) != null)
	creator._edit_face()
	await get_tree().process_frame
	var zoom = creator.find_child("FacePreview", true, false)
	check("creator opens the zoomed face editor", zoom != null)
	var face_options: Node = creator.find_child("FaceOptions", true, false)
	check("face editor shows all seven option rows", face_options != null and face_options.get_child_count() == 7)
	if face_options != null and face_options.get_child_count() > 0:
		var first_row: Node = face_options.get_child(0)
		check("first option has buttons and a label", first_row.get_child_count() == 3 and (first_row.get_child(1) as Label).text.contains("Skin tone"))
		if first_row.get_child_count() == 3:
			var before_skin: int = int(Game.profile["skin"])
			(first_row.get_child(2) as Button).pressed.emit()
			check("face option changes profile", int(Game.profile["skin"]) == (before_skin + 1) % 5)
			check("face option is on screen", (first_row.get_child(2) as Control).get_global_rect().end.x <= creator.get_viewport_rect().size.x)
	builder._sync()
	check("English builder points label", builder.summary.text.begins_with("POINTS AVAILABLE"))
	creator.queue_free()
	builder.queue_free()
	Loc.lang = original_lang
	var city_script = preload("res://src/city/CityScene.gd")
	check("city camera restores building framing", city_script.CITY_ZOOM == Vector2(0.88, 0.88) and city_script.city_camera_target(Vector2(300, 250)) == Vector2(300, 40))
	print("CAREER TUTORIAL OK=", fails == 0)
	get_tree().quit(0 if fails == 0 else 1)
