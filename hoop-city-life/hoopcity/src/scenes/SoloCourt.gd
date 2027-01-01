extends Node2D
## The outdoor court, alone. No clock, no opponent: walk the FULL court and
## shoot at the right-hand hoop. The floor, the lines, the hoops and the ball
## all live in ONE honest rectangle -- the same court-space the scrimmage uses
## (Court.COURT_W x COURT_H), drawn through the match's own CourtVisual with
## the same CourtStage.m_project tilt. No invisible trapezoid, no shrinking
## player: the character keeps a constant size anywhere on the floor, and the
## movement boundary IS the court's own painted rectangle.

const SPOT_XP := 6
## The hoop you shoot at, in court space: the right-hand rim.
const RIM := Vector2(Court.COURT_W * 0.5 - Court.FIBA_HOOP_INSET, 0.0)
const LEFT_RIM := Vector2(-Court.COURT_W * 0.5 + Court.FIBA_HOOP_INSET, 0.0)
const RIM_HEIGHT := Court.RIM_HEIGHT
const RIM_HALF := 42.0
const GRAV := 1800.0
const BALL_R := Court.BALL_R
const DUNK_FT := 6.0   # si parte dalla semicirconferenza sotto canestro
const CAM_ZOOM := 1.04

var floor_reflection: Node2D
var joystick: VirtualJoystick
var player_pos := Vector2(280.0, 0.0)      # court space, ~26 ft out
var facing := 1.0
var posting := false          # POST UP: spalle al canestro, come in partita
var euro_t := 0.0             # EUROSTEP: 1 tempo laterale, 2 verso il ferro, poi finish
var euro_side := Vector2.ZERO
var euro_finish := false
var fade_pending := false     # FADEAWAY: levetta indietro mentre carichi il tiro
var fade_t := 0.0
var fade_dir := Vector2.ZERO
var _family_tag := ""        # FADEAWAY / HOOK: etichetta della famiglia sul risultato
var dribble_t := 0.0

# shot state
var charging := false
var charge := 0.0
var pump_t := 0.0              # quick-tap pump fake: rise and settle, no shot
var _sq_t := 0.0               # squeak cooldown
var _prev_mv := Vector2.ZERO
var _drib_t := 0.0             # dribble thud cadence
var ideal := 0.55
var shot_anim := 0.0
var layup_left := 0.0
var layup_bank := false
var layup_shot := false
var fp_layup_tracking := false
var fp_layup_track_time := 0.0
var rim_contact_cooldown := 0.0
var shot_made := false
var net_wobble := 0.0
var net_t := 0.0
var ball_from := Vector2.ZERO
var ball_to := Vector2.ZERO

# dunk state: rise to the rim, throw it down, HANG until the button is released
var dunk_anim := 0.0        # progress within the current phase
var dust_t := 0.0           # nuvolette all'atterraggio
var dust_big := false       # atterraggio da slam
var dunk_phase := ""        # "" | "rise" | "hang" | "drop"
var dunk_timed := ""        # "" | "perfect" | "early" | "late" (v2.49.0)
var hang_swing_t := 0.0    # tempo appeso: oscilla dx/sx come un pendolo
var hang_cam := 0.0        # 0..1: zoom della camera della schiacciata (v2.40.2)
var hang_lift_now := 0.0   # lift reale dell'hang (il corpo e' piu' basso del rise)
var dunk_style := ""        # DunkStyle: windmill / spin360 / tomahawk ...
var dunk_rise_t := 0.70     # seconds of the rise, from DunkStyle (per style)
var dunk_ball_t := 0.0      # time since the throw-down, drives the ball drop
var want_hang := false

## Real ball physics in court space + a height axis, exactly like a match.
var ball_pos := Vector2.ZERO
var ball_vel := Vector2.ZERO
var ball_h := 0.0
var ball_vh := 0.0
var ball_live := false
var ball_spin := 0.0
var ball_settled := 0.0
var ball_ghost_rim := false
var through_rim := false
var net_entry_speed := 0.0
var net_reaction_left := 0.0
var npc_net_reaction_left := 0.0
var scored_this_shot := false
var ball_rattled := false       # ferro gia' suonato su questo tiro
var prev_pos := Vector2.ZERO
var prev_h := 0.0

# RIMBALZO VIVO: dopo OGNI tiro (canestro compreso) la palla cade o
# rimbalza in un punto del campo e RESTA LI ad aspettare: e' il giocatore
# che se la deve andare a prendere. TOTALE LIBERTA': nessuna regola, si
# riprende e si ritira da dove si vuole. (Fuori dalla Sfida Meta Campo,
# che resta com'e'.)
var solo_loose := false
var _pick_ok := false
var first_floor_contact := false
var floor_pickup_delay := 0.0
var dunk_physical_ball := false
var _shot_ms := 0
var ball_recall := false
var _recall_t := 0.0
var _recall_from := Vector2.ZERO
var _recall_h := 0.0

# session
const SESSION_SECONDS := 120.0
const RESET_DELAY := 2.0
var session_left := SESSION_SECONDS
var session_over := false
var reset_timer := -1.0
var session_score := 0
var makes := 0
var attempts := 0
var streak := 0
var best_streak := 0
var hot := false               # HEAT CHECK: 3 canestri di fila

# ── HALF-COURT GREEN CHALLENGE ──────────────────────────────────────
# 60 secondi, spawn casuale oltre la linea di metà campo, contano SOLO
# i rilasci GREEN (da quella distanza la finestra perfetta è una fessura).
# Il record personale resta salvato nel profilo: è la sfida da battere.
const HC_SECONDS := 60.0
const HC_MIN_FT := 34.0          # più vicino di così il green non vale
var hc_mode := false
var hc_greens := 0
var hc_best := 0
var stat_dunks := 0            # CARRIERA: schiacciate totali (v2.41.0)
var stat_hangs := 0            # CARRIERA: appese al ferro totali
var btn_hc: Button
var btn_hc_big: Button      # bottone APERTO: due controlli, zero spostamenti
var hc_expanded := false   # quadratino -> tap -> bottone pieno -> tap -> parte

# street-court bystanders who shoot at the left hoop, so the park feels alive
var npcs: Array = []
var talk_button: Button
var cone_button: Button
var locker_button: Button
var talk_index := -1
var talking := false
var locker_menu_open := false
var locker_panel: GamePanel
var rebound_helper := -1
var stop_helper_button: Button

var lbl_top: Label
var lbl_mid: Label
var energy_warning: Label
var btn_shoot: TouchButton
var btn_crossover: TouchButton
var btn_post: TouchButton
var hand_left := true
var trick_t := 0.0
var trick_caption_token := 0
var trick_kind := ""
var meter: ShotMeter
var hud_layer: CanvasLayer
var court_art: Node2D
var outdoor := true
var pregame_warmup := false
var tutorial_outdoor := false
var tutorial_pickup_bend := 0.0
var night_tint: CanvasModulate
var first_person
var first_person_on := false
var btn_view: Button
var fp_dunk_meter
var fp_make_effect
var fp_three_pending := false
var solo_weather_layer: CanvasLayer
var solo_weather: Control

func _exit_tree() -> void:
	if not outdoor:
		Sfx.stop_gym_echo()
	Sfx.stop_amb()
	Sfx.stop_traffic()
	Sfx.stop_music()   # la ritmica vive SOLO dentro il court indoor

func _ready() -> void:
	Sfx.stop_music()   # solo/1v1 courts: squeaks, swish and bounces only
	outdoor = tutorial_outdoor or (not pregame_warmup and String(Game.profile.get("last_building", "park")) != "court")
	hand_left = Game.shooting_hand() < 0.0
	hc_best = int(Game.profile.get("hc_best", 0))
	stat_dunks = int(Game.profile.get("stat_dunks", 0))
	stat_hangs = int(Game.profile.get("stat_hangs", 0))
	# Same packed CourtVisual as 1v1 — Script.new() never painted the floor
	# on device, which is why shoot-around was a blank brown/grey sheet.
	court_art = $CourtVisual
	court_art.z_index = -10
	court_art.visible = true
	# Se c'e' una sfida in attesa, un NPC ti viene incontro con il dialogo.
	if not pregame_warmup: CareerEvents.offer_if_pending_solo(self)
	# Outdoor: ambiente (registrazione utente 60s). Indoor: SOLO qui parte
	# la MUSICA RITMICA dell'utente (3'12" in loop), richiesta esplicita:
	# mai in citta', mai nell'outdoor, mai nei match.
	if outdoor:
		Sfx.start_amb()
		Sfx.start_traffic()
	else:
		if not pregame_warmup: Sfx.play_music("music_rhythm")
	court_art.modulate = Color.WHITE
	# HALLOWEEN (v2.49.3): se e' periodo, i fari del parco si scaldano verso
	# l'arancio e compaiono zucche e pipistrelli (piu' sotto, in _draw_park).
	court_art.set("spooky_floods", outdoor and Spooky.active())
	if court_art.has_method("apply_env"):
		court_art.apply_env("street" if outdoor else "arena")
	else:
		court_art.env = "street" if outdoor else "arena"
		court_art.queue_redraw()
	night_tint = null
	var cam: Camera2D = $Camera2D
	cam.zoom = Vector2.ONE * CAM_ZOOM
	cam.position = Vector2(0.0, -40.0)
	cam.enabled = true
	cam.make_current()
	set_meta("cam", cam)
	# Esterno = PARCO: erba, non piu' il fondo azzurro.
	RenderingServer.set_default_clear_color(
		Color(0.30, 0.44, 0.23) if outdoor else Color(0.10, 0.11, 0.14))
	_build_hud()
	floor_reflection = preload("res://src/ui/FloorReflection.gd").new()
	add_child(floor_reflection)
	_spawn_npcs()
	# The indoor equipment lives in one shared world from the start, even if
	# the player never opens first person. Rendering alone is disabled in 2D.
	if not outdoor and not pregame_warmup and not OS.has_feature("iphone_beta"):
		_ensure_first_person()
	if not pregame_warmup and not OS.has_feature("iphone_beta") and bool(Settings.get_v("court_default_3d", false)):
		_toggle_first_person()
	set_process(true)
	queue_redraw()

## Court space -> screen space, identical to how the court art is drawn.

func _screen(p: Vector2) -> Vector2:
	return CourtStage.m_project(p, Court.COURT_H)

func _rim_screen() -> Vector2:
	return _screen(RIM) + Vector2(0.0, -RIM_HEIGHT)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_layer = layer
	layer.layer = 30
	if outdoor:
		var rain_l := CanvasLayer.new()
		rain_l.layer = 8
		solo_weather_layer = rain_l
		add_child(rain_l)
		var rain_c := Control.new()
		rain_c.set_anchors_preset(Control.PRESET_FULL_RECT)
		rain_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rain_c.set_script(preload("res://src/city/CityWeatherHud.gd"))
		solo_weather = rain_c
		rain_l.add_child(rain_c)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	cone_button = Button.new()
	cone_button.custom_minimum_size = Vector2(200, 48)
	cone_button.size = Vector2(200, 48)
	cone_button.focus_mode = Control.FOCUS_NONE
	cone_button.add_theme_font_size_override("font_size", 20)
	cone_button.visible = false
	cone_button.pressed.connect(_cone_action)
	root.add_child(cone_button)
	locker_button = Button.new()
	locker_button.custom_minimum_size = Vector2(210, 48)
	locker_button.size = Vector2(210, 48)
	locker_button.focus_mode = Control.FOCUS_NONE
	locker_button.add_theme_font_size_override("font_size", 19)
	locker_button.visible = false
	locker_button.pressed.connect(_open_training_locker)
	root.add_child(locker_button)

	joystick = VirtualJoystick.new()
	joystick.set_anchors_preset(Control.PRESET_FULL_RECT)
	joystick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Joystick only listens on the LEFT half, so the right-hand action buttons
	# can never be swallowed by it (and it can never hijack their touches).
	var left := Control.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.anchor_right = 0.5
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(joystick)
	root.add_child(left)
	if not outdoor:
		talk_button = Button.new()
		talk_button.text = "•••"
		talk_button.custom_minimum_size = Vector2(60, 42)
		talk_button.size = Vector2(60, 42)
		talk_button.focus_mode = Control.FOCUS_NONE
		var prompt_style := StyleBoxFlat.new()
		prompt_style.bg_color = Color(0.055, 0.075, 0.10, 0.90)
		prompt_style.border_color = Color(0.95, 0.70, 0.28, 0.95)
		prompt_style.set_border_width_all(2)
		prompt_style.set_corner_radius_all(14)
		prompt_style.set_content_margin_all(8)
		talk_button.add_theme_stylebox_override("normal", prompt_style)
		var hover_style: StyleBoxFlat = prompt_style.duplicate()
		hover_style.bg_color = Color(0.16, 0.20, 0.24, 0.97)
		talk_button.add_theme_stylebox_override("hover", hover_style)
		talk_button.add_theme_font_size_override("font_size", 20)
		talk_button.visible = false
		talk_button.pressed.connect(_talk_to_nearby)
		root.add_child(talk_button)
		stop_helper_button = Button.new()
		stop_helper_button.text = "STOP RIMBALZI"
		stop_helper_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
		stop_helper_button.position = Vector2(18, 105)
		stop_helper_button.custom_minimum_size = Vector2(200, 48)
		stop_helper_button.visible = false
		stop_helper_button.pressed.connect(_stop_rebound_helper)
		root.add_child(stop_helper_button)

	lbl_top = Label.new()
	lbl_top.add_theme_font_size_override("font_size", 24)
	lbl_top.position = Vector2(28, 22)
	root.add_child(lbl_top)

	lbl_mid = Label.new()
	lbl_mid.add_theme_font_size_override("font_size", 40)
	lbl_mid.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lbl_mid.position = Vector2(0, 96)
	lbl_mid.custom_minimum_size = Vector2(0, 48)
	lbl_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(lbl_mid)
	energy_warning = preload("res://src/ui/EnergyWarning.gd").new()
	root.add_child(energy_warning)

	btn_shoot = TouchButton.new()
	btn_shoot.text = "SHOOT"
	# The caption changes to DUNK / DUNK! / LET GO near the basket.
	# Keep the keyboard binding independent of that dynamic caption.
	btn_shoot.keyboard_key = KEY_SPACE
	btn_shoot.hold_mode = true
	btn_shoot.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_shoot.position = Vector2(-210, -230)
	btn_shoot.custom_minimum_size = Vector2(190, 190)
	btn_shoot.size = Vector2(190, 190)
	btn_shoot.pressed_down.connect(_shoot_down)
	btn_shoot.released.connect(_shoot_up)
	root.add_child(btn_shoot)

	btn_crossover = TouchButton.new()
	btn_crossover.text = "TRICK"
	btn_crossover.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_crossover.position = Vector2(-416, -172)
	btn_crossover.custom_minimum_size = Vector2(118, 118)
	btn_crossover.size = Vector2(118, 118)
	btn_crossover.pressed_down.connect(_do_trick)
	root.add_child(btn_crossover)

	# POST UP: anche nel court solo, cosi' le mosse si provano senza
	# aspettare una partita. Spalle al canestro: TIRA = fade/hook,
	# TRICK = drop step.
	btn_post = TouchButton.new()
	btn_post.text = "POST"
	btn_post.accent = Color(0.980, 0.780, 0.260)
	btn_post.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_post.position = Vector2(-416, -320)
	btn_post.custom_minimum_size = Vector2(118, 118)
	btn_post.size = Vector2(118, 118)
	btn_post.pressed_down.connect(_post_tap)
	root.add_child(btn_post)

	# Native desktop: hide touch-only pads, but keep their keyboard signals.
	# Web stays touch-capable (including iPad/iPhone browsers).
	var native_desktop: bool = not OS.has_feature("mobile") and not OS.has_feature("web")
	for pad in [btn_shoot, btn_crossover, btn_post]:
		pad.keyboard_when_hidden = native_desktop
		pad.visible = not native_desktop
	if native_desktop:
		var controls_help := Label.new()
		controls_help.name = "DesktopControlsHelp"
		controls_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		controls_help.position = Vector2(18, -42)
		controls_help.text = "WASD  ·  SPACE: SHOOT  ·  X: TRICK  ·  V: POST"
		controls_help.add_theme_font_size_override("font_size", 15)
		controls_help.add_theme_color_override("font_color", Color(1, 1, 1, 0.72))
		controls_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(controls_help)

	meter = ShotMeter.new()
	meter.set_anchors_preset(Control.PRESET_TOP_LEFT)
	meter.position = Vector2(0, 0)
	meter.custom_minimum_size = Vector2(120, 78)
	meter.size = Vector2(120, 78)
	meter.max_charge = 1.4
	meter.visible = false
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(meter)
	fp_make_effect = preload("res://src/scenes/FirstPersonMakeEffect.gd").new()
	fp_make_effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fp_make_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fp_make_effect.visible = false
	root.add_child(fp_make_effect)

	var leave := Button.new()
	leave.text = "< Leave"
	leave.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	leave.position = Vector2(-150, 24)
	leave.custom_minimum_size = Vector2(140, 60)
	leave.add_theme_font_size_override("font_size", 22)
	leave.pressed.connect(_leave)
	root.add_child(leave)

	btn_view = Button.new()
	btn_view.text = "1ª PERSONA"
	btn_view.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_view.position = Vector2(-310, 24)
	btn_view.custom_minimum_size = Vector2(150, 60)
	btn_view.add_theme_font_size_override("font_size", 18)
	btn_view.pressed.connect(_toggle_first_person)
	root.add_child(btn_view)
	btn_view.visible = not pregame_warmup
	fp_dunk_meter = preload("res://src/scenes/FirstPersonDunkMeter.gd").new()
	fp_dunk_meter.set_anchors_preset(Control.PRESET_CENTER_TOP)
	fp_dunk_meter.position = Vector2(-110, 68)
	fp_dunk_meter.size = Vector2(220, 36)
	fp_dunk_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fp_dunk_meter.visible = false
	root.add_child(fp_dunk_meter)

	# HALF-COURT GREEN CHALLENGE (v2.40.4): COPPA dorata disegnata a mano
	# (niente emoji: identica su ogni dispositivo), ALLINEATA sotto Leave —
	# stessa x e stessa larghezza. Un tap la APRE col nome intero, il tap
	# seguente FA PARTIRE la sfida. Si richiude da sola dopo 6 secondi.
	btn_hc = Button.new()
	btn_hc.text = ""
	btn_hc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_hc.position = Vector2(-150, 94)
	btn_hc.size = Vector2(140, 60)
	btn_hc.custom_minimum_size = Vector2(140, 60)
	var hc_icon := TrophyIcon.new()
	hc_icon.size = Vector2(28, 28)
	hc_icon.position = Vector2(56, 16)
	btn_hc.add_child(hc_icon)
	btn_hc.pressed.connect(_toggle_hc)
	root.add_child(btn_hc)
	# Il bottone APERTO: creato una volta, nascosto. Mai mosso o ridimensionato.
	btn_hc_big = Button.new()
	btn_hc_big.text = ("SFIDA METÀ CAMPO" if Loc.lang == "it" else "HALF-COURT CHALLENGE")
	btn_hc_big.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_hc_big.position = Vector2(-312, 92)
	btn_hc_big.size = Vector2(302, 56)
	btn_hc_big.custom_minimum_size = Vector2(302, 56)
	btn_hc_big.add_theme_font_size_override("font_size", 19)
	var big_icon := TrophyIcon.new()
	big_icon.size = Vector2(28, 28)
	big_icon.position = Vector2(14, 14)
	btn_hc_big.add_child(big_icon)
	btn_hc_big.pressed.connect(_toggle_hc)
	btn_hc_big.visible = false
	root.add_child(btn_hc_big)

