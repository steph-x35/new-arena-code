extends "res://src/scenes/SoloCourt.gd"
## Private, skippable career prologue using the real outdoor court and controls.
var chapter := 0 # cinematic, move, shooting spot, shoot, trick, outro, flight
var cinematic_page := 0
var target := Vector2(80, 120)
var message: Label
var continue_hint: Label
var hint_time := 0.0
var last_advance_ms := -1000
var skip_button: Button
var dialogue: Panel
var tutorial_root: Control
var cinematic_camera: Tween
var city_camera: Camera2D
var city_view: SubViewport
var city_layer: CanvasLayer
var city_flat: Node2D
var city_tween: Tween
var tutorial_done := false
var shot_pause := 0.0
var pickup_time := 0.0
var pickup_origin := Vector2.ZERO
var coach_pos := Vector2(-610, 120)
var coach_step := 0.0
var coach_arrived := false
var coach_look := {}

func _ready() -> void:
	pregame_warmup = true # no career rewards, timers or practice equipment
	tutorial_outdoor = true
	super._ready()
	npcs.clear()
	player_pos = Vector2(-200, 120)
	# During the conversation the actual ball rests on the floor beside the player.
	ball_pos = player_pos + Vector2(27, 0)
	ball_h = BALL_R
	ball_live = true
	solo_loose = true
	_pick_ok = false
	coach_look = Avatar.colours(false, Color(0.18, 0.38, 0.48))
	coach_look["skin"] = Color(0.62, 0.42, 0.29)
	coach_look["hair"] = Color(0.20, 0.18, 0.16)
	coach_look["hst"] = 2
	coach_look["shorts"] = Color(0.15, 0.22, 0.27)
	var hud: Control = hud_layer.get_child(0)
	for node in hud.get_children():
		if node is Control and node != joystick.get_parent():
			node.visible = false
	joystick.visible = false
	joystick.set_process_input(false)
	_build_city_shot()
	_build_dialogue()
	_show_cinematic()

func _tr(en: String, it: String) -> String:
	return it if Loc.lang == "it" else en

func _build_city_shot() -> void:
	# A real view of the game's CityVisual and its actual career buildings,
	# not a still of an unrelated skyline. Isolated so it cannot run city logic.
	city_layer = CanvasLayer.new()
	city_layer.layer = 35
	add_child(city_layer)
	if OS.has_feature("iphone_beta"):
		# Draw the same city directly on a canvas layer instead of allocating
		# an extra WebGL render target on iOS.
		city_flat = preload("res://src/city/CityVisual.gd").new()
		city_flat.set("buildings", preload("res://src/city/CityScene.gd").BUILDINGS)
		city_flat.scale = Vector2.ONE * 0.9
		city_layer.add_child(city_flat)
		city_layer.visible = false
		return
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	city_layer.add_child(container)
	city_view = SubViewport.new()
	city_view.size = Vector2i(get_viewport_rect().size)
	city_view.world_2d = World2D.new()
	city_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	container.add_child(city_view)
	var city = preload("res://src/city/CityVisual.gd").new()
	city.buildings = preload("res://src/city/CityScene.gd").BUILDINGS
	city_view.add_child(city)
	city_camera = Camera2D.new()
	city_camera.position = Vector2(-500, 0)
	city_camera.zoom = Vector2(0.9, 0.9)
	city_view.add_child(city_camera)
	city_camera.make_current()
	city_layer.visible = false

func _build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	tutorial_root = Control.new()
	tutorial_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorial_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tutorial_root)
	dialogue = Panel.new()
	dialogue.set_anchors_preset(Control.PRESET_CENTER_TOP)
	dialogue.offset_left = -345
	dialogue.offset_right = 345
	dialogue.offset_top = 14
	dialogue.offset_bottom = 152
	dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bubble := StyleBoxFlat.new()
	bubble.bg_color = Color(0.98, 0.95, 0.87, 0.97)
	bubble.border_color = Color(0.25, 0.18, 0.14)
	bubble.set_border_width_all(4)
	bubble.set_corner_radius_all(24)
	bubble.shadow_color = Color(0.05, 0.05, 0.07, 0.35)
	bubble.shadow_size = 6
	bubble.shadow_offset = Vector2(0, 4)
	dialogue.add_theme_stylebox_override("panel", bubble)
	tutorial_root.add_child(dialogue)
	var portrait = preload("res://src/ui/CoachPortrait.gd").new()
	portrait.position = Vector2(17, 17)
	portrait.size = Vector2(90, 95)
	dialogue.add_child(portrait)
	var name_label := Label.new()
	name_label.text = "COACH"
	name_label.position = Vector2(122, 12)
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", Color(0.65, 0.28, 0.17))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.add_child(name_label)
	message = Label.new()
	message.position = Vector2(122, 37)
	message.size = Vector2(535, 67)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 20)
	message.add_theme_color_override("font_color", Color(0.16, 0.14, 0.14))
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.add_child(message)
	continue_hint = Label.new()
	continue_hint.position = Vector2(400, 109)
	continue_hint.size = Vector2(250, 22)
	continue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	continue_hint.add_theme_font_size_override("font_size", 13)
	continue_hint.add_theme_color_override("font_color", Color(0.43, 0.32, 0.27))
	continue_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.add_child(continue_hint)
	skip_button = Button.new()
	skip_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip_button.position = Vector2(-170, 18)
	skip_button.size = Vector2(150, 48)
	skip_button.text = _tr("SKIP", "SALTA")
	skip_button.pressed.connect(_finish_tutorial)
	tutorial_root.add_child(skip_button)
	dialogue.modulate.a = 0.0
	create_tween().tween_property(dialogue, "modulate:a", 1.0, 0.7)

