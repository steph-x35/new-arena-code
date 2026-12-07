extends "res://src/scenes/SoloCourt.gd"
## An isolated, skippable prologue: the actual solo-court controls, without
## affecting the player's career stats, inventory, clock, or practice equipment.
var chapter := 0 # 0 cinematic, 1 move, 2 reach shooting spot, 3 shoot, 4 trick, 5 outro
var cinematic_page := 0
var target := Vector2(80, 120)
var message: Label
var next_button: Button
var skip_button: Button
var top_bar: ColorRect
var bottom_bar: ColorRect
var tutorial_root: Control
var original_building := "park"
var cinematic_camera: Tween
var tutorial_done := false
var shot_pause := 0.0

func _ready() -> void:
	original_building = String(Game.profile.get("last_building", "park"))
	Game.profile["last_building"] = "court"
	pregame_warmup = true
	super._ready()
	Game.profile["last_building"] = original_building
	npcs.clear()
	player_pos = Vector2(-200, 120)
	var hud: Control = hud_layer.get_child(0)
	for node in hud.get_children():
		if node is Control and node != joystick.get_parent():
			node.visible = false
	joystick.visible = false
	joystick.set_process_input(false)
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	tutorial_root = Control.new()
	tutorial_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorial_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tutorial_root)
	top_bar = ColorRect.new()
	top_bar.color = Color(0.02, 0.025, 0.04, 0.93)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 83
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_root.add_child(top_bar)
	bottom_bar = ColorRect.new()
	bottom_bar.color = Color(0.02, 0.025, 0.04, 0.90)
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_top = -118
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_root.add_child(bottom_bar)
	message = Label.new()
	message.set_anchors_preset(Control.PRESET_TOP_WIDE)
	message.offset_left = 120
	message.offset_right = -200
	message.offset_top = 14
	message.offset_bottom = 78
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", 23)
	tutorial_root.add_child(message)
	next_button = Button.new()
	next_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	next_button.position = Vector2(-220, -90)
	next_button.size = Vector2(195, 58)
	next_button.pressed.connect(_next_cinematic)
	tutorial_root.add_child(next_button)
	skip_button = Button.new()
	skip_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip_button.position = Vector2(-170, 18)
	skip_button.size = Vector2(150, 48)
	skip_button.text = _tr("SKIP", "SALTA")
	skip_button.pressed.connect(_finish_tutorial)
	tutorial_root.add_child(skip_button)
	top_bar.modulate.a = 0.0
	bottom_bar.modulate.a = 0.0
	message.modulate.a = 0.0
	var fade := create_tween().set_parallel(true)
	fade.tween_property(top_bar, "modulate:a", 1.0, 0.8)
	fade.tween_property(bottom_bar, "modulate:a", 1.0, 0.8)
	fade.tween_property(message, "modulate:a", 1.0, 1.1)
	_show_cinematic()

func _tr(en: String, it: String) -> String:
	return it if Loc.lang == "it" else en

func _show_cinematic() -> void:
	# Slow camera moves give each line its own shot before control is handed over.
	if cinematic_camera != null and cinematic_camera.is_valid():
		cinematic_camera.kill()
	cinematic_camera = create_tween().set_parallel(true)
	var camera: Camera2D = $Camera2D
	var focus: Vector2 = _screen(player_pos if cinematic_page == 0 or chapter == 5 else RIM)
	cinematic_camera.tween_property(camera, "position", focus + Vector2(0, -55), 2.0).set_trans(Tween.TRANS_SINE)
	cinematic_camera.tween_property(camera, "zoom", Vector2.ONE * 1.22, 2.0).set_trans(Tween.TRANS_SINE)
	next_button.text = _tr("CONTINUE", "CONTINUA")
	if chapter == 5:
		message.text = _tr("Your story starts here. The city is waiting.", "La tua storia comincia qui. La città ti aspetta.")
		next_button.text = _tr("ENTER THE CITY", "ENTRA IN CITTÀ")
	elif cinematic_page == 0:
		message.text = _tr("Every career begins somewhere. Tonight, the court is yours.", "Ogni carriera comincia da qualche parte. Stanotte il campo è tuo.")
	else:
		message.text = _tr("One player. One ball. A whole city ahead of you.", "Un giocatore. Un pallone. Un'intera città davanti a te.")