func _first_person_target() -> Vector2:
	# On a loose low rebound, look where the player needs to recover the ball.
	if solo_loose and ball_live and _pick_ok and ball_h < 65.0 and player_pos.distance_to(ball_pos) > 60.0:
		return ball_pos
	return RIM

func _ensure_first_person() -> void:
	if first_person != null:
		return
	first_person = preload("res://src/scenes/SoloFirstPerson.gd").new()
	add_child(first_person)
	first_person.setup(self, outdoor)
	first_person.visible = false
	first_person.set_rendering(false)

func _toggle_first_person() -> void:
	_ensure_first_person()
	if not first_person_on:
		first_person.sync_training_carry_2d()
	first_person_on = not first_person_on
	if not first_person_on and fp_dunk_meter:
		fp_dunk_meter.visible = false
		fp_make_effect.remaining = 0.0
		fp_make_effect.visible = false
	first_person.visible = first_person_on
	# The 3D view covers the 2D artwork; skip its redraw while it is hidden.
	court_art.visible = not first_person_on
	first_person.set_rendering(first_person_on)
	queue_redraw()
	if solo_weather_layer:
		solo_weather_layer.layer = 11 if first_person_on else 8
		if solo_weather:
			solo_weather.set("first_person_mode", first_person_on)
			solo_weather.queue_redraw()
	btn_view.text = "VISUALE 2D" if first_person_on else "1ª PERSONA"
	if first_person_on:
		first_person.sync()

func _hc_expand() -> void:
	## quadratino -> bottone pieno; si richiude da solo in 8 secondi.
	## Si tocca SOLO la visibilita': la geometria resta fissata alla creazione.
	hc_expanded = true
	if btn_hc:
		btn_hc.visible = false
	if btn_hc_big:
		btn_hc_big.visible = true
	get_tree().create_timer(8.0).timeout.connect(_hc_auto_collapse)

func _hc_auto_collapse() -> void:
	if hc_expanded and not hc_mode:
		_hc_collapse()

func _hc_collapse() -> void:
	hc_expanded = false
	if btn_hc_big:
		btn_hc_big.visible = false
	if btn_hc:
		btn_hc.visible = true
		btn_hc.disabled = hc_mode
		btn_hc.modulate = Color(1, 1, 1, 0.45) if hc_mode else Color(1, 1, 1, 1)

func _leave() -> void:
	SaveSystem.save_game()
	SceneRouter.goto("res://src/scenes/CityScene.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		# In desktop first person ESC frees the pointer, it must not leave the court.
		if first_person_on and first_person != null and first_person._desktop_mouse():
			first_person._release_mouse()
			return
		_leave()


## A few regulars shooting at the far hoop, so the street court feels like a
## pickup run instead of an empty slab.
func _spawn_npcs() -> void:
	var homes := [Vector2(-560.0, -150.0), Vector2(-330.0, 140.0), Vector2(-640.0, 60.0)]
	var cols := [Color(0.16, 0.45, 0.85), Color(0.72, 0.20, 0.22), Color(0.20, 0.55, 0.30)]
	if not outdoor:
		homes = [Vector2(-560.0, -140.0), Vector2(-850.0, 300.0)]
		cols = [Game.team_colour(0), Game.team_colour(0)]
	var hair_styles := [0, 1, 2, 3, 4, 5, 6, 7]
	hair_styles.shuffle()
	var outfits := [Color(0.18, 0.40, 0.72), Color(0.78, 0.31, 0.18), Color(0.24, 0.58, 0.45), Color(0.65, 0.58, 0.76), Color(0.74, 0.70, 0.55)]
	outfits.shuffle()
	var shoes := [Color(0.96, 0.94, 0.91), Color(0.18, 0.20, 0.25), Color(0.85, 0.35, 0.20), Color(0.25, 0.67, 0.72)]
	shoes.shuffle()
	for i in homes.size():
		var look := Avatar.colours(false, cols[i % cols.size()] if outdoor else outfits[i % outfits.size()])
		if not outdoor:
			look["shorts"] = outfits[(i + 2) % outfits.size()].darkened(0.25)
			look["shoes"] = shoes[i % shoes.size()]
			look["skin"] = [Color(0.76, 0.57, 0.43), Color(0.45, 0.29, 0.22), Color(0.88, 0.70, 0.55)].pick_random()
		look["hst"] = hair_styles[i]
		look["hair"] = Game.HAIR_COLORS.pick_random()
		npcs.append({
			"name": Season.roster_full_name(Season.my_team(), i + 1),
			"pos": homes[i],
			"state": ("rest" if randf() < 0.5 else "chat") if not outdoor and i == 1 else "wait",
			"face": -1.0,
			"moving": false,
			"ankle": not outdoor and i == 1,
			"t": randf_range(1.0, 4.5),
			"made": false,
			"target": homes[i],
			"col": cols[i % cols.size()],
			"look": look,
		})

func _update_npcs(delta: float) -> void:
	for n in npcs:
		if talking and talk_index >= 0 and talk_index < npcs.size() and n == npcs[talk_index] and n["state"] not in ["rebound_pickup", "rebound_pass"]:
			n["moving"] = false
			continue
		n["moving"] = false
		match String(n["state"]):
			"chat":
				n["t"] -= delta
				if n["t"] <= 0.0:
					n["state"] = "rest"
					n["t"] = randf_range(5.0, 10.0)
			"rest":
				n["t"] -= delta
				if n["t"] <= 0.0:
					n["state"] = "chat" if not outdoor else "wait"
					n["t"] = randf_range(5.0, 10.0)
			"rebound":
				# Wait at the basket the user shoots at, not behind the shooter.
				var goal: Vector2 = RIM + Vector2(-90.0, 65.0)
				if solo_loose and ball_live and _pick_ok and floor_pickup_delay <= 0.0 and dunk_phase == "":
					goal = ball_pos
					var pickup_distance: float = 18.0 if first_person_on else 65.0
					var pickup_height: float = 28.0 if first_person_on else 90.0
					if Vector2(n["pos"]).distance_to(goal) < pickup_distance and ball_h < pickup_height:
						if first_person_on:
							n["state"] = "rebound_pickup"
							n["pickup_t"] = 0.0
							n["pickup_from"] = ball_pos
							n["pickup_height"] = ball_h
							ball_vel = Vector2.ZERO
							ball_vh = 0.0
							_pick_ok = false
							continue
						_recall_ball()
						goal = RIM + Vector2(-90.0, 65.0)
				var toward: Vector2 = goal - n["pos"]
				if toward.length() > (12.0 if solo_loose and first_person_on else (20.0 if solo_loose else 45.0)):
					n["moving"] = true
					if absf(toward.x) > 1.0: n["face"] = signf(toward.x)
					n["pos"] += toward.normalized() * minf(220.0 * delta, toward.length())
			"rebound_pickup":
				n["pickup_t"] += delta
				var pickup_progress: float = clampf((float(n["pickup_t"]) - 0.24) / 0.51, 0.0, 1.0)
				var toward_player: Vector2 = (player_pos - Vector2(n["pos"])).normalized()
				var hand_point: Vector2 = Vector2(n["pos"]) + toward_player * 22.0
				ball_pos = Vector2(n["pickup_from"]).lerp(hand_point, smoothstep(0.0, 1.0, pickup_progress))
				ball_h = lerpf(float(n["pickup_height"]), 50.0, smoothstep(0.0, 1.0, pickup_progress))
				if n["pickup_t"] >= 0.75:
					_recall_ball()
					n["state"] = "rebound_pass"
					n["pass_t"] = 0.0
			"rebound_pass":
				n["pass_t"] += delta
				if n["pass_t"] >= 0.35:
					n["state"] = "rebound"
			"wait":
				n["t"] -= delta
				if n["t"] <= 0.0:
					n["state"] = "windup"
					n["t"] = 0.0
					n["shot_duration"] = randf_range(0.50, 0.72)
					n["made"] = randf() < 0.55
			"windup":
				n["t"] += delta
				if float(n["t"]) >= float(n.get("shot_duration", 0.6)):
					n["state"] = "shoot"
					n["t"] = 0.0
			"shoot":
				n["t"] += delta / 0.9
				if n["t"] >= 1.0:
					if n["made"]:
						npc_net_reaction_left = 0.55
						if court_art != null:
							court_art.net_bump(0, 1.0)
					else:
						if court_art != null:
							court_art.net_bump(0, 0.6)
					n["state"] = "fall"
					n["t"] = 0.0
					n["target"] = LEFT_RIM + Vector2(randf_range(25.0, 90.0), randf_range(-40.0, 40.0))
			"fall":
				n["t"] += delta
				if n["t"] >= 0.9:
					n["state"] = "chase"
					n["t"] = 0.0
			"chase":
				var to: Vector2 = n["target"] - n["pos"]
				if to.length() < 14.0:
					n["state"] = "relocate"
					n["target"] = Vector2(randf_range(-640.0, -260.0), randf_range(-245.0, 245.0))
				else:
					n["moving"] = true
					if absf(to.x) > 1.0: n["face"] = signf(to.x)
					n["pos"] += to.normalized() * minf(140.0 * delta, to.length())
			"relocate":
				var to: Vector2 = n["target"] - n["pos"]
				if to.length() < 14.0:
					n["state"] = "wait"
					n["t"] = randf_range(1.0, 3.0)
				else:
					n["moving"] = true
					if absf(to.x) > 1.0: n["face"] = signf(to.x)
					n["pos"] += to.normalized() * minf(150.0 * delta, to.length())

func _stop_rebound_helper() -> void:
	if rebound_helper >= 0 and rebound_helper < npcs.size():
		var mate: Dictionary = npcs[rebound_helper]
		if mate["state"] == "rebound_pickup":
			_pick_ok = true  # cancellation leaves the real ball recoverable
		mate["state"] = "relocate"
		mate["target"] = Vector2(randf_range(-640.0, -260.0), randf_range(-245.0, 245.0))
		mate["moving"] = false
	rebound_helper = -1
	if stop_helper_button != null: stop_helper_button.visible = false

func _update_talk_button() -> void:
	if outdoor or talk_button == null:
		return
	if talking:
		talk_button.visible = false
		return
	talk_index = -1
	var nearest := 125.0
	for i in npcs.size():
		var dist: float = player_pos.distance_to(npcs[i]["pos"])
		if dist < nearest and npcs[i]["state"] not in ["rebound_pickup", "rebound_pass"]:
			nearest = dist
			talk_index = i
	talk_button.visible = talk_index >= 0 and not talking
	if talk_index >= 0:
		if first_person_on:
			var desktop: bool = first_person != null and first_person._desktop_mouse()
			talk_button.text = ("E  ·  " if desktop else "") + ("PARLA" if Loc.lang == "it" else "TALK")
			talk_button.custom_minimum_size = Vector2(160, 48)
			talk_button.size = Vector2(160, 48)
			var screen_size: Vector2 = get_viewport().get_visible_rect().size
			talk_button.position = Vector2((screen_size.x - talk_button.size.x) * 0.5, screen_size.y - 130.0)
		else:
			talk_button.text = "•••"
			talk_button.custom_minimum_size = Vector2(60, 42)
			talk_button.size = Vector2(60, 42)
			var point: Vector2 = get_viewport().get_canvas_transform() * (_screen(npcs[talk_index]["pos"]) + Vector2(0, -95))
			talk_button.position = point - Vector2(30, 42)

func _update_cone_button() -> void:
	if cone_button == null or locker_button == null:
		return
	var active: bool = first_person != null and not outdoor and not pregame_warmup and not talking and not locker_menu_open
	var near_locker: bool = active and first_person.near_locker()
	var nearby_cone: bool = active and first_person._nearby_training_cone() != null
	var nearby_dummy: bool = active and (first_person.held_dummy or first_person.near_training_dummy())
	var desktop: bool = active and first_person._desktop_mouse()
	locker_button.visible = near_locker
	cone_button.visible = nearby_cone or nearby_dummy
	if not locker_button.visible and not cone_button.visible:
		return
	if talk_button != null:
		talk_button.visible = false
	var screen_size: Vector2 = get_viewport().get_visible_rect().size
	if locker_button.visible:
		locker_button.text = ("G  ·  " if desktop else "") + ("ARMADIETTO" if Loc.lang == "it" else "LOCKER")
		locker_button.position = Vector2((screen_size.x - locker_button.size.x) * 0.5, screen_size.y - (188.0 if cone_button.visible else 130.0))
	if cone_button.visible:
		var action: String
		if first_person.held_cone != null:
			action = "LASCIA CONO" if Loc.lang == "it" else "DROP CONE"
		elif first_person.held_dummy:
			action = "POSIZIONA SAGOMA" if Loc.lang == "it" else "PLACE DEFENDER"
		elif nearby_cone:
			action = "PRENDI CONO" if Loc.lang == "it" else "TAKE CONE"
		else:
			action = "PRENDI SAGOMA" if Loc.lang == "it" else "TAKE DEFENDER"
		cone_button.text = ("F  ·  " if desktop else "") + action
		cone_button.position = Vector2((screen_size.x - cone_button.size.x) * 0.5, screen_size.y - 130.0)

func _cone_action() -> void:
	if first_person == null or outdoor or pregame_warmup or talking or locker_menu_open:
		return
	if not first_person_on:
		first_person.sync_training_carry_2d()
	if first_person.held_dummy:
		first_person.dummy_action()
	elif first_person._nearby_training_cone() != null:
		first_person.training_action()
	elif first_person.near_training_dummy():
		first_person.dummy_action()
	elif first_person.near_locker():
		_open_training_locker()
	_update_cone_button()

func _open_training_locker() -> void:
	if locker_menu_open or talking or first_person == null or outdoor or pregame_warmup or not first_person.near_locker():
		return
	locker_menu_open = true
	first_person.set_locker_open(true)
	var restore_capture: bool = first_person.mouse_captured
	if restore_capture:
		first_person._release_mouse()
	locker_panel = GamePanel.new()
	locker_panel.name = "TrainingLockerMenu"
	hud_layer.add_child(locker_panel)
	locker_panel.build("ARMADIETTO" if Loc.lang == "it" else "TRAINING LOCKER", Vector2(760, 470))
	locker_panel.tree_exiting.connect(func():
		locker_menu_open = false
		locker_panel = null
		if is_instance_valid(first_person):
			first_person.set_locker_open(false)
			if restore_capture and is_inside_tree() and first_person_on:
				first_person._capture_mouse())
	locker_panel.add_text("ATTREZZATURA" if Loc.lang == "it" else "EQUIPMENT", 22, Color(0.7, 0.9, 1.0))
	var remaining: int = first_person.stored_cone_count()
	var carrying: bool = first_person.held_cone != null or first_person.held_dummy
	locker_panel.add_text(("Coni disponibili: %d / 3" if Loc.lang == "it" else "Cones available: %d / 3") % remaining, 20)
	var take := locker_panel.add_button("PRENDI CONO" if Loc.lang == "it" else "TAKE CONE", func():
		if first_person.take_stored_cone():
			locker_panel.close(), true)
	take.name = "TakeCone"
	take.disabled = remaining == 0 or carrying
	var dummy_available: bool = first_person.training_dummy != null and bool(first_person.training_dummy.get_meta("stored"))
	var dummy_text := ("PRENDI SAGOMA DIFENSORE" if Loc.lang == "it" else "TAKE DEFENDER DUMMY") if dummy_available else ("SAGOMA NON DISPONIBILE" if Loc.lang == "it" else "DEFENDER NOT AVAILABLE")
	var take_dummy := locker_panel.add_button(dummy_text, func():
		if first_person.take_stored_dummy():
			locker_panel.close(), true)
	take_dummy.name = "TakeDummy"
	take_dummy.disabled = not dummy_available or carrying
	if carrying:
		var put_back := locker_panel.add_button("RIMETTI NELL'ARMADIETTO" if Loc.lang == "it" else "RETURN TO LOCKER", func():
			if first_person.return_held_equipment():
				locker_panel.close())
		put_back.name = "ReturnEquipment"

func _talk_to_nearby() -> void:
	if talk_index < 0 or talk_index >= npcs.size(): return
	var which := talk_index
	var restore_capture: bool = first_person_on and first_person != null and first_person.mouse_captured
	if restore_capture:
		first_person._release_mouse()
	talking = true
	var n: Dictionary = npcs[which]
	# A letterboxed, two-step conversation inspired by the reference, while
	# keeping Hoop City's own colours and typography.
	var overlay := Control.new()
	overlay.name = "CompanionDialog"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	hud_layer.add_child(overlay)
	overlay.tree_exiting.connect(func():
		talking = false
		if restore_capture and is_inside_tree() and first_person_on and is_instance_valid(first_person):
			first_person._capture_mouse())
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0.02, 0.025, 0.04, 0.94)
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = 0 if top else -55
		bar.offset_bottom = 55 if top else 0
		overlay.add_child(bar)
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	card.position = Vector2(-370, -235)
	card.custom_minimum_size = Vector2(740, 155)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0.95, 0.93, 0.88, 0.98)
	skin.border_color = Color(0.18, 0.38, 0.51)
	skin.set_border_width_all(4)
	skin.set_corner_radius_all(14)
	skin.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", skin)
	overlay.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var who := Label.new()
	who.text = String(n.get("name", "Compagno di squadra")).to_upper()
	who.add_theme_font_size_override("font_size", 21)
	who.add_theme_color_override("font_color", Color(0.72, 0.24, 0.13))
	col.add_child(who)
	var line := Label.new()
	line.text = "Ehi! Ti va di allenarci insieme?"
	line.add_theme_font_size_override("font_size", 25)
	line.add_theme_color_override("font_color", Color(0.12, 0.14, 0.19))
	col.add_child(line)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 10)
	col.add_child(choices)
	var next := Button.new()
	next.text = "CONTINUA  ›"
	choices.add_child(next)
	next.pressed.connect(func():
		next.queue_free()
		line.text = "Che cosa facciamo?"
		var rebound := Button.new()
		rebound.text = "RIMBALZI"
		choices.add_child(rebound)
		rebound.pressed.connect(func():
			if rebound_helper >= 0 and rebound_helper < npcs.size():
				_stop_rebound_helper()
			rebound_helper = which
			n["state"] = "rebound"
			overlay.queue_free())
		var duel := Button.new()
		duel.text = "1v1"
		choices.add_child(duel)
		duel.pressed.connect(func():
			SceneRouter.friendly_1v1 = true
			SceneRouter.friendly_look = n["look"].duplicate(true)
			SceneRouter.friendly_name = String(n.get("name", "Compagno"))
			Game.profile["next_match_mode"] = "1v1"
			Game.profile["match_is_fixture"] = false
			Game.profile["next_opponent"] = SceneRouter.friendly_name
			Game.profile["next_kit_return"] = "res://src/scenes/TeamCourt.tscn"
			SceneRouter.goto("res://src/match/MatchScene.tscn"))
		var later := Button.new()
		later.text = "A DOPO"
		choices.add_child(later)
		later.pressed.connect(func(): overlay.queue_free()))