func _show_city(show: bool) -> void:
	city_layer.visible = show
	if city_flat != null:
		if city_tween != null and city_tween.is_valid(): city_tween.kill()
		if show:
			city_flat.position = get_viewport_rect().size * 0.5 + Vector2(450, 0)
			city_tween = create_tween()
			city_tween.tween_property(city_flat, "position:x", get_viewport_rect().size.x * 0.5 - 558.0, 9.0).set_trans(Tween.TRANS_SINE)
		return
	city_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show else SubViewport.UPDATE_DISABLED
	if city_tween != null and city_tween.is_valid(): city_tween.kill()
	if show:
		city_camera.position = Vector2(-500, 0)
		city_tween = create_tween()
		city_tween.tween_property(city_camera, "position:x", 620.0, 9.0).set_trans(Tween.TRANS_SINE)

func _show_cinematic() -> void:
	if cinematic_camera != null and cinematic_camera.is_valid(): cinematic_camera.kill()
	cinematic_camera = create_tween().set_parallel(true)
	var camera: Camera2D = $Camera2D
	var focus: Vector2 = _screen((Vector2(-275, 120) + player_pos) * 0.5 if chapter == 0 else player_pos)
	cinematic_camera.tween_property(camera, "position", focus + Vector2(0, -60), 2.0).set_trans(Tween.TRANS_SINE)
	cinematic_camera.tween_property(camera, "zoom", Vector2.ONE * 1.48, 2.0).set_trans(Tween.TRANS_SINE)
	continue_hint.text = _tr("Tap anywhere to continue", "Tocca ovunque per continuare")
	continue_hint.visible = chapter == 5 or coach_arrived
	hint_time = 0.0
	message.size.x = 535
	_show_city(chapter == 0 and cinematic_page == 1)
	if chapter == 5:
		message.text = _tr("Nice work! Your story starts here. The city is waiting.", "Bel lavoro! La tua storia comincia qui. La città ti aspetta.")
	elif cinematic_page == 0:
		message.text = _tr("Hey, hello! Welcome to Hoop City Life. This is your new court.", "Ehi, ciao! Benvenuto in Hoop City Life. Questo è il tuo nuovo campetto.")
	elif cinematic_page == 1:
		message.text = _tr("Beyond this court, the whole city is yours to explore.", "Oltre questo campo c'è una città intera da esplorare.")
	else:
		message.text = _tr("Let's start with the basics. I'll be right here with you.", "Cominciamo dalle basi. Resto qui con te.")

func _next_cinematic() -> void:
	if chapter == 5:
		_finish_tutorial()
	elif cinematic_page < 2:
		cinematic_page += 1
		_show_cinematic()
	else:
		_show_city(false)
		chapter = 7
		pickup_time = 0.0
		pickup_origin = ball_pos
		if cinematic_camera != null and cinematic_camera.is_valid(): cinematic_camera.kill()
		continue_hint.visible = false
		message.size.x = 535
		message.text = _tr("Pick up the ball. Let's get moving!", "Raccogliamo la palla, poi iniziamo a muoverci!")