func _next_cinematic() -> void:
	if chapter == 5:
		_finish_tutorial()
	elif cinematic_page == 0:
		cinematic_page = 1
		_show_cinematic()
	else:
		chapter = 1
		if cinematic_camera != null and cinematic_camera.is_valid():
			cinematic_camera.kill()
		next_button.visible = false
		bottom_bar.visible = false
		joystick.visible = true
		joystick.set_process_input(true)
		message.text = _tr("MOVE · Use the left joystick or WASD / arrows. Reach the glowing circle.", "MOVIMENTO · Usa il joystick a sinistra o WASD / frecce. Raggiungi il cerchio luminoso.")

func _process(delta: float) -> void:
	if chapter == 0 or chapter == 5:
		queue_redraw()
		return
	super._process(delta)
	if chapter == 1 and player_pos.distance_to(target) < 42.0:
		chapter = 2
		target = Vector2(370, 40)
		message.text = _tr("Good! Now reach the shooting spot.", "Ottimo! Ora raggiungi il punto di tiro.")
	elif chapter == 2 and player_pos.distance_to(target) < 42.0:
		chapter = 3
		btn_shoot.visible = true
		lbl_mid.visible = true
		message.text = _tr("SHOOT · Hold SPACE or SHOOT and release in the green for perfect timing.", "TIRO · Tieni premuto TIRA o SPAZIO e rilascia sul verde: è un rilascio perfetto.")
	elif chapter == 6:
		shot_pause -= delta
		if shot_pause <= 0.0:
			chapter = 4
			ball_live = false
			solo_loose = false
			ball_recall = false
			shot_anim = 0.0
			btn_crossover.visible = true
			message.text = _tr("TRICK · Tap TRICK or X. Try moving the joystick to change the move.", "TRICK · Premi TRICK o X. Muovi il joystick per cambiare mossa.")
	elif chapter == 4 and trick_t > 0.0:
		chapter = 5
		btn_crossover.visible = false
		btn_shoot.visible = false
		joystick.visible = false
		joystick.set_process_input(false)
		bottom_bar.visible = true
		next_button.visible = true
		_show_cinematic()
	queue_redraw()

func _shoot_down() -> void:
	if chapter == 3:
		super._shoot_down()

func _shoot_up() -> void:
	if chapter != 3:
		return
	var before := attempts
	super._shoot_up()
	if attempts > before:
		chapter = 6
		shot_pause = 1.8
		btn_shoot.visible = false
		message.text = _tr("Watch the flight. Green means perfect timing!", "Guarda la parabola. Verde significa rilascio perfetto!")

func _do_trick() -> void:
	if chapter == 4:
		super._do_trick()

func _input(event: InputEvent) -> void:
	# No double-tap spin or extra actions until their tutorial step.
	pass

func _leave() -> void:
	_finish_tutorial()

func _finish_tutorial() -> void:
	if tutorial_done:
		return
	tutorial_done = true
	Game.profile["intro_tutorial_pending"] = false
	SaveSystem.save_game()
	SceneRouter.goto("res://src/scenes/CityScene.tscn")

func _draw() -> void:
	super._draw()
	if chapter == 1 or chapter == 2:
		var p := _screen(target)
		draw_set_transform(p, 0, Vector2(1, 0.5))
		draw_circle(Vector2.ZERO, 36, Color(1.0, 0.7, 0.2, 0.18))
		draw_arc(Vector2.ZERO, 36, 0, TAU, 48, Color(1.0, 0.83, 0.35, 0.9), 4.0)
		draw_set_transform(Vector2.ZERO)