func _process(delta: float) -> void:
	var old_dribble_phase: float = dribble_t
	dribble_t += delta * 4.2
	floor_pickup_delay = maxf(0.0, floor_pickup_delay - delta)
	net_t += delta
	net_wobble = HoopArt.decay(net_wobble, delta)
	trick_t = maxf(trick_t - delta, 0.0)
	if layup_left > 0.0:
		var before: float = layup_left
		layup_left = maxf(0.0, layup_left - delta)
		if before > 0.42 and layup_left <= 0.42:
			_release_layup()
	dust_t = maxf(dust_t - delta, 0.0)
	if dunk_phase == "hang":
		hang_swing_t += delta
	else:
		hang_swing_t = 0.0
	if has_meta("cam"):
		var cam: Camera2D = get_meta("cam")
		var fp: Vector2 = CourtStage.m_project(player_pos, Court.COURT_H)
		var want_x: float = fp.x
		var half_view: float = get_viewport_rect().size.x * 0.5 / CAM_ZOOM
		var floor_x: float = CourtStage.m_project(
			Vector2(Court.COURT_W * 0.5, 0.0), Court.COURT_H).x
		var limit: float = maxf(floor_x - half_view + 160.0, 80.0)
		want_x = clampf(want_x, -limit, limit)
		# CAMERA DELLA SCHIACCIATA (v2.40.3): nel campetto — dove si gioca
		# davvero — zoom leggero DAL MOMENTO della schiacciata. Il fuoco e'
		# spostato a DESTRA verso il ferro (il canestro deve vedersi bene)
		# e durante l'appesa la visuale DONDOLA IN CERCHIO: destra/sinistra
		# col pendolo del corpo (sin) e su/giu' sfasato di un quarto d'onda
		# (cos), come una culla. Segue il corpo: se il personaggio va a
		# sinistra, la visuale va a sinistra. Al distacco torna come prima.
		var hang_on: bool = dunk_phase != ""
		hang_cam = move_toward(hang_cam, 1.0 if hang_on else 0.0,
			delta * (5.0 if hang_on else 4.0))
		# Raise the outdoor framing to show the neighbourhood behind the fence,
		# keeping the full court visible and the foreground below the action.
		var cam_y := -100.0 if outdoor else -40.0
		var zoom_k := 1.0
		if hang_cam > 0.001:
			var rim_p: Vector2 = CourtStage.m_project(RIM, Court.COURT_H)
			var focus: Vector2 = fp.lerp(rim_p, 0.55)
			var th: float = hang_swing_t * 2.0
			# La camera SEGUE il dondolio del giocatore (stessa fase e
			# ampiezza vicina al corpo: si muove CON lui, non da sola) e
			# l'onda verticale e' una U: un solo ciclo per ciclo orizzontale.
			var sway_x: float = (sin(th) * 30.0) if dunk_phase == "hang" else 0.0
			var sway_y: float = (cos(th) * 16.0) if dunk_phase == "hang" else 0.0
			# Con lo zoom il margine di clamp si allarga: il ferro resta
			# pienamente in campo anche quando e' al bordo del pavimento.
			var half_z: float = half_view / lerpf(1.0, 1.25, hang_cam)
			var limit_z: float = maxf(floor_x - half_z + 160.0, 80.0)
			var target_x: float = clampf(focus.x, -limit_z, limit_z)
			cam.position.x = lerpf(cam.position.x, target_x + sway_x,
				clampf(8.0 * delta * hang_cam, 0.0, 1.0))
			cam_y = lerpf(-40.0, focus.y - 34.0, 0.6 * hang_cam) + sway_y * hang_cam
			zoom_k = lerpf(1.0, 1.25, hang_cam)
		else:
			cam.position.x = lerpf(cam.position.x, want_x, clampf(4.0 * delta, 0.0, 1.0))
		cam.position.y = cam_y
		if not talking:
			cam.zoom = cam.zoom.lerp(Vector2.ONE * CAM_ZOOM * zoom_k, clampf(delta * 4.0, 0.0, 1.0))
		if talking and talk_index >= 0 and talk_index < npcs.size():
			var focal: Vector2 = _screen((player_pos + Vector2(npcs[talk_index]["pos"])) * 0.5)
			cam.position = focal + Vector2(0, -35)
			cam.zoom = cam.zoom.lerp(Vector2.ONE * CAM_ZOOM * 1.45, clampf(delta * 4.0, 0.0, 1.0))
	_update_npcs(delta)
	_update_talk_button()
	_update_cone_button()
	if stop_helper_button != null: stop_helper_button.visible = rebound_helper >= 0 and not talking
	if outdoor:
		# Fade the whole park with the day/night cycle, like the city street.
		if night_tint != null:
			var c: Color = Game.daylight_color()
			# Floodlights keep the floor readable: never go fully black.
			c = c.lerp(Color(0.72, 0.70, 0.62), 0.55)
			night_tint.color = night_tint.color.lerp(c, 2.0 * delta)

	if outdoor and not pregame_warmup and not session_over:
		session_left -= delta
		if session_left <= 0.0:
			session_left = 0.0
			_end_session()

	var was_live: bool = ball_live
	_step_ball(delta)
	if fp_layup_tracking:
		fp_layup_track_time += delta
		if scored_this_shot or not ball_live or first_floor_contact or fp_layup_track_time > 3.0 \
		or (not shot_made and not layup_bank and ball_h < RIM_HEIGHT - 20.0):
			fp_layup_tracking = false
	_step_net_contact(delta)
	if was_live and not ball_live:
		reset_timer = RESET_DELAY
	if reset_timer > 0.0:
		reset_timer -= delta
		if reset_timer <= 0.0:
			reset_timer = -1.0
			ball_ghost_rim = false
			through_rim = false
			# HALF-COURT: ogni tentativo finito = nuovo spot oltre la metà.
			if hc_mode and not session_over:
				_hc_teleport()
	# RIMBALZO VIVO: la palla RESTA LI e aspetta il giocatore — la riprendi
	# cammandoci sopra. Se si ferma fuori dalla zona raggiungibile, rotola
	# piano dentro (cosi' non ce n'e' mai una impossibile da prendere).
	if solo_loose and not ball_recall:
		if ball_live and _pick_ok and ball_h < 90.0 and floor_pickup_delay <= 0.0 and dunk_phase == "" \
		and player_pos.distance_to(ball_pos) < 85.0:
			_pickup_loose()
		elif ball_live and ball_settled > 0.8 \
		and (absf(ball_pos.x) > Court.COURT_W * 0.5 - 80.0 \
		or absf(ball_pos.y) > Court.COURT_H * 0.5 - 80.0):
			ball_pos = Vector2(
				clampf(ball_pos.x, -(Court.COURT_W * 0.5 - 80.0), Court.COURT_W * 0.5 - 80.0),
				clampf(ball_pos.y, -(Court.COURT_H * 0.5 - 80.0), Court.COURT_H * 0.5 - 80.0))
			ball_vel = Vector2.ZERO
			ball_vh = 0.0


	# PRENDI: la palla vola da sola nelle mani del giocatore.
	if ball_recall:
		_recall_t += delta / 0.38
		var tt: float = clampf(_recall_t, 0.0, 1.0)
		ball_pos = _recall_from.lerp(player_pos, tt)
		ball_h = lerpf(_recall_h, 46.0, tt) + 34.0 * sin(PI * tt)
		if _recall_t >= 1.0:
			ball_recall = false
			ball_live = false
			solo_loose = false
			_pick_ok = false
			Events.popup.emit("PALLA!", player_pos + Vector2(0, -70),
				Color(1.0, 0.82, 0.35), false)
	# PIEGA DEL FERRO: lo Street Court appendi al ferro destro -> court_art
	court_art.solo_hang = (dunk_phase == "hang")
	# EUROSTEP: due tempi — laterale, poi esplosione verso il ferro — e
	# chiusura automatica (schiacciata se sei abbastanza vicino, layup se no).
	if euro_t > 0.0:
		euro_t = maxf(0.0, euro_t - delta)
		if euro_t > 0.30:
			player_pos += euro_side * 430.0 * delta
		else:
			player_pos += (RIM - player_pos).normalized() * 470.0 * delta
		if euro_t <= 0.0 and euro_finish:
			euro_finish = false
			if not session_over:
				if can_dunk():
					_start_dunk()
				else:
					charging = true
					ideal = clampf(0.42 + _distance_ft() * 0.012, 0.42, 0.78)
					charge = ideal + randf_range(-0.006, 0.006)
					_family_tag = "EUROSTEP"
					_shoot_up()
	# FADEAWAY: dopo il rilascio scivoli all'indietro con la schienata
	if fade_t > 0.0:
		fade_t = maxf(0.0, fade_t - delta)
		if shot_anim > 0.0:
			player_pos += fade_dir * 55.0 * delta
	pump_t = maxf(0.0, pump_t - delta)
	#Solo parquet life: squeaks on hard cuts, dribble thuds while handling.
	_sq_t -= delta
	var mv_now: Vector2 = joystick.output if joystick else Vector2.ZERO
	if mv_now.length() > 0.55 and _prev_mv.length() > 0.30 \
			and mv_now.normalized().dot(_prev_mv.normalized()) < 0.68 and _sq_t <= 0.0:
		_sq_t = randf_range(0.35, 0.7)
		Sfx.squeak(not outdoor)
	_prev_mv = mv_now
	if not ball_live and dunk_phase == "" and shot_anim <= 0.0 and not charging:
		# The sound crosses the same floor-contact phase as the 2D ball.
		if floori(old_dribble_phase * 1.15 / PI) != floori(dribble_t * 1.15 / PI):
			Sfx.dribble_thud(not outdoor)
	if shot_anim > 0.0:
		shot_anim += delta
		if shot_anim > 0.9:
			shot_anim = 0.0
	elif not charging and layup_left <= 0.0 and dunk_phase == "" and not talking and not locker_menu_open:
		var mv: Vector2 = joystick.output
		if first_person_on:
			mv = first_person.movement_from_view(mv)
		player_pos += mv * (155.0 if posting else 255.0) * Game.speed_factor() * delta
		# The movement boundary IS the court's painted rectangle.
		var m := 40.0
		player_pos.x = clampf(player_pos.x, -Court.COURT_W * 0.5 + m, Court.COURT_W * 0.5 - m)
		player_pos.y = clampf(player_pos.y, -Court.COURT_H * 0.5 + m, Court.COURT_H * 0.5 - m)
		if first_person != null and not outdoor:
			player_pos = first_person.avoid_training_dummy(player_pos)
			player_pos.x = clampf(player_pos.x, -Court.COURT_W * 0.5 + m, Court.COURT_W * 0.5 - m)
			player_pos.y = clampf(player_pos.y, -Court.COURT_H * 0.5 + m, Court.COURT_H * 0.5 - m)
		if absf(mv.x) > 0.15:
			facing = signf(mv.x)
		# In post il facing resta SUL FERRO contrario (spalle), stick a parte.
		if posting:
			var phx: float = RIM.x - player_pos.x
			if absf(phx) > 1.0:
				facing = -signf(phx)
		if not pregame_warmup and mv.length() > 0.05 and Engine.get_frames_drawn() % 60 == 0:
			Game.advance_time(1)

	if charging:
		charge += delta * 1.30
		if charge > 2.2:
			_shoot_up()

	# dunk phase machine: rise -> throw-down -> hang (until release) -> drop
	if dunk_phase != "":
		dunk_anim += delta
		dunk_ball_t += delta
		if dunk_phase == "rise" and dunk_anim >= dunk_rise_t:
			_dunk_throw()
			# La rete canta ESATTAMENTE una volta: al momento della schiacciata.
			Sfx.play("trial_dunk", -1.0)
			if want_hang:
				dunk_phase = "hang"
				if not pregame_warmup:
					stat_hangs += 1
					Game.profile["stat_hangs"] = stat_hangs
				if not pregame_warmup and stat_hangs % 25 == 0:
					Events.toast.emit("%d appese al ferro in carriera!" % stat_hangs)
				Sfx.play("rim", -6.0, 0.72)
				Sfx.haptic(45)
			else:
				dunk_phase = "drop"
			dunk_anim = 0.0
		elif dunk_phase == "drop" and dunk_anim >= 0.5:
			dunk_phase = ""
			dunk_anim = 0.0
			dunk_ball_t = 0.0
			# TONFO: polvere grande + suono sordo, come nei match.
			dust_big = true
			dust_t = 0.70
			Sfx.play("body", -6.0, randf_range(0.90, 1.0))
			# ANCHE LA SCHIACCIATA LASCIA LA PALLA A TERRA: cade da sotto il
			# ferro e aspetta, come ogni altro tiro.
			if not hc_mode and not dunk_physical_ball:
				solo_loose = true
				_pick_ok = false
				_shot_ms = int(Time.get_ticks_msec())
				ball_pos = RIM + Vector2(randf_range(-50.0, 50.0), randf_range(0.0, 60.0))
				ball_h = 70.0
				ball_vel = Vector2(randf_range(-90.0, 90.0), randf_range(-40.0, 40.0))
				ball_vh = -30.0
				ball_settled = 0.0
				ball_ghost_rim = false
				through_rim = false
				ball_live = true

	var ft: float = _distance_ft()
	var tag: String = "  ·  DUNK READY" if (can_dunk() and dunk_phase == "") else ""
	if pregame_warmup:
		lbl_top.text = "RISCALDAMENTO  ·  " + Season.my_team() if Loc.lang == "it" else "SHOOTAROUND  ·  " + Season.my_team()
	elif hc_mode:
		lbl_top.text = "HALF-COURT · 0:%02d · GREEN %d · RECORD %d · %.0f ft" % [
			int(session_left), hc_greens, hc_best, ft]
	elif not outdoor:
		lbl_top.text = ("CAMPO LIBERO · %d/%d · %.0f ft" if Loc.lang == "it" else "FREE COURT · %d/%d · %.0f ft") % [makes, attempts, ft]
	else:
		lbl_top.text = "%d:%02d · SCORE %d · %d/%d · streak %d (best %d) · %.0f ft%s" % [
			int(session_left) / 60, int(session_left) % 60, session_score,
			makes, attempts, streak, best_streak, ft, tag]
	lbl_top.modulate = Color(1, 0.45, 0.4) if session_left <= 15.0 else Color(1, 1, 1)
	if btn_shoot:
		var want: String = "SHOOT"
		if dunk_phase == "hang":
			want = "LET GO"
		elif dunk_phase == "rise":
			want = "DUNK!"
		elif can_dunk():
			want = "DUNK"
		if btn_shoot.text != want:
			btn_shoot.text = want
	if meter:
		if charging:
			meter.visible = bool(Settings.get_v("show_shot_meter", true))
			meter.frozen = false
			meter.charge = charge
			meter.ideal = ideal
		elif not meter.frozen:
			meter.visible = false
		# The meter lives ABOVE THE SHOOTER'S HEAD, always: this was defined
		# but never called, so the arc sat parked in the top-left corner of the
		# screen while the player shot from wherever he happened to be.
		_place_meter()
	if fp_dunk_meter:
		fp_dunk_meter.visible = first_person_on and dunk_phase == "rise"
		if fp_dunk_meter.visible:
			fp_dunk_meter.progress = _dunk_prog()
			fp_dunk_meter.window = _dunk_window()
			fp_dunk_meter.queue_redraw()
	if first_person_on:
		first_person.sync()
	elif first_person != null and not outdoor:
		first_person.sync_training_carry_2d()
	queue_redraw()