func _process(delta: float) -> void:
	if continue_hint.visible:
		hint_time += delta
		continue_hint.visible_characters = mini(continue_hint.text.length(), int(hint_time * 32.0))
		continue_hint.modulate.a = 0.72 + 0.28 * sin(hint_time * 2.2)
	if chapter == 0:
		if not coach_arrived:
			coach_pos = coach_pos.move_toward(Vector2(-275, 120), 130.0 * delta)
			coach_step += delta * 7.0
			coach_arrived = coach_pos.distance_to(Vector2(-275, 120)) < 1.0
			continue_hint.visible = coach_arrived
		queue_redraw()
		return
	if chapter == 5:
		queue_redraw()
		return
	if chapter == 7:
		pickup_time += delta
		var bend: float = clampf(pickup_time / 0.35, 0.0, 1.0)
		var lift: float = smoothstep(0.0, 1.0, clampf((pickup_time - 0.28) / 0.52, 0.0, 1.0))
		tutorial_pickup_bend = bend * (1.0 - lift)
		ball_pos = pickup_origin.lerp(player_pos + Vector2(20 * (-1.0 if hand_left else 1.0), 0), lift)
		ball_h = lerpf(BALL_R, 46.0, lift)
		if pickup_time >= 0.85:
			ball_live = false
			solo_loose = false
			tutorial_pickup_bend = 0.0
			chapter = 1
			joystick.visible = true
			joystick.set_process_input(true)
			message.text = _tr("Use the left joystick or WASD / arrows. Reach the glowing circle!", "Usa il joystick a sinistra o WASD / frecce. Raggiungi il cerchio luminoso!")
		queue_redraw()
		return
	super._process(delta)
	if chapter == 1 and player_pos.distance_to(target) < 42.0:
		chapter = 2
		target = Vector2(370, 40)
		message.text = _tr("Great footwork! Now head to the shooting spot.", "Ottimo movimento! Ora raggiungi il punto di tiro.")
	elif chapter == 2 and player_pos.distance_to(target) < 42.0:
		chapter = 3
		btn_shoot.visible = true
		lbl_mid.visible = true
		message.text = _tr("Hold SHOOT or SPACE, then release in the green for perfect timing!", "Tieni premuto TIRA o SPAZIO e rilascia sul verde: è un rilascio perfetto!")
	elif chapter == 6:
		shot_pause -= delta
		if shot_pause <= 0.0:
			chapter = 4
			ball_live = false
			solo_loose = false
			ball_recall = false
			shot_anim = 0.0
			btn_crossover.visible = true
			message.text = _tr("Now tap TRICK or X. Move the joystick to change the move!", "Ora premi TRICK o X. Muovi il joystick per cambiare mossa!")
	elif chapter == 4 and trick_t > 0.0:
		chapter = 5
		# Talking to the coach again: the ball rests on the floor, not in hand.
		ball_pos = player_pos + Vector2(27, 0)
		ball_h = BALL_R
		ball_live = true
		solo_loose = true
		trick_t = 0.0
		btn_crossover.visible = false
		btn_shoot.visible = false
		joystick.visible = false
		joystick.set_process_input(false)
		continue_hint.visible = true
		_show_cinematic()
	queue_redraw()

func _shoot_down() -> void:
	if chapter == 3: super._shoot_down()

func _shoot_up() -> void:
	if chapter != 3: return
	var before := attempts
	super._shoot_up()
	if attempts > before:
		chapter = 6
		shot_pause = 1.8
		btn_shoot.visible = false
		message.text = _tr("Watch the flight. Green means perfect timing!", "Guarda la parabola. Verde significa rilascio perfetto!")

func _do_trick() -> void:
	if chapter == 4: super._do_trick()

func _input(event: InputEvent) -> void:
	# Input must be captured BEFORE the underlying full-screen HUD Controls;
	# _unhandled_input never receives touches consumed by those controls.
	if not ((chapter == 0 and coach_arrived) or chapter == 5):
		return
	var tapped: bool = event is InputEventScreenTouch and event.pressed
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		tapped = true
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_SPACE]:
		tapped = true
	if not tapped:
		return
	# Skip remains an ordinary button and must receive its own GUI event.
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and skip_button.get_global_rect().has_point(event.position):
		return
	get_viewport().set_input_as_handled()
	var now := Time.get_ticks_msec()
	if now - last_advance_ms < 180:
		return # Ignore emulated mouse/touch duplicate.
	last_advance_ms = now
	_next_cinematic()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		super._unhandled_input(event)

func _leave() -> void:
	_finish_tutorial()

func _finish_tutorial() -> void:
	if tutorial_done: return
	tutorial_done = true
	Game.profile["intro_tutorial_pending"] = false
	SaveSystem.save_game()
	SceneRouter.goto("res://src/scenes/CityScene.tscn")

func _draw() -> void:
	super._draw()
	if not coach_look.is_empty():
		var coach_screen := _screen(coach_pos)
		Avatar.draw_ground_shadow(self, coach_screen, 64.0, 0.0, 1.0, 0.30)
		Avatar.draw_body(self, coach_screen, 64.0, 1.0, Avatar.pose(Avatar.RUN if not coach_arrived else Avatar.IDLE, coach_step), coach_look, false, false, false)
	if chapter == 1 or chapter == 2:
		var point := _screen(target)
		draw_set_transform(point, 0, Vector2(1, 0.5))
		draw_circle(Vector2.ZERO, 36, Color(1.0, 0.7, 0.2, 0.18))
		draw_arc(Vector2.ZERO, 36, 0, TAU, 48, Color(1.0, 0.83, 0.35, 0.9), 4.0)
		draw_set_transform(Vector2.ZERO)