func _meter_lift() -> float:
	## How high off the floor the drawn figure currently is, so the meter rides
	## up with a jump or a slam instead of being left behind on the ground.
	if dunk_phase == "":
		return 0.0
	var h: float = 64.0 * Game.height_factor()
	var reach: float = maxf(RIM_HEIGHT - h * DunkStyle.REACH, 0.0)
	if dunk_phase == "rise":
		var f: float = clampf(dunk_anim / maxf(dunk_rise_t, 0.05), 0.0, 1.0)
		return sin(f * PI * 0.5) * reach
	return reach

func _place_meter() -> void:
	## Keeps the arc directly above the shooter's head, in this scene's screen
	## space, whatever the camera is doing -- and clamps it inside the viewport
	## so the green band is never half off the screen near the top sideline.
	if meter == null or not has_meta("cam"):
		return
	if first_person_on:
		if String(Settings.get_v("shot_meter_style", "vertical")) == "vertical":
			meter.size = Vector2(54, 160)
			meter.position = Vector2(get_viewport_rect().size.x * 0.5 + 140.0, 100.0)
		else:
			meter.size = Vector2(200, 130)
			meter.position = Vector2(get_viewport_rect().size.x * 0.5 - meter.size.x * 0.5, 58.0)
		return
	var cam: Camera2D = get_meta("cam")
	var h: float = 64.0 * Game.height_factor()
	var vertical: bool = String(Settings.get_v("shot_meter_style", "vertical")) == "vertical"
	var world: Vector2 = _screen(player_pos) + (Vector2(h * 0.70, -h * 0.45 - _meter_lift()) if vertical else Vector2(0.0, -h - 36.0 - _meter_lift()))
	var vp: Vector2 = get_viewport_rect().size
	var scr: Vector2 = (world - cam.position) * cam.zoom + vp * 0.5
	meter.size = Vector2(52, 120) if vertical else Vector2(120, 78)
	var msz: Vector2 = meter.size
	# The arc is drawn from the BOTTOM-CENTRE of the control, so that is the
	# point pinned above the head -- and the clamp keeps the whole arc on
	# screen even when the shooter is up against the top sideline.
	var pos: Vector2 = scr - (msz * 0.5 if vertical else Vector2(msz.x * 0.5, msz.y))
	pos.x = clampf(pos.x, 8.0, maxf(vp.x - msz.x - 8.0, 8.0))
	pos.y = clampf(pos.y, 8.0, maxf(vp.y - msz.y - 8.0, 8.0))
	meter.position = pos

func _distance_ft() -> float:
	## Real distance on the court, in feet, straight from the rim.
	return player_pos.distance_to(RIM) / Court.PX_PER_FT

# Remove only the matching trick caption; never erase a newer shot verdict.
func _show_trick_caption(caption: String) -> void:
	trick_caption_token += 1
	var token := trick_caption_token
	lbl_mid.text = caption
	lbl_mid.modulate = Color(0.6, 0.86, 1.0)
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(lbl_mid) and trick_caption_token == token and lbl_mid.text == caption:
			lbl_mid.text = ""
	)

func _post_tap() -> void:
	if session_over or solo_loose or charging or dunk_phase != "" or ball_live:
		return
	posting = not posting
	if posting:
		var hx: float = RIM.x - player_pos.x
		if absf(hx) > 1.0:
			facing = -signf(hx)
		# BACK DOWN: si entra nel post con un passo di spalle, verso il ferro
		player_pos += (RIM - player_pos).normalized() * 34.0
		player_pos.x = clampf(player_pos.x, -Court.COURT_W * 0.5 + 40.0, Court.COURT_W * 0.5 - 40.0)
		player_pos.y = clampf(player_pos.y, -Court.COURT_H * 0.5 + 40.0, Court.COURT_H * 0.5 - 40.0)
		lbl_mid.text = "POST"
		lbl_mid.modulate = Color(0.98, 0.78, 0.26)
		if not bool(Game.profile.get("post_hint_solo", false)):
			Game.profile["post_hint_solo"] = true
			Events.toast.emit("POST: TIRA = fade · TRICK = drop step")

func _do_trick() -> void:
	if session_over or solo_loose or charging or dunk_phase != "" or ball_live or euro_t > 0.0:
		return
	# EUROSTEP: corri verso il ferro entro 14 ft e TRICK diventa il passo
	# laterale a due tempi (con chiusura a schiacciata/layup automatica).
	var to_rim: Vector2 = RIM - player_pos
	var mv_e: Vector2 = joystick.output if joystick != null else Vector2.ZERO
	if to_rim.length() / Court.PX_PER_FT < 14.0 and mv_e.dot(to_rim.normalized()) > 0.50:
		euro_t = 0.52
		euro_finish = true
		var rn: Vector2 = to_rim.normalized()
		euro_side = Vector2(-rn.y, rn.x)
		if mv_e.dot(euro_side) < 0.0:
			euro_side = -euro_side
		hand_left = not hand_left
		facing = 1.0
		Sfx.squeak(not outdoor)
		_show_trick_caption("EUROSTEP")
		return
	# POST: TRICK = DROP STEP, identico al match: scatto attorno al
	# difensore (qui fantasma) verso il ferro, cambio mano, si esce dal post.
	if posting:
		var hr: Vector2 = (RIM - player_pos).normalized()
		var sd: Vector2 = Vector2(-hr.y, hr.x)
		if sd.dot(Vector2(facing, 0)) < 0.0:
			sd = -sd
		player_pos += sd * 95.0 + hr * 40.0
		var m := 40.0
		player_pos.x = clampf(player_pos.x, -Court.COURT_W * 0.5 + m, Court.COURT_W * 0.5 - m)
		player_pos.y = clampf(player_pos.y, -Court.COURT_H * 0.5 + m, Court.COURT_H * 0.5 - m)
		hand_left = not hand_left
		posting = false
		if absf(hr.x) > 0.2:
			facing = signf(hr.x)
		trick_kind = "dropstep"
		trick_t = 0.45
		Sfx.squeak(not outdoor)
		_drain_energy(-0.5)
		_show_trick_caption("DROP STEP")
		return
	# Same joystick mapping as the match: TRICK + stick direction.
	var mv: Vector2 = joystick.output if joystick else Vector2.ZERO
	if mv.length() < 0.25:
		trick_kind = "hand_switch"
		hand_left = not hand_left
	elif mv.y > 0.35:
		trick_kind = "hand_switch"
		hand_left = not hand_left
	elif mv.x < -0.35:
		trick_kind = "stepback"
		var away: Vector2 = (player_pos - RIM).normalized()
		player_pos += away * 70.0
		var m := 40.0
		player_pos.x = clampf(player_pos.x, -Court.COURT_W * 0.5 + m, Court.COURT_W * 0.5 - m)
		player_pos.y = clampf(player_pos.y, -Court.COURT_H * 0.5 + m, Court.COURT_H * 0.5 - m)
	elif mv.y < -0.35:
		trick_kind = "behind"
		hand_left = not hand_left
		if absf(mv.x) > 0.15:
			facing = signf(mv.x)
	else:
		trick_kind = "crossover"
		hand_left = not hand_left
		if absf(mv.x) > 0.15:
			facing = signf(mv.x)
	trick_t = 0.45
	Sfx.squeak(not outdoor)
	_drain_energy(-0.5)
	_show_trick_caption({"crossover": "TRICK", "stepback": "STEPBACK",
		"behind": "BEHIND THE BACK", "hand_switch": "HAND SWITCH",
		"hesi": "HESITATION", "dropstep": "DROP STEP"}.get(trick_kind, "MOVE"))

## DOPPIO TAP sullo schermo (meta' destra) = SPIN MOVE, come in partita.
var _spin_tap_ms := -100000
var _last_touch_ms := -100000

func _input(e: InputEvent) -> void:
	if locker_menu_open:
		return
	if first_person != null and e is InputEventKey and e.pressed and not e.echo and first_person._desktop_mouse():
		if e.keycode == KEY_G and not talking and locker_button != null and locker_button.visible:
			_open_training_locker()
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_F and not talking and cone_button != null and cone_button.visible:
			_cone_action()
			get_viewport().set_input_as_handled()
			return
	if first_person_on:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E and not talking and talk_button != null and talk_button.visible and first_person._desktop_mouse():
			_talk_to_nearby()
			get_viewport().set_input_as_handled()
		return # Empty-space drags belong to free look, not double-tap spin.
	# Come in partita: _input vede il doppio tap PRIMA della GUI.
	var pressed: bool = (e is InputEventScreenTouch and e.pressed) \
		or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if not pressed:
		return
	var now_ms: int = Time.get_ticks_msec()
	if e is InputEventScreenTouch:
		_last_touch_ms = now_ms
	elif now_ms - _last_touch_ms < 80:
		return   # mouse sintetico del tocco: non contarlo due volte
	var vp := get_viewport().get_visible_rect().size
	if e.position.x < vp.x * 0.5:
		return
	if now_ms - _spin_tap_ms < 300:
		_spin_tap_ms = -100000
		_try_spin()
	else:
		_spin_tap_ms = now_ms

func _try_spin() -> void:
	# Stessa famiglia dei trick da pulsante: giro su se stessi, palla che
	# avvolge il corpo (Avatar pose "spin"), scatto in avanti.
	if session_over or solo_loose or charging or dunk_phase != "" or ball_live or trick_t > 0.0:
		return
	trick_kind = "spin"
	trick_t = 0.80
	Sfx.squeak(not outdoor)
	hand_left = not hand_left
	player_pos.x = clampf(player_pos.x + facing * 55.0,
		-Court.COURT_W * 0.5 + 40.0, Court.COURT_W * 0.5 - 40.0)
	_drain_energy(-0.5)
	_show_trick_caption("SPIN MOVE")

func can_dunk() -> bool:
	if hc_mode:
		return false       # nella sfida si vince solo col GREEN, niente scorciatoie
	if _distance_ft() > DUNK_FT:
		return false
	return float(Game.profile.get("energy", 10)) > 1.0

## ── HALF-COURT GREEN CHALLENGE ──────────────────────────────────────
## La sfida ha un INIZIO (bottone) e una FINE (tempo scaduto): dal pannello
## risultati si riprova o si torna al tiro libero. Mai "spegnerla" a metà.
func _toggle_hc() -> void:
	if hc_mode:
		Events.toast.emit("Sfida in corso! Finisci i 60 secondi!")
		return
	# PRIMO tap: il quadratino si APRE sempre, anche col pallone in giro.
	if not hc_expanded:
		_hc_expand()
		return
	# SECONDO tap: la sfida parte e resetta TUTTO (anche il tiro in corso).
	hc_mode = true
	hc_greens = 0
	makes = 0
	attempts = 0
	streak = 0
	hot = false
	session_score = 0
	session_over = false
	shot_anim = 0.0
	charging = false
	charge = 0.0
	trick_t = 0.0
	pump_t = 0.0
	fade_t = 0.0
	dunk_phase = ""
	ball_live = false
	ball_settled = 0.0
	ball_ghost_rim = false
	through_rim = false
	solo_loose = false
	ball_recall = false
	_pick_ok = false
	lbl_mid.text = ""
	session_left = HC_SECONDS
	Events.toast.emit(("SFIDA METÀ CAMPO: 60 secondi, contano solo i GREEN" if Loc.lang == "it" else "HALF-COURT CHALLENGE: 60 seconds, only GREENS count"))
	_hc_teleport()
	hc_expanded = false
	_hc_collapse()

## La sfida è una modalità skill pura: zero consumo di energia, altrimenti
## chi si allena sui green si ritrova senza gambe per il resto della carriera
## (e il dunk, che richiede energia, spariva da tutti i court).
func _drain_energy(v: float) -> void:
	if hc_mode or pregame_warmup:
		return
	Game.add_energy(v)

func _hc_teleport() -> void:
	## Spot casuale oltre la linea di metà campo: da lì la banda verde è
	## una fessura, e la distanza è la difficoltà della sfida.
	# box SPAWN VISIBILE: sempre dentro lo schermo, sempre oltre metà campo
	# e sempre oltre l'arco (36ft+): posizione leggibile e green sempre valido
	player_pos = Vector2(randf_range(-380.0, -260.0), randf_range(-220.0, 220.0))
	facing = 1.0
	# la camera SALTA subito sul giocatore: zero secondi col nome tagliato
	if has_meta("cam"):
		var cam: Camera2D = get_meta("cam")
		cam.position.x = CourtStage.m_project(player_pos, Court.COURT_H).x
	ball_live = false
	ball_settled = 0.0
	ball_ghost_rim = false
	through_rim = false

func _recall_ball() -> void:
	## PRENDI: la palla vola da sola nelle mani — niente corsa a recuperarla.
	if not ball_live:
		_pickup_loose()
		return
	ball_recall = true
	solo_loose = false     # la palla e' MIA dal tocco: il tasto torna SHOOT
	_recall_t = 0.0
	_recall_from = ball_pos
	_recall_h = ball_h


func _pickup_loose() -> void:
	## Ho ripreso la palla da terra: si riparte, e si tira da dove voglio.
	solo_loose = false
	ball_live = false
	ball_settled = 0.0
	ball_ghost_rim = false
	through_rim = false
	_pick_ok = false
	Events.popup.emit("PALLA!", player_pos + Vector2(0, -70),
		Color(1.0, 0.82, 0.35), false)


func _shoot_down() -> void:
	if not ball_live and layup_left <= 0.0:
		layup_shot = false
		fp_layup_tracking = false
	if dunk_phase == "rise":
		_dunk_tap()
		return
	if shot_anim > 0.0 or layup_left > 0.0 or dunk_phase != "":
		return
	if solo_loose:
		Events.toast.emit(("Raggiungi la palla per raccoglierla" if Loc.lang == "it" else "Reach the ball to pick it up"))
		return
	if ball_recall:
		# A team-mate is returning the rebound: wait until it reaches you.
		return
	if not hc_mode and not posting and _distance_ft() <= DUNK_FT and float(Game.profile.get("energy", 10)) <= 1.0:
		energy_warning.show_warning()
	if can_dunk() and not posting:
		_start_dunk()
		return
	if not hc_mode and not posting and _distance_ft() < 8.0 and player_pos.x <= RIM.x + 8.0:
		layup_left = 0.80
		facing = 1.0
		return
	charging = true
	charge = 0.0
	ideal = clampf(0.42 + _distance_ft() * 0.012, 0.42, 0.78)
	# The green band tightens with distance and matches the scoring windows.
	var w: Dictionary = ShotSystem.shot_windows(_distance_ft(), hot, Game.shot_skill(_distance_ft()))
	meter.perfect_window = float(w["perfect"])
	meter.good_window = float(w["good"])
	# FADEAWAY: levetta INDIETRO mentre carichi -> schienata (stile Kobe):
	# il tiro è più difficile (finestra stretta) ma la mossa è tua.
	fade_pending = false
	var mv_f: Vector2 = joystick.output if joystick != null else Vector2.ZERO
	if mv_f.dot((player_pos - RIM).normalized()) > 0.40 and _distance_ft() > 8.0:
		fade_pending = true
		meter.perfect_window = float(w["perfect"]) * 0.72
		meter.good_window = float(w["good"]) * 0.85

func _release_layup() -> void:
	# Use the normal shot accounting, then send the ball from the raised hand
	# to the glass. The board collision redirects it toward the hoop.
	charging = true
	ideal = 0.5
	var made: bool = randf() < lerpf(0.55, 0.90, float(Game.attr_eff("close")) / 99.0)
	charge = ideal if made else ideal + 1.0
	_family_tag = "LAYUP"
	_shoot_up()
	layup_shot = true
	fp_layup_tracking = first_person_on
	fp_layup_track_time = 0.0
	ball_pos = player_pos + Vector2(64.0 * Game.height_factor() * 0.38, 0.0)
	if first_person_on:
		ball_pos.x = minf(ball_pos.x, RIM.x - 22.0)
	ball_h = 64.0 * Game.height_factor() * 0.95 + 45.0
	var target: Vector2 = RIM + Vector2(_backboard_ball_plane() + 16.0 if first_person_on else 55.0, 0.0)
	var duration := 0.55
	ball_vel = (target - ball_pos) / duration
	ball_vh = (RIM_HEIGHT + 25.0 - ball_h + 0.5 * GRAV * duration * duration) / duration
	layup_bank = true
	ball_ghost_rim = true

## SCHIACCIATA A TEMPO (v2.49.0, come il dunk meter di 2K27): sali, e premi
## TIRA quando la pallina dell'anello e' nel verde. A tempo la schiacciata
## e' pulita e NESSUNA difesa la tocca; fuori tempo la va a schiacciare un
## uomo che salta addosso (online) e la puo' stoppare.
func _dunk_window() -> Vector2:
	## La finestra e' l'ultimo tratto della salita, in frazione 0..1.
	var rt: float = maxf(dunk_rise_t, 0.05)
	var dunk_skill: float = float(Game.attr("dunk"))
	var window: float = lerpf(0.13, 0.21, clampf((dunk_skill - 30.0) / 69.0, 0.0, 1.0))
	return Vector2(maxf(1.0 - window / rt, 0.55), 1.0)

func _dunk_prog() -> float:
	return clampf(dunk_anim / maxf(dunk_rise_t, 0.05), 0.0, 1.0)

func _dunk_tap() -> void:
	if dunk_timed != "":
		return
	var prog: float = _dunk_prog()
	if prog < 0.45:
		return          # primo tocco troppo presto: si ignora, non si punisce
	if prog >= _dunk_window().x:
		dunk_timed = "perfect"
		Events.popup.emit("PERFECT!", player_pos + Vector2(0, -110),
			Color(0.30, 1.0, 0.45), true)
		Sfx.haptic(40)
	else:
		dunk_timed = "early"


## Dunk: drive at the rim, rise to the iron, throw it down -- then HANG there
## until the dunk button is released.
func _start_dunk() -> void:
	dunk_phase = "rise"
	dunk_physical_ball = false
	dunk_anim = 0.0
	dunk_timed = ""
	dunk_ball_t = 0.0
	want_hang = true
	shot_made = true
	# Same catalogue the scrimmage and the 1v1 use -- a windmill on the street
	# court is the same windmill as in the arena.
	dunk_style = DunkStyle.pick()
	dunk_rise_t = DunkStyle.rise_time(dunk_style)
	if first_person_on and randf() < 0.28:
		Sfx.dunk_exclamation()

func _dunk_throw() -> void:
	attempts += 1
	makes += 1
	if not pregame_warmup:
		stat_dunks += 1
		Game.profile["stat_dunks"] = stat_dunks
	if not pregame_warmup and stat_dunks % 25 == 0:
		Events.toast.emit("%d schiacciate in carriera!" % stat_dunks)
	streak += 1
	best_streak = maxi(best_streak, streak)
	net_wobble = 1.0
	if first_person_on:
		fp_make_effect.play_effect("dunk")
	Sfx.dunk_haptic()
	if court_art != null:
		court_art.net_bump(1, 1.0)
	if not pregame_warmup:
		Events.shot_taken.emit("DUNK %s" % DunkStyle.label(dunk_style), true, 2)
		Game.add_xp(SPOT_XP + 4, "solo_shots")
	_drain_energy(-1.6)
	session_score += 2
	dunk_ball_t = 0.0
	if first_person_on and not hc_mode:
		# The ball drops through the net into the same live floor physics as
		# every shot; do not replace it with a new ball on landing.
		dunk_physical_ball = true
		solo_loose = true
		_pick_ok = false
		first_floor_contact = false
		floor_pickup_delay = 0.0
		_shot_ms = int(Time.get_ticks_msec())
		ball_pos = RIM
		ball_h = RIM_HEIGHT - 12.0
		ball_vel = Vector2.ZERO
		ball_vh = -110.0
		ball_settled = 0.0
		ball_live = true
		ball_ghost_rim = true
		through_rim = true
	# VERDETTO DEL TEMPO: al campetto non c'e' nessuno che stoppa, quindi la
	# schiacciata va sempre dentro — ma solo quella a tempo e' "pulita".
	if dunk_timed == "":
		dunk_timed = "late"
	lbl_mid.text = ("PERFECT!  " if dunk_timed == "perfect" else "") \
		+ "%s!  x%d" % [DunkStyle.label(dunk_style), streak]
	lbl_mid.modulate = Color(1.0, 0.75, 0.25) if dunk_timed == "perfect" \
		else Color(0.95, 0.88, 0.70)
	if dunk_timed == "perfect" and not pregame_warmup:
		Game.add_xp(3, "solo_shots")

func _drop_from_rim() -> void:
	if dunk_phase == "hang":
		dunk_phase = "drop"
		dunk_anim = 0.0
		Sfx.haptic(30)

func _shoot_up() -> void:
	# Dunk button release: stop hanging and come down (or skip the hang if the
	# finger was already off while rising).
	if dunk_phase == "rise":
		# Keep hanging when we reach the rim even if the tap was short.
		return
	if dunk_phase == "hang":
		_drop_from_rim()
		return
	if not charging:
		return
	var had_fade := fade_pending
	if fade_pending:
		_family_tag = "FADEAWAY"
		fade_t = 0.75
		fade_dir = (player_pos - RIM).normalized()
		fade_pending = false
	if session_over:
		charging = false
		return
	# A quick TAP sells a pump fake everywhere, solo courts included.
	if charge < 0.17 and dunk_phase == "":
		charging = false
		charge = 0.0
		pump_t = 0.35
		if meter:
			meter.charge = 0.0
		return
	charging = false
	attempts += 1
	# FADE DA POST: hop indietro, il tiro parte "andando via". Sotto i 9ft
	# la famiglia diventa HOOK, oltre FADEAWAY (stessa soglia del match).
	_family_tag = ""
	if posting:
		# la soglia HOOK/FADE si misura PRIMA dell'hop (come in partita,
		# dove l'hop e' solo velocita': la distanza al rilascio e' quella)
		_family_tag = "HOOK!" if _distance_ft() < 9.0 else "FADEAWAY!"
		posting = false
		var away: Vector2 = player_pos - RIM
		if away.length() > 1.0:
			player_pos += away.normalized() * 46.0

	var w: Dictionary = ShotSystem.shot_windows(_distance_ft(), hot, Game.shot_skill(_distance_ft()))
	var pw: float = meter.perfect_window if had_fade else float(w["perfect"])
	var gw: float = meter.good_window if had_fade else float(w["good"])
	var err: float = absf(charge - ideal)
	var timing: float
	var verdict: String
	var verdict_col: Color
	var zone: String
	if err <= pw:
		zone = "green"
		timing = 1.0; verdict = "PERFECT"; verdict_col = Color(0.35, 1.0, 0.45)
		Sfx.haptic(50)
		Events.popup.emit("GREEN!", player_pos + Vector2(0, -95), Color(0.3, 1.0, 0.45), true)
	elif err <= gw:
		zone = "yellow"
		timing = 0.66; verdict = "GOOD"; verdict_col = Color(0.95, 0.85, 0.30)
	else:
		zone = "red"
		timing = 0.18
		verdict = "EARLY" if charge < ideal else "LATE"
		verdict_col = Color(1.0, 0.45, 0.38)

	var ft: float = _distance_ft()
	if first_person_on and layup_left <= 0.0 and zone == "green":
		fp_make_effect.play_effect("green")
	var skill: float = float(Game.attr_eff("three" if ft > Court.THREE_FT else ("mid" if ft > 15.0 else "close")))
	var base: float
	if ft <= 5.0:
		base = lerpf(0.55, 0.88, skill / 99.0)
	elif ft <= 15.0:
		base = lerpf(0.32, 0.60, skill / 99.0)
	else:
		base = lerpf(0.24, 0.56, clampf((skill - 35.0) / 60.0, 0.0, 1.0))
	if ft > Court.THREE_FT:
		var over: float = ft - Court.THREE_FT
		base -= over * 0.014 + over * over * 0.0022
	# Stessa regola del match: verde 100%, giallo 50/50, rosso MAI.
	if zone == "green":
		shot_made = true
	elif zone == "yellow":
		shot_made = randf() < 0.5
	else:
		shot_made = false

	if shot_made:
		makes += 1
		streak += 1
		if streak >= 3 and not hot:
			hot = true
			Events.popup.emit("ON FIRE!", player_pos, Color(1.0, 0.55, 0.15), true)
		best_streak = maxi(best_streak, streak)
		if not pregame_warmup:
			CareerEvents.on_solo_make(streak)
			Game.add_xp(SPOT_XP, "solo_shots")
		var pts: int = 3 if _distance_ft() > Court.THREE_FT else 2
		session_score += pts
		lbl_mid.text = (_family_tag + "  " if _family_tag != "" else "") + "+%d  ·  x%d" % [pts, streak]
	else:
		if hot:
			hot = false
			Events.popup.emit("COLD", player_pos, Color(0.7, 0.75, 0.85), false)
		streak = 0
		lbl_mid.text = ""
	# RIMBALZO VIVO: dopo OGNI tiro (canestro o errore, fuori dalla Sfida
	# Meta Campo) la palla finisce a terra e aspetta il giocatore.
	if not hc_mode:
		solo_loose = true
		_pick_ok = false
		_shot_ms = int(Time.get_ticks_msec())
	# HALF-COURT CHALLENGE: conta SOLO il green da oltre la linea.
	if hc_mode:
		if zone == "green" and ft >= HC_MIN_FT:
			hc_greens += 1
			session_score = hc_greens
			if hc_greens > hc_best:
				lbl_mid.text = "GREEN %d   ·   NEW RECORD!" % hc_greens
			else:
				lbl_mid.text = "GREEN %d   ·   RECORD %d" % [hc_greens, hc_best]
		elif zone == "green":
			Events.popup.emit("TOO CLOSE!", player_pos + Vector2(0, -70), Color(1.0, 0.75, 0.2), false)
			lbl_mid.text = ("TOO CLOSE — serve da oltre la metà!" if Loc.lang == "it" else "TOO CLOSE — shoot from beyond half court!")
	lbl_mid.modulate = verdict_col
	if meter:
		meter.show_release(verdict, verdict_col)

	_drain_energy(-0.35)
	shot_anim = 0.001
	ball_from = player_pos

	var aim: Vector2
	if zone == "green":
		aim = RIM
	elif zone == "yellow":
		# GIALLO: se entra la vedi cadere DENTRO (swish); se fallisce sbatte
		# sul ferro ed esce — mai un finto canestro o un ferro muto.
		if shot_made:
			var spread: float = 3.0 if first_person_on else 12.0
			aim = RIM + Vector2(randf_range(-spread, spread), randf_range(-spread * 0.5, spread * 0.5))
		else:
			var nrm_y: Vector2 = (RIM - player_pos).normalized()
			if nrm_y.length() < 0.1:
				nrm_y = Vector2(1, 0)
			# In 3D, target the actual visible iron rather than the much wider
			# 2D sprite collision radius (which made the ball jump in mid-air).
			var iron_distance: float = randf_range(16.0, 19.0) if first_person_on else randf_range(RIM_HALF + 6.0, RIM_HALF + 12.0)
			aim = RIM + nrm_y * (-iron_distance if first_person_on else iron_distance)
	else:
		# ROSSO: mai dentro. Corto (airball davanti) o lungo (dietro).
		var away: float = signf(RIM.x - player_pos.x)
		if away == 0.0:
			away = 1.0
		if first_person_on and randf() < 0.35:
			var approach: Vector2 = (RIM - player_pos).normalized()
			if approach.length_squared() < 0.01:
				approach = Vector2.RIGHT
			aim = RIM - approach * randf_range(13.0, 18.0)
		elif charge < ideal:
			aim = RIM + Vector2(-away * randf_range(70.0, 120.0), 30.0)
		else:
			aim = RIM + Vector2(away * randf_range(50.0, 90.0), -40.0)
	_launch_ball(ball_from, aim)
	ball_ghost_rim = (zone == "green")
	fp_three_pending = ft > Court.THREE_FT and shot_made and layup_left <= 0.0

	if attempts % 12 == 0:
		SaveSystem.save_game()

## Fire the ball from `from` so its arc passes through `aim` at rim height.
## The parabola is exact (no drag), so a green release always drops in.
func _launch_ball(from: Vector2, aim: Vector2) -> void:
	ball_pos = from
	first_floor_contact = false
	floor_pickup_delay = 0.0
	ball_h = 55.0
	ball_live = true
	ball_settled = 0.0
	scored_this_shot = false
	through_rim = false
	ball_rattled = false
	rim_contact_cooldown = 0.0
	prev_h = ball_h
	prev_pos = ball_pos
	var dist: Vector2 = aim - from
	var flight: float = clampf(dist.length() / 430.0, 0.5, 1.6)
	ball_vel = dist / flight
	ball_vh = (RIM_HEIGHT - ball_h + 0.5 * GRAV * flight * flight) / flight
	ball_spin = -signf(dist.x) * 7.0

func _step_ball(delta: float) -> void:
	if rebound_helper >= 0 and rebound_helper < npcs.size() and npcs[rebound_helper]["state"] == "rebound_pickup":
		return  # the helper's hands own the ball until the pass begins
	if not ball_live or ball_recall:
		return
	var steps := 4
	var h: float = delta / float(steps)
	for _i in steps:
		rim_contact_cooldown = maxf(0.0, rim_contact_cooldown - h)
		prev_h = ball_h
		prev_pos = ball_pos
		ball_vh -= GRAV * h
		ball_pos += ball_vel * h
		ball_h += ball_vh * h
		_collide_rim()
		_collide_backboard()
		_collide_floor(h)
		_keep_ball_in_play()
	ball_spin += ball_vel.x * delta * 0.024

	if not solo_loose:
		if ball_pos.x < -1300.0 or ball_pos.x > 1300.0 \
		or ball_pos.y < -Court.COURT_H or ball_pos.y > Court.COURT_H:
			ball_live = false
		if ball_settled > 1.1:
			ball_live = false

func _keep_ball_in_play() -> void:
	# Street/warmup balls remain reachable: reflect and lose energy at the
	# boundaries instead of running offscreen and being parked at a corner.
	var edge_x: float = Court.COURT_W * 0.5 - BALL_R
	var edge_y: float = Court.COURT_H * 0.5 - BALL_R
	if absf(ball_pos.x) > edge_x:
		ball_pos.x = clampf(ball_pos.x, -edge_x, edge_x)
		ball_vel.x = -signf(ball_pos.x) * absf(ball_vel.x) * 0.38
	if absf(ball_pos.y) > edge_y:
		ball_pos.y = clampf(ball_pos.y, -edge_y, edge_y)
		ball_vel.y = -signf(ball_pos.y) * absf(ball_vel.y) * 0.38

## The ring is a circle in the court plane at rim height. Crossing down
## through its middle scores; clipping its edge clangs the iron and snaps the
## net without scoring.
func _step_net_contact(delta: float) -> void:
	# Net retains a short elastic response after the real ball exits. This
	# changes only the drawing, never the ball or rebound physics.
	if npc_net_reaction_left > 0.0:
		npc_net_reaction_left = maxf(npc_net_reaction_left - delta, 0.0)
		court_art.solo_net_contact_left = Vector2(HoopArt.net_reaction_depth(0.55 - npc_net_reaction_left), 0.0) if npc_net_reaction_left > 0.0 else Vector2(-1.0, 0.0)
	else:
		court_art.solo_net_contact_left = Vector2(-1.0, 0.0)
	if net_reaction_left <= 0.0:
		court_art.solo_net_contact = Vector2(-1.0, 0.0)
		return
	net_reaction_left = maxf(net_reaction_left - delta, 0.0)
	var elapsed: float = 0.55 - net_reaction_left
	var depth: float = HoopArt.net_reaction_depth(elapsed)
	court_art.solo_net_contact = Vector2(depth, clampf(net_entry_speed / 180.0, -1.0, 1.0)) if net_reaction_left > 0.0 else Vector2(-1.0, 0.0)

func _collide_rim() -> void:
	if ball_h <= RIM_HEIGHT and prev_h >= RIM_HEIGHT and ball_vh < 0.0:
		if not first_person_on:
			_pick_ok = true
		var span: float = prev_h - ball_h
		var f: float = 0.0 if span <= 0.0 else (prev_h - RIM_HEIGHT) / span
		var cx: float = lerpf(prev_pos.x, ball_pos.x, clampf(f, 0.0, 1.0))
		var cy: float = lerpf(prev_pos.y, ball_pos.y, clampf(f, 0.0, 1.0))
		var d: Vector2 = Vector2(cx, cy) - RIM
		var dist: float = d.length()
		# Only missed shots in the 3D preview use the visible ring's physical
		# footprint. Made shots retain their established scoring behaviour.
		var miss_3d: bool = first_person_on and not shot_made and not ball_ghost_rim
		var ring_radius: float = 0.225 / 0.016
		if dist < RIM_HALF - 6.0 and not miss_3d:
			if not through_rim:
				through_rim = true
				net_entry_speed = ball_vel.x
				net_reaction_left = 0.55
				scored_this_shot = true
				if first_person_on and fp_three_pending:
					fp_make_effect.play_effect("three")
				fp_three_pending = false
				net_wobble = 1.0
				if ball_rattled:
					Sfx.play("trial_made_rim", -2.5)
				else:
					Sfx.trial_swish()
				Sfx.haptic(35)
				if court_art != null:
					court_art.net_bump(1, 1.0)
					if court_art.has_method("rim_fx"):
						court_art.rim_fx("swish", RIM)
				ball_vh *= 0.55
				ball_vel *= 0.5
			return
		var hit_iron: bool = dist < RIM_HALF + 14.0
		if miss_3d:
			hit_iron = absf(dist - ring_radius) <= BALL_R + 2.0 and rim_contact_cooldown <= 0.0
		if hit_iron and not ball_ghost_rim:
			var nrm: Vector2 = d.normalized() if dist > 0.01 else Vector2(1, 0)
			if miss_3d:
				# Preserve the point of contact, then dissipate energy and kick
				# upward; no teleport to the old oversized 2D collision ring.
				ball_pos = Vector2(cx, cy)
				var radial_speed: float = ball_vel.dot(nrm)
				var tangent: Vector2 = ball_vel - nrm * radial_speed
				ball_vel = tangent * 0.65 + nrm * maxf(absf(radial_speed) * 0.55, 80.0)
				ball_vh = maxf(absf(ball_vh) * 0.32, 75.0)
				ball_h = RIM_HEIGHT + 0.1
				rim_contact_cooldown = 0.20
			else:
				ball_pos = RIM + nrm * (RIM_HALF + 12.0)
				ball_vel = ball_vel.bounce(nrm) * 0.5
			net_wobble = maxf(net_wobble, 0.85)
			# Only a missed shot that physically hits the outdoor ring receives
			# the supplied sample. The existing indoor and scoring sounds stay.
			ball_rattled = true
			if not shot_made and not scored_this_shot and not outdoor:
				Sfx.trial_rim_miss()
			else:
				var rim_sound := "outdoor_rim_miss" if outdoor and not shot_made and not scored_this_shot else "rim"
				Sfx.play(rim_sound, -5.0)
			if court_art != null:
				court_art.net_bump(1, 0.85)
				if court_art.has_method("rim_fx"):
					court_art.rim_fx("iron", RIM)
			ball_spin *= -0.6
			return
	# brushing the net without going through still moves it
	var d2: Vector2 = ball_pos - RIM
	if ball_h < RIM_HEIGHT and ball_h > RIM_HEIGHT - 130.0 \
	and d2.length() < RIM_HALF + 26.0:
		net_wobble = maxf(net_wobble, 0.45)
		if court_art != null:
			court_art.net_bump(1, 0.45)

## Backboard: a vertical plane just behind the rim (the court is to the left,
## so the glass sits to the right of the ring).
func _backboard_ball_plane() -> float:
	# 3D board's face touches the back of the 0.24m rim; subtract the
	# ball's 0.125m radius for the centre's collision plane.
	return (0.24 - 0.125) / 0.016 if first_person_on else 42.0

func _collide_backboard() -> void:
	var bx: float = RIM.x + _backboard_ball_plane()
	if ball_h > RIM_HEIGHT - 30.0 and ball_h < RIM_HEIGHT + 90.0:
		# Outside the sides of the board is empty space, not invisible glass.
		var within_board: bool = not first_person_on or absf(ball_pos.y - RIM.y) <= 0.90 / 0.016 + BALL_R
		if ball_pos.x > bx and ball_vel.x > 0.0 and within_board:
			ball_pos.x = bx
			if layup_bank:
				var target: Vector2 = RIM + Vector2(randf_range(-4.0, 4.0), randf_range(-6.0, 6.0)) if shot_made else RIM + Vector2(-randf_range(48.0, 65.0), randf_range(-35.0, 35.0))
				var t := 0.30
				ball_vel = (target - ball_pos) / t
				ball_vh = (RIM_HEIGHT - ball_h + 0.5 * GRAV * t * t) / t
				layup_bank = false
				ball_ghost_rim = shot_made
				Sfx.play("trial_backboard", -7.0)
				return
			Sfx.play("trial_backboard", -7.0)
			ball_vel.x = -absf(ball_vel.x) * 0.55
			ball_vel.y *= 0.8
			net_wobble = maxf(net_wobble, 0.35)
			if court_art != null and court_art.has_method("rim_fx"):
				court_art.rim_fx("iron", RIM)

func _collide_floor(step: float) -> void:
	if ball_h <= 0.0:
		ball_h = 0.0
		_pick_ok = true
		if not first_floor_contact:
			first_floor_contact = true
			# Let the first bounce be seen, even if the shooter is under it.
			floor_pickup_delay = 0.38 if first_person_on else 0.0
		if ball_vh < -60.0:
			ball_vh = -ball_vh * 0.70
			ball_vel *= 0.87
			ball_settled = 0.0
			Sfx.dribble_thud(not outdoor)
		else:
			ball_vh = 0.0
			# Time-based rolling friction and settled timer, independent of FPS
			# and of the number of collision substeps.
			ball_vel *= pow(0.25, step)
			ball_settled += step

func _end_session() -> void:
	if session_over:
		return
	session_over = true
	charging = false
	# HALF-COURT: aggiorna il record personale del profilo.
	var hc_new_record := false
	if hc_mode and hc_greens > hc_best:
		hc_best = hc_greens
		Game.profile["hc_best"] = hc_best
		hc_new_record = true
	SaveSystem.save_game()
	var p: GamePanel = GamePanel.new().build("TIME", Vector2(760, 560))
	hud_layer.add_child(p)
	var pct: int = int(round(100.0 * float(makes) / maxf(float(attempts), 1.0)))
	if hc_mode:
		p.add_text("GREEN  %d" % hc_greens, 46, Color(0.3, 1.0, 0.45))
		if hc_new_record:
			p.add_text("NEW RECORD!  (record: %d)" % hc_best, 28, Color(1, 0.88, 0.35))
		else:
			p.add_text("Record da battere:  %d" % hc_best, 24, Color(1, 1, 1, 0.8))
	else:
		p.add_text("SCORE  %d" % session_score, 46, Color(1, 0.88, 0.35))
		p.add_text("%d of %d shots made  ·  %d%%" % [makes, attempts, pct], 24)
		p.add_text("Best streak: %d" % best_streak, 22, Color(1, 1, 1, 0.7))
	p.add_text("CARRIERA · schiacciate %d · appese al ferro %d · record GREEN %d"
		% [stat_dunks, stat_hangs, hc_best], 20, Color(1, 0.85, 0.40))
	p.add_text("")
	if hc_mode:
		# Crescita organica: il punteggio finisce negli appunti, pronto da
		# incollare su WhatsApp/TikTok — è il gioco che si pubblicita da solo.
		var _share := func() -> void:
			DisplayServer.clipboard_set("🟢 %d GREEN in 60 secondi nella SFIDA METÀ CAMPO di Hoop City Life 🏀\nRiesci a battermi? Gratis, solo Android 👉 https://github.com/steph-x35/new-arena-code/releases" % hc_greens)
			Events.toast.emit("Copiato! Incollalo su WhatsApp o TikTok!")
		p.add_button("SFIDA GLI AMICI (copia messaggio)", _share, true)
	p.add_button("Riprova (60 secondi)" if hc_mode else "Shoot again (2 more minutes)", func():
		if hc_mode:
			session_left = HC_SECONDS
			hc_greens = 0
			_hc_teleport()
		else:
			session_left = SESSION_SECONDS
		session_over = false
		session_score = 0
		makes = 0
		attempts = 0
		streak = 0
		p.close(), true)
	if hc_mode:
		p.add_button("Torno a tirare", func():
			hc_mode = false
			session_left = SESSION_SECONDS
			session_over = false
			session_score = 0
			makes = 0
			attempts = 0
			streak = 0
			hot = false
			_hc_collapse()
			p.close())
	p.add_button("Leave", func(): _leave())

# ------------------------------------------------------------------ drawing
func _draw() -> void:
	if first_person_on:
		return
	_draw_graffiti()
	_draw_training_equipment()
	_draw_npcs()
	_draw_player()
	if outdoor:
		_draw_park()

func _draw_training_equipment() -> void:
	if outdoor or first_person == null or first_person.locker_doors.is_empty():
		return
	var fp = first_person
	var cabinet_world: Vector3 = fp.locker_pos
	var p := _screen(Vector2(-cabinet_world.z / fp.SCALE, cabinet_world.x / fp.SCALE))
	# Same location outside the sideline as the 3D cabinet.
	var body := Rect2(p + Vector2(-38, -91), Vector2(76, 91))
	draw_rect(body, Color(0.12, 0.15, 0.18))
	draw_rect(body.grow(-3), Color(0.25, 0.29, 0.31))
	if fp.locker_is_open:
		draw_rect(body.grow(-9), Color(0.09, 0.11, 0.13))
		draw_rect(Rect2(p + Vector2(-47, -87), Vector2(12, 83)), Color(0.31, 0.35, 0.37))
		draw_rect(Rect2(p + Vector2(35, -87), Vector2(12, 83)), Color(0.31, 0.35, 0.37))
		for cone in fp.training_cones:
			if cone.get_meta("stored"):
				var slot: int = cone.get_meta("slot")
				_draw_training_cone(p + Vector2(-20 + slot * 20, -5), 13.0)
	else:
		draw_line(p + Vector2(0, -88), p + Vector2(0, -4), Color(0.11, 0.13, 0.15), 2.0)
		for side in [-1.0, 1.0]:
			for i in 3:
				draw_line(p + Vector2(side * 20 - 7, -72 + i * 5), p + Vector2(side * 20 + 7, -72 + i * 5), Color(0.10, 0.12, 0.14), 1.5)
	for cone in fp.training_cones:
		if cone.get_meta("stored"):
			continue
		var w: Vector3 = cone.global_position
		var floor_pos := _screen(Vector2(-w.z / fp.SCALE, w.x / fp.SCALE))
		var lift: float = maxf(w.y - 0.19, 0.0) / fp.SCALE
		_draw_training_cone(floor_pos - Vector2(0, lift), 24.0)
	if fp.training_dummy != null and not fp.training_dummy.get_meta("stored"):
		var w: Vector3 = fp.training_dummy.global_position
		var floor_pos := _screen(Vector2(-w.z / fp.SCALE, w.x / fp.SCALE))
		var lift: float = maxf(w.y - 0.04, 0.0) / fp.SCALE
		_draw_training_dummy(floor_pos - Vector2(0, lift))

func _draw_training_cone(p: Vector2, h: float) -> void:
	draw_rect(Rect2(p + Vector2(-h * 0.4, -h * 0.08), Vector2(h * 0.8, h * 0.14)), Color(0.75, 0.20, 0.03))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-h * 0.33, -h * 0.08), p + Vector2(0, -h), p + Vector2(h * 0.33, -h * 0.08)]), Color(1.0, 0.35, 0.04))

func _draw_training_dummy(p: Vector2) -> void:
	var orange := Color(0.90, 0.35, 0.05)
	draw_line(p + Vector2(-18, -2), p + Vector2(18, -2), Color(0.13, 0.15, 0.17), 7.0)
	draw_line(p + Vector2(0, -5), p + Vector2(0, -70), Color(0.16, 0.18, 0.20), 5.0)
	draw_line(p + Vector2(-12, -67), p + Vector2(-28, -100), orange, 7.0)
	draw_line(p + Vector2(12, -67), p + Vector2(28, -100), orange, 7.0)
	draw_circle(p + Vector2(0, -66), 14.0, orange)
	draw_circle(p + Vector2(0, -91), 8.0, orange)

## GRAFFITI: il nome della carriera sul MURO in fondo — BIANCO E NERO,
## lettere gonfiate ma ROVINATE e trasandate: usura (la vernice si è
## consumata a chiazze) e GRAFFI netti che attraversano le lettere.
## Più piccolo del bubble candy che c'era prima. Deterministico sul nome.
const GRAF_FILL := Color(0.92, 0.92, 0.90)    # BIANCO sporco: vernice sbiadita
const GRAF_LINE := Color(0.06, 0.06, 0.07)    # NERO: contorno consumato
const GRAF_OVERLAP := 0.78                    # le lettere si SOPRAPPPONGONO

func _draw_graffiti() -> void:
	if not outdoor:
		return
	var tag: String = String(Game.profile.get("name", "")).to_upper().strip_edges()
	if tag == "":
		return
	var base: Vector2 = _screen(Vector2(0.0, -Court.COURT_H * 0.5))
	base.y -= 52.0
	var f: Font = ThemeDB.fallback_font
	var size := 42
	var widths: Array = []
	var total := _graf_measure(tag, f, size, widths)
	if total > 470.0:
		size = int(42.0 * 470.0 / total)
		widths = []
		total = _graf_measure(tag, f, size, widths)
	# 1) NUBE grigia spenta dietro il piece: il muro che sbuca dove la
	#    vernice si è consumata
	for k in 5:
		var hx := float(abs(hash(tag + "n" + str(k))))
		draw_circle(Vector2(base.x + (hx * 0.0000001 - 0.5) * total * 0.9,
			base.y - 16.0 + fmod(hx * 0.0000003, 22.0) - 11.0),
			22.0 + fmod(hx * 0.000002, 12.0), Color(0.58, 0.58, 0.60, 0.28))
	var x := -total * 0.5
	for i in tag.length():
		var ch := tag[i]
		var h1 := float(abs(hash(ch + str(i))))    # pseudo-random STABILE
		var rot := fmod(h1 * 0.00000013, 0.20) - 0.10
		var dy := fmod(h1 * 0.0000007, 11.0) - 5.5
		var cw: float = widths[i]
		draw_set_transform(Vector2(base.x + x + cw * 0.5, base.y + dy), rot, Vector2(1.0, 1.06))
		var half := Vector2(-cw * 0.5, 0)
		# 2) CONTORNO nero spesso ma ROVINATO: 10 passate, alcune sconnesse
		for k in 10:
			var a := TAU * float(k) / 10.0
			var wob: float = 3.6 + (0.9 if k % 3 == 0 else 0.0)
			draw_string(f, half + Vector2(cos(a), sin(a)) * wob,
				ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, GRAF_LINE)
		# 3) RIEMPIMENTO bianco sporco, gonfio
		for k in 6:
			var a := TAU * float(k) / 6.0
			draw_string(f, half + Vector2(cos(a), sin(a)) * 1.9,
				ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, GRAF_FILL)
		draw_string(f, half, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, GRAF_FILL)
		# 4) USURA: chiazze trasparenti, la vernice consumata dagli anni
		for k in 2:
			var h2 := float(abs(hash(ch + "w" + str(i) + str(k))))
			var ux: float = half.x + 2.0 + fmod(h2 * 0.0000009, maxf(cw - 6.0, 2.0))
			var uy: float = -size * (0.55 + fmod(h2 * 0.0000004, 0.30))
			draw_rect(Rect2(ux, uy, 5.0 + fmod(h2 * 0.000002, 9.0),
				4.0 + fmod(h2 * 0.000003, 7.0)), Color(0.45, 0.45, 0.47, 0.30))
		# 5) GRAFFI: segni netti che attraversano la lettera
		for k in 3:
			var h3 := float(abs(hash(ch + "s" + str(i) + str(k))))
			var gx: float = half.x + 1.0 + fmod(h3 * 0.0000007, maxf(cw - 2.0, 2.0))
			var gy: float = -size * (0.25 + fmod(h3 * 0.0000005, 0.45))
			var ga: float = fmod(h3 * 0.00000011, 1.2) - 0.6
			var gl: float = 6.0 + fmod(h3 * 0.000002, 9.0)
			draw_line(Vector2(gx, gy), Vector2(gx + cos(ga) * gl, gy + sin(ga) * gl),
				Color(0.10, 0.10, 0.11, 0.55), 1.6)
		x += cw * GRAF_OVERLAP
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Larghezze per lettera + totale (il graffiti avanza lettera per lettera).
func _graf_measure(tag: String, f: Font, size: int, out: Array) -> float:
	var total := 0.0
	for i in tag.length():
		var cw: float = f.get_string_size(tag[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 6.0
		out.append(cw)
		total += cw
	return total

## Primo piano del parco: panchine e cestini lungo il bordo in basso,
## disegnati come se fossero vicino alla telecamera.
func _draw_park() -> void:
	## La fascia d'erba VERA sta qui: sotto il bordo vicino del campo
	## (schermo y ~192, il bordocampo finisce ~187) fino al fondo schermo
	## (~306). Le vecchie panchine stavano a y=700: mai state sullo schermo!
	## Copriamo tutto il pan orizzontale della camera (x -1060..1060).
	var g_top := 192.0
	var g_bot := 334.0
	var tt: float = Time.get_ticks_msec() / 1000.0
	# base a due tonalita' sovrapposte: niente piu' tinta unica
	draw_rect(Rect2(-1060.0, g_top, 2120.0, g_bot - g_top), Color(0.27, 0.42, 0.21))
	draw_rect(Rect2(-1060.0, g_top + 34.0, 2120.0, g_bot - g_top - 34.0),
		Color(0.24, 0.40, 0.20))
	# bordo scuro di transizione col campo
	draw_rect(Rect2(-1060.0, g_top, 2120.0, 5.0), Color(0.17, 0.29, 0.15))
	# chiazze disomogenee di verde: il prato vero non e' piatto
	for k in 44:
		var hx := float(abs(hash("patch" + str(k))))
		var px2: float = -1050.0 + fmod(hx * 0.0000001, 2100.0)
		var py2: float = g_top + 8.0 + fmod(hx * 0.0000003, g_bot - g_top - 12.0)
		var tone: Color = Color(0.20 + fmod(hx, 5.0) * 0.018,
			0.36 + fmod(hx, 7.0) * 0.02, 0.16 + fmod(hx, 3.0) * 0.012, 0.60)
		draw_circle(Vector2(px2, py2), 8.0 + fmod(hx * 0.000002, 16.0), tone)
	# CIUFFI: 160 tufts da 3 fili, un terzo ONDEGGIA col vento, il resto fermo
	for k in 160:
		var hb := float(abs(hash("blade" + str(k))))
		var bx2: float = -1050.0 + fmod(hb * 0.0000001, 2100.0)
		var by2: float = g_top + 14.0 + fmod(hb * 0.0000004, g_bot - g_top - 16.0)
		var hgt: float = 6.0 + fmod(hb * 0.000003, 7.0)
		var lean2: float = fmod(hb * 0.0000005, 3.0) - 1.5
		var col2: Color = Color(0.29 + fmod(hb, 6.0) * 0.022,
			0.45 + fmod(hb, 4.0) * 0.022, 0.20 + fmod(hb, 3.0) * 0.014)
		for b in 3:
			var sway: float = 0.0
			if fmod(hb * 0.0000001, 3.0) < 1.0:      # un ciuffo su tre ondeggia
				sway = sin(tt * 1.7 + bx2 * 0.05 + float(b)) * 2.0
			draw_line(Vector2(bx2 + float(b) * 2.6 - 2.6, by2),
				Vector2(bx2 + float(b) * 2.6 - 2.6 + lean2 + sway, by2 - hgt + float(b)),
				col2, 1.4)
	# HALLOWEEN: zucche ai piedi delle panchine e dei cestini, ragnatela sullo
	# schienale, pipistrelli sopra il muro. Poche, ai bordi del campo: il
	# campo resta campo.
	if Spooky.active():
		_draw_spooky_park(tt, g_top, g_bot)

	# DUE panchine distanziate, DAVANTI a chi guarda (sempre in campo visivo
	# quando la camera e' ferma: x -330 / +330, vista +/-615)
	for bx in [-330.0, 330.0]:
		var by := 302.0
		# ombra a terra
		draw_rect(Rect2(bx - 70.0, by - 3.0, 140.0, 6.0), Color(0.13, 0.22, 0.11, 0.5))
		# gambe metalliche
		draw_rect(Rect2(bx - 56.0, by - 26.0, 8.0, 26.0), Color(0.30, 0.30, 0.34))
		draw_rect(Rect2(bx + 48.0, by - 26.0, 8.0, 26.0), Color(0.30, 0.30, 0.34))
		# seduta: due listelli di legno
		draw_rect(Rect2(bx - 66.0, by - 34.0, 132.0, 8.0), Color(0.58, 0.42, 0.26))
		draw_rect(Rect2(bx - 66.0, by - 25.0, 132.0, 7.0), Color(0.52, 0.37, 0.22))
		# schienale: due listelli + montanti
		draw_rect(Rect2(bx - 66.0, by - 62.0, 132.0, 8.0), Color(0.58, 0.42, 0.26))
		draw_rect(Rect2(bx - 66.0, by - 52.0, 132.0, 7.0), Color(0.52, 0.37, 0.22))
		draw_rect(Rect2(bx - 58.0, by - 62.0, 7.0, 30.0), Color(0.42, 0.30, 0.18))
		draw_rect(Rect2(bx + 51.0, by - 62.0, 7.0, 30.0), Color(0.42, 0.30, 0.18))
	# due cestini ai bordi (visibili quando la camera scorre)
	for tx in [-720.0, 720.0]:
		var ty := 306.0
		draw_rect(Rect2(tx - 20.0, ty - 50.0, 40.0, 50.0), Color(0.16, 0.30, 0.22),
			false, 0.0)
		draw_polygon(PackedVector2Array([
			Vector2(tx - 20.0, ty - 50.0), Vector2(tx + 20.0, ty - 50.0),
			Vector2(tx + 15.0, ty), Vector2(tx - 15.0, ty)]),
			PackedColorArray([Color(0.16, 0.30, 0.22), Color(0.16, 0.30, 0.22),
				Color(0.11, 0.22, 0.16), Color(0.11, 0.22, 0.16)]))
		draw_rect(Rect2(tx - 24.0, ty - 58.0, 48.0, 10.0), Color(0.13, 0.26, 0.19))
		draw_circle(Vector2(tx + 6.0, ty - 60.0), 7.0, Color(0.65, 0.62, 0.55))
		draw_circle(Vector2(tx - 8.0, ty - 62.0), 5.0, Color(0.72, 0.70, 0.62))

## HALLOWEEN AL CAMPETTO. `tt` e' il tempo per le ali, la fascia e' quella
## d'erba fra il bordo campo e il fondo schermo.
func _draw_spooky_park(tt: float, g_top: float, g_bot: float) -> void:
	var glow: float = clampf(CourtStage.night_amount() * 1.2, 0.0, 1.0)
	var lit: bool = glow > 0.28
	# le notti di fine ottobre sono lunghe: se il gioco dice "giorno" le
	# zucche restano spente, ma sono li'.
	var y: float = g_top + 96.0
	# gruppo di zucche accanto a ogni panchina, e due vicino ai cestini
	for bx in [-424.0, -236.0, 424.0, 236.0]:
		Spooky.draw_pumpkin(self, Vector2(bx, y), 15.0, lit, glow)
		Spooky.draw_pumpkin(self, Vector2(bx + (26.0 if bx < 0.0 else -26.0), y + 4.0),
			10.0, lit, glow)
	# due zucche grosse ai lati, sul prato davanti al campo: al centro
	# finirebbero sotto i piedi di chi gioca
	Spooky.draw_pumpkin(self, Vector2(-528.0, g_bot - 18.0), 19.0, lit, glow)
	Spooky.draw_pumpkin(self, Vector2(512.0, g_bot - 12.0), 13.0, lit, glow)
	# ragnatela sullo spigolo alto dello schienale delle due panchine
	for bx2 in [-330.0, 330.0]:
		Spooky.draw_cobweb(self, Vector2(bx2 + 66.0, 240.0), 40.0, -1.0, 1.0, 0.24)
	# PIPISTRELLI: sopra il muro, cioe' nel cielo (lo schermo sopra y -370)
	# y: la camera del campetto sta a -40 con zoom 1.04, quindi si vede fino
	# a y ~ -386 -- la fascia di cielo e' -386..-260. A -430 i pipistrelli
	# volavano fuori dallo schermo: qui stanno tutti dentro.
	# Rotta larga 1900 px, cioe' piu' dello schermo: si riavvolgono fuori
	# campo, non davanti al canestro.
	for i in 3:
		var bx3: float = fmod(tt * (34.0 + float(i) * 9.0) + float(i) * 640.0, 1900.0) - 950.0
		var by3: float = -302.0 - float(i) * 26.0 + sin(tt * 0.8 + float(i) * 2.0) * 12.0
		Spooky.draw_bat(self, Vector2(bx3, by3), 20.0 - float(i) * 3.0, tt + float(i) * 1.9)


func _draw_npcs() -> void:
	for n in npcs:
		var s: Vector2 = _screen(n["pos"])
		var h: float = 64.0 * Game.height_factor() * 0.92
		var kind := Avatar.IDLE
		var amount := 0.0
		if n["state"] == "wait" or n["state"] == "relocate":
			kind = Avatar.DRIBBLE
		elif n["state"] == "chat" or n["state"] == "rest":
			kind = Avatar.IDLE
		elif n["state"] == "windup":
			kind = Avatar.SHOOT
			amount = smoothstep(0.0, 1.0, clampf(float(n["t"]) / float(n.get("shot_duration", 0.6)), 0.0, 1.0))
		elif n["state"] == "shoot":
			kind = Avatar.SHOOT
			amount = 1.0 - smoothstep(0.12, 0.60, clampf(float(n["t"]), 0.0, 1.0))
		elif bool(n.get("moving", false)):
			kind = Avatar.RUN
		if n["state"] == "rest" and not outdoor:
			# The same detailed avatar, compressed at the hips onto the floor.
			var seat_xf := Transform2D(0.0, Vector2.ONE, 0.0, s) * Transform2D(0.0, Vector2(1.0, 0.68)) * Transform2D(0.0, Vector2.ONE, 0.0, -s)
			Avatar.draw_body(self, s, h, float(n.get("face", 1.0)), Avatar.pose(Avatar.IDLE, dribble_t), n["look"], false, false, true, BALL_R, seat_xf)
			draw_line(s + Vector2(-10, -3), s + Vector2(18, -3), Color(0.15, 0.16, 0.22), 7.0)
			var phone := Rect2(s + Vector2(12, -25), Vector2(9, 14))
			draw_rect(phone, Color(0.07, 0.08, 0.10))
			draw_rect(phone.grow(-1.5), Color(0.38, 0.55, 0.63))
			draw_circle(phone.position + Vector2(4.5, 12.0), 0.8, Color.WHITE)
		else:
			var npc_face: float = signf(LEFT_RIM.x - Vector2(n["pos"]).x) if n["state"] in ["windup", "shoot"] else float(n.get("face", -1.0))
			Avatar.draw_body(self, s, h, npc_face,
				Avatar.pose(kind, dribble_t, amount, "", bool(n.get("moving", false))),
				n["look"], n["state"] in ["wait", "relocate"])
		if bool(n.get("ankle", false)) and n["state"] != "rest":
			draw_line(s + Vector2(5, -5), s + Vector2(10, -5), Color(0.87, 0.87, 0.90), 3.0)
		if n["state"] == "windup":
			var progress: float = smoothstep(0.0, 1.0, clampf(float(n["t"]) / float(n.get("shot_duration", 0.6)), 0.0, 1.0))
			_draw_ball_at(s + Vector2(-h * 0.18, -lerpf(h * 0.70, h * 1.12, progress)), BALL_R)
		elif n["state"] == "shoot":
			var t: float = clampf(n["t"], 0.0, 1.0)
			var from: Vector2 = s + Vector2(-h * 0.18, -h * 1.12)
			var rim_s: Vector2 = _screen(LEFT_RIM) + Vector2(0.0, -RIM_HEIGHT)
			var bp: Vector2 = from.lerp(rim_s, t)
			bp.y -= sin(t * PI) * 150.0
			_draw_ball_at(bp, BALL_R)

		elif n["state"] == "fall":
			var t: float = clampf(float(n["t"]) / 0.9, 0.0, 1.0)
			var floor_pos: Vector2 = _screen(n["target"])
			var from_rim: Vector2 = _screen(LEFT_RIM) + Vector2(0, -RIM_HEIGHT)
			var bounce: float = sin(clampf((t - 0.65) / 0.35, 0.0, 1.0) * PI) * 28.0
			_draw_ball_at(from_rim.lerp(floor_pos - Vector2(0, BALL_R), minf(t / 0.65, 1.0)) - Vector2(0, bounce), BALL_R)
		elif n["state"] == "chase":
			_draw_ball_at(_screen(n["target"]) - Vector2(0, BALL_R), BALL_R)

func _draw_player() -> void:
	var base := player_pos
	# Constant size anywhere on the floor: no perspective shrink.
	var h: float = 64.0 * Game.height_factor()

	var kind := Avatar.IDLE
	var amount := 0.0
	var phase: float = dribble_t
	var draw_base: Vector2 = base
	var lift := 0.0
	var carry: bool = true
	# Dunk pose from the shared catalogue, so the street court plays the same
	# slams as the arena. Empty for every other animation.
	var slam: Dictionary = {}
	var hang_pivot := Vector2.ZERO   # labbro del ferro SUL LATO DEL GIOCATORE
	var hang_theta := 0.0            # angolo del pendolo (corpo rigido che oscilla)
	var hang_body := false           # true = il corpo si disegna nel pendolo
	var hang_one := false            # appeso con UNA mano (slam a una mano)
	var hang_feet_off := Vector2.ZERO  # piedi rispetto alle mani (braccio standard)

	if dunk_phase != "":
		var rim_x: Vector2 = RIM - Vector2(20.0, 0.0)
		# Feet lift that puts the outstretched hand ON the iron: the same
		# DunkStyle.REACH the pose and the ball are built from.
		var hang_lift: float = maxf(RIM_HEIGHT - h * DunkStyle.REACH, 0.0)
		match dunk_phase:
			"rise":
				var f: float = clampf(dunk_anim / maxf(dunk_rise_t, 0.05), 0.0, 1.0)
				lift = sin(f * PI * 0.5) * hang_lift
				draw_base = player_pos.lerp(rim_x, smoothstep(0.0, 0.62, f))
				kind = Avatar.DUNK
				amount = f
				carry = true
				slam = DunkStyle.sample(dunk_style, f)
			"hang":
				# APPESO DRETTO, DI FRONTE: il giocatore attacca guardando
				# il canestro (verso destra per lui) e aggancia il LABBRO
				# DEL FERRO SUL SUO LATO (sinistro sullo schermo). Corpo
				# frontale (mai di schiena), braccia alla LUNGHEZZA STANDARD
				# del disegno, UNA mano se lo slam era a una mano, DUE se a
				# due. Ondulazione: tutto il corpo ruota appena attorno alle
				# mani (pendolo rigido, angolo piccolo).
				var bend_now: float = clampf(court_art.rim_bend[1], 0.0, 1.0)
				var ramp: float = clampf(hang_swing_t / 0.6, 0.0, 1.0)
				hang_one = not bool(DunkStyle.sample(dunk_style, 1.0).get("both", false))
				var hd: float = -1.0 if hand_left else 1.0
				# PUNTI DI PRESA SUL FERRO ROSSO (mai sulla retina):
				# UNA mano: la mano forte si apre di 0.139h dalla linea dei
				# piedi — il pivot la COMPENSA, cosi' la mano cade sempre
				# dentro la banda del ferro (destra: -22 come prima, bene;
				# sinistra: pivot a 0, mano a -11, dentro il ferro).
				# DUE mani: convergono sul tubo leggermente PIU' SU, nel
				# rosso del ferro (prima erano basse, sulla retina).
				if hang_one:
					hang_pivot = _rim_screen() + Vector2(-11.0 - hd * h * 0.139,
						22.0 * HoopArt.RIM_SQUASH + bend_now * 5.0)
				else:
					hang_pivot = _rim_screen() + Vector2(-17.0,
						22.0 * HoopArt.RIM_SQUASH * 0.9 + bend_now * 6.0)
				hang_theta = sin(hang_swing_t * 2.0) * 0.10 * ramp
				hang_body = true
				# Le mani stanno 1.20h sopra la linea dei piedi; il corpo
				# AFFONDA un filo mentre il ferro cede (peso + gravita').
				hang_feet_off = Vector2(0.0, h * (1.20 + 0.05 * bend_now))
				if hang_one:
					hang_feet_off.x = -hd * h * 0.06
				lift = _screen(rim_x).y - (hang_pivot.y + hang_feet_off.y)
				hang_lift_now = lift
				draw_base = rim_x
				kind = Avatar.REACH
				amount = 1.0
				carry = false
			"drop":
				var f: float = clampf(dunk_anim / 0.5, 0.0, 1.0)
				draw_base = rim_x.lerp(player_pos, f)
				lift = (1.0 - f) * maxf(hang_lift_now, 60.0)
				kind = Avatar.DUNK
				amount = 1.0 - f
				carry = false
				slam = DunkStyle.sample(dunk_style, 1.0)
	elif layup_left > 0.0:
		kind = Avatar.LAYUP
		amount = 1.0
		lift = sin((1.0 - layup_left / 0.80) * PI) * 45.0
		carry = not ball_live and not solo_loose
	elif shot_anim > 0.0:
		kind = Avatar.SHOOT
		amount = clampf(shot_anim / 0.16, 0.0, 1.0)
		lift = sin(clampf(shot_anim / 0.50, 0.0, 1.0) * PI) * h * 0.36
	elif pump_t > 0.0:
		# pump fake: a quick triangle rise and settle with the ball held
		kind = Avatar.SHOOT
		var k: float = 1.0 - pump_t / 0.35
		amount = 0.25 + 0.60 * (1.0 - absf(k * 2.0 - 1.0))
	elif charging:
		kind = Avatar.SHOOT
		amount = 1.0 - clampf(charge / maxf(ideal, 0.01), 0.0, 1.0) * 0.85
	elif trick_t > 0.0:
		kind = Avatar.DRIBBLE
		phase = dribble_t
		amount = trick_t / (0.80 if trick_kind == "spin" else 0.45)
	elif solo_loose or ball_live:
		# SENZA PALLA: come in citta' — si corre, o si sta fermi in piedi.
		# Niente gesto del palleggio a vuoto con la palla distante.
		kind = Avatar.RUN if joystick.output.length() > 0.06 else Avatar.IDLE
	elif posting:
		# POST UP: braccia normali come nel palleggio classico; il corpo
		# cambia davvero — gambe piegate e schiena curva (xform al draw).
		kind = Avatar.DRIBBLE
	elif joystick.output.length() > 0.06:
		kind = Avatar.DRIBBLE
		phase = dribble_t
	else:
		kind = Avatar.DRIBBLE

	# Read slightly bigger when attacking the rim or rising into a jumper.
	# Street-court height — no extra scale.

	var screen: Vector2 = _screen(draw_base) - Vector2(0.0, lift)
	# POLVERE d'atterraggio (come nei match): grande dopo uno slam.
	if dust_t > 0.0:
		var dur: float = 0.70 if dust_big else 0.45
		var kk: float = clampf(1.0 - dust_t / dur, 0.0, 1.0)
		var da: float = (1.0 - kk) * (0.65 if dust_big else 0.5)
		var spr: float = lerpf(16.0, 78.0, kk) if dust_big else lerpf(14.0, 50.0, kk)
		var low: bool = bool(Settings.get_v("lowgfx", false))
		var nn: int = (5 if dust_big else 3) if low else (10 if dust_big else 6)
		for i in nn:
			var sd: float = -1.0 if i % 2 == 0 else 1.0
			var px: float = screen.x + sd * spr * (0.4 + 0.6 * float((i + 1) % 3) / 2.0)
			var py: float = screen.y - 6.0 - (i % 2) * (7.0 if dust_big else 5.0)
			var rr: float = lerpf(9.0, 2.5, kk) if dust_big else lerpf(7.0, 2.5, kk)
			draw_circle(Vector2(px, py), rr, Color(0.85, 0.80, 0.68, da))
	# OMBRA A TERRA (v2.49.2): una sola regola in tutto il gioco — sta sotto
	# i piedi (o sotto il ferro, in schiacciata) e RIMPICCIOLISCE mentre
	# sale. Prima cresceva con l'altezza: contro la fisica.
	var sh_world: Vector2 = draw_base
	if dunk_phase == "rise":
		sh_world = player_pos.lerp(RIM, clampf(dunk_anim / maxf(dunk_rise_t, 0.05), 0.0, 1.0))
	elif dunk_phase != "":
		sh_world = RIM
	Avatar.draw_ground_shadow(self, _screen(sh_world), h, lift, 1.0, 0.36)
	# ANELLO A TERRA (v2.49.0): la schiacciata a tempo mentre sali, il
	# contest mentre carichi il tiro. Sta sotto i piedi, segue il giocatore.
	var feet: Vector2 = _screen(draw_base)
	if not bool(Settings.get_v("lowgfx", false)):
		if dunk_phase == "rise":
			var dw: Vector2 = _dunk_window()
			Avatar.draw_dunk_ring(self, feet, h, _dunk_prog(), dw.x, dw.y, dunk_timed)
	# SCIA PALLA in volo (stessa del match): fantasmi che svaniscono.
	# Scia rimossa su richiesta utente.
	var hold_ball: bool = carry and not ball_live and not solo_loose and trick_t <= 0.0
	var walking: bool = joystick.output.length() > 0.12 and dunk_phase == "" and shot_anim <= 0.0 and not charging
	var dunk_trick := dunk_style if dunk_phase != "" else (trick_kind if trick_t > 0.0 else "")
	var po: Dictionary = Avatar.pose(kind, phase, amount, dunk_trick, walking)
	if fade_t > 0.0:
		po["lean_back"] = clampf(fade_t / 0.75, 0.0, 1.0)
	if dunk_phase == "hang":
		po["hang"] = true
		po["hang_one"] = hang_one
	po["hand"] = -1.0 if hand_left else 1.0
	po["yell"] = dunk_phase != ""
	# SPIN MOVE: la rotazione del corpo come in partita (passa di schiena
	# alla telecamera mentre gira, come lo yaw dei giocatori del match).
	if trick_t > 0.0 and trick_kind == "spin":
		po["yaw"] = clampf(1.0 - trick_t / 0.80, 0.0, 1.0)
	if pump_t > 0.0:
		po["fake"] = true
	if not slam.is_empty():
		# The slam owns the pose, including the turn of a 360 or a reverse.
		po["dunk"] = slam
	if joystick and joystick.output.y < -0.22 and dunk_phase == "":
		po["back"] = true
	elif joystick and joystick.output.y > 0.22 and dunk_phase == "":
		po["front"] = true
	if dunk_phase == "hang":
		# HANG: il giocatore e' appeso al bordo IN PRIMO PIANO, quindi la
		# mezza retina davanti va SOTTO di lui (la copre lui), non sopra —
		# disegnata prima del corpo.
		HoopArt.draw_net_front(self, _rim_screen(), 22.0, 22.0 * HoopArt.RIM_SQUASH,
			net_wobble, net_t, clampf(court_art.rim_bend[1], 0.0, 1.0), -1.0)
	var player_colours := Avatar.colours(true)
	if pregame_warmup:
		player_colours["jersey"] = Game.team_colour(0)
		player_colours["shorts"] = Game.team_colour(0).darkened(0.35)
		player_colours["kit"] = true
		player_colours["num"] = str(int(Game.profile.get("jersey", 7)))
	if floor_reflection != null:
		floor_reflection.visible = not outdoor and not first_person_on and not bool(Settings.get_v("lowgfx", false))
		if floor_reflection.visible:
			floor_reflection.update_reflection(feet + Vector2(0, lift * 0.25), h, facing, po, player_colours)
	if hang_body and dunk_phase == "hang":
		# Corpo DRETTO di fronte, braccia standard, oscillazione piccola
		# attorno alle mani sul labbro del ferro (lato giocatore).
		draw_set_transform_matrix(Transform2D(hang_theta, hang_pivot))
		Avatar.draw_body(self, hang_feet_off, h, facing, po,
			player_colours, false, false, true, BALL_R)
		draw_set_transform_matrix(Transform2D())
	else:
		var xf := Transform2D()
		if tutorial_pickup_bend > 0.0:
			# Bend the whole body toward the ball, preserving limb proportions.
			xf = Transform2D(0.0, Vector2.ONE, 0.0, screen) \
				* Transform2D(0.14 * facing * tutorial_pickup_bend, Vector2(1.0, 1.0 - 0.22 * tutorial_pickup_bend)) \
				* Transform2D(0.0, Vector2.ONE, 0.0, -screen)
		elif posting:
			# POST: leggero accorciamento (gambe piegate) e piccola
			# inclinazione avanti (schiena un po' curva sul pallone).
			xf = Transform2D(0.0, Vector2.ONE, 0.0, screen) \
				* Transform2D(0.09 * facing, Vector2(1.0, 0.93)) \
				* Transform2D(0.0, Vector2.ONE, 0.0, -screen)
		if tutorial_pickup_bend > 0.0:
			draw_set_transform_matrix(xf)
		Avatar.draw_body(self, screen, h, facing, po, player_colours, hold_ball,
			false, true, BALL_R, xf)
		if tutorial_pickup_bend > 0.0:
			draw_set_transform_matrix(Transform2D())
	# HEAT CHECK: stesse lingue di fuoco del match (helper condiviso).
	if hot and not bool(Settings.get_v("lowgfx", false)):
		Avatar.draw_flames(self, screen + Vector2(0.0, -h * 1.16), Time.get_ticks_msec() / 1000.0)

	if trick_t > 0.0:
		var f: float = 1.0 - trick_t / (0.80 if trick_kind == "spin" else 0.45)
		var from_side: float = 1.0 if hand_left else -1.0
		var to_side: float = -from_side
		var sway: float = lerpf(from_side, to_side, smoothstep(0.0, 1.0, f))
		var bounce_height: float = BALL_R + absf(cos(f * PI)) * h * 0.48
		var bp := screen + Vector2(sway * h * 0.34, -bounce_height)
		_draw_ball_at(bp, BALL_R)

	if ball_live:
		var bs: Vector2 = _screen(ball_pos)
		var bpos := Vector2(bs.x, bs.y - ball_h)
		# NBA JAM HEAT: palla in fiamme quando sei HOT (3 canestri di fila)
		if hot and not bool(Settings.get_v("lowgfx", false)):
			Avatar.draw_ball_flames(self, bpos, BALL_R, Time.get_ticks_msec() / 1000.0, Vector2(ball_vel.x, ball_vel.y * 0.5 - ball_vh))
		_draw_ball_at(bpos, BALL_R)

	# Dunk ball dropping through the net while the player hangs.
	if (dunk_phase == "hang" or dunk_phase == "drop") and not dunk_physical_ball:
		# the made dunk drops through the net and lands at the centre of the
		# short baseline, under the stanchion -- not at the dunker's feet
		var f: float = clampf(dunk_ball_t * 1.7, 0.0, 1.0)
		var rim_s: Vector2 = _rim_screen()
		var floor_s: Vector2 = _screen(RIM)   # centre of the restricted arc
		_draw_ball_at(rim_s.lerp(floor_s, f * f), BALL_R)

	# The near half of the net, painted OVER the ball when it is dropping
	# through the basket, so the ball reads as passing BEHIND the mesh.
	var near_net := false
	if ball_live and ball_h < RIM_HEIGHT + 30.0 and (ball_pos - RIM).length() < 70.0:
		near_net = true
	elif dunk_phase == "hang" or dunk_phase == "drop":
		near_net = true
	if near_net and dunk_phase != "hang":
		var contact: Vector2 = court_art.solo_net_contact
		# Match the animated hoop's exact position and phase, so foreground
		# strands and rear mesh do not separate around the ball.
		var wobble: float = court_art.net_wobble[1]
		var net_phase: float = court_art.t
		var rim: Vector2 = _rim_screen() + Vector2(sin(net_phase * 47.0) * wobble * 22.0 * 0.22, -absf(sin(net_phase * 29.0)) * wobble * 22.0 * 0.12)
		HoopArt.draw_net_front(self, rim, 22.0, 22.0 * HoopArt.RIM_SQUASH,
			wobble, net_phase, clampf(court_art.rim_bend[1], 0.0, 1.0), -1.0, contact.x, contact.y)

func _draw_ball_at(p: Vector2, r: float) -> void:
	draw_circle(p, r, Color(0.95, 0.55, 0.15))
	draw_arc(p, r, 0, TAU, 18, Color(0.35, 0.18, 0.07), 2.0)
	var a: float = ball_spin
	draw_line(p + Vector2(cos(a), sin(a)) * -r, p + Vector2(cos(a), sin(a)) * r,
		Color(0.35, 0.18, 0.07), 2.0)
	var b: float = a + PI * 0.5
	draw_arc(p, r * 0.86, b - 1.1, b + 1.1, 10, Color(0.35, 0.18, 0.07), 2.0)
