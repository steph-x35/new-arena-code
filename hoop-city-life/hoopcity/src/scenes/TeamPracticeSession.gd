extends Node2D
## A single uninterrupted team practice after the 2v2. The existing court,
## players and coach remain in the same scene for plays and the shooting line.

const PLAYS := [
	{"name": "Dai e vai", "start": Vector2(290, -40), "mate": Vector2(440, -235), "target": Vector2(650, -95), "receiver": 2},
	{"name": "Taglio centrale", "start": Vector2(245, 190), "mate": Vector2(390, -205), "target": Vector2(600, 30), "receiver": 3},
	{"name": "Pick and roll", "start": Vector2(265, 20), "mate": Vector2(460, 205), "target": Vector2(540, -105), "receiver": 2},
	{"name": "Passa e sostituisci", "start": Vector2(310, -200), "mate": Vector2(405, 180), "target": Vector2(390, 275), "receiver": 4},
	{"name": "Taglio lato debole", "start": Vector2(260, 205), "mate": Vector2(395, -220), "target": Vector2(650, 140), "receiver": 3},
]

var game: Node2D
var court: Court
var user: BallPlayer
var attack: Array[BallPlayer] = []
var defense: Array[BallPlayer] = []
var mode := "choose"
var play_step := ""
var current_play := 0
var completed := 0
var destination := Vector2.ZERO
var passer: BallPlayer
var receiver: BallPlayer
var pass_from: BallPlayer
var pass_to: BallPlayer
var pass_active := false
var shot_queue: Array[BallPlayer] = []
var shot_round := 0
var ft_state := ""
var ft_time := 0.0
var ft_charge := 0.0
var ft_made := false
var ft_shots := 0
var ft_start := Vector2.ZERO
var ft_end := Vector2.ZERO
var clock := 0.0
var ui: CanvasLayer
var root: Control
var title: Label
var detail: Label
var selector: VBoxContainer
var joystick: VirtualJoystick
var action: TouchButton
var finish: Button
var marker := Vector2.ZERO
var meter: ShotMeter
var shoot_button: TouchButton
var play_charge := -1.0
var finish_by_user := false
var finish_made := true
var finish_dunk := false
var finish_shot_time := 0.0
var finish_shot_start := Vector2.ZERO
var ambient_balls := [
	{"state": "ready", "time": -0.8, "pos": Vector2.ZERO, "height": 45.0},
	{"state": "ready", "time": -2.0, "pos": Vector2.ZERO, "height": 45.0}]

# Shooting stations use the actual match ball and shooting mechanic.
var station_kind := ""
var station_index := 0
var station_makes := 0
var station_attempts := 0
var station_spots: Array[Vector2] = []
var station_back: Button

var ft_land := Vector2.ZERO

func setup(scene: Node2D) -> void:
	game = scene
	court = scene.court
	user = court.user

func _ready() -> void:
	z_index = 45
	Game.profile["team_practice_stage"] = "plays"
	game.set_process(false)
	game.hud.visible = false
	game.joystick.set_process_input(false)
	court.set_process(false)
	court.set_physics_process(false)
	court.finished = false
	court.practice_drill = true
	court.practice_finish.connect(_on_practice_finish)
	court.play_live = true
	court.restarting = false
	# Do not carry a 2v2 screen marker into the next drill.
	court.pnr_screening = false
	court.pnr_screener = null
	court.pnr_roller = null
	court.roller_t = 0.0
	var background = game.get_node_or_null("PracticeBackground")
	if background != null: background.clear_players()
	court.ball.dunk_drop = 0.0
	court.ball.live = false
	# Add the rest of the squad to the four already on court. Team 1 is the
	# practice defence, not an opposing club or a crowd.
	for team in [0, 1]:
		var existing: Array = court.players.filter(func(p): return p.team == team)
		for i in range(existing.size(), 5):
			var player := BallPlayer.new()
			player.team = team
			court.add_child(player)
			court._randomize_npc(player, team, i)
			court.players.append(player)
	var numbers := range(1, 100)
	numbers.shuffle()
	var shirts := [Game.team_colour(0), Color(0.18, 0.35, 0.68), Color(0.72, 0.23, 0.18), Color(0.18, 0.52, 0.40), Color(0.67, 0.59, 0.43), Color(0.28, 0.25, 0.47)]
	shirts.shuffle()
	var skins := [Color(0.72, 0.53, 0.38), Color(0.55, 0.36, 0.26), Color(0.86, 0.69, 0.52), Color(0.40, 0.27, 0.19), Color(0.94, 0.79, 0.64)]
	var hairstyles := [0, 0, 1, 2, 3, 4, 5, 6, 7]
	skins.shuffle()
	hairstyles.shuffle()
	var shirt_index := 0
	for p in court.players:
		p.set_meta("practice_kit", true)
		if p != user:
			while numbers[0] == user.jersey_num: numbers.pop_front()
			p.jersey_num = numbers.pop_front()
			p.set_meta("practice_colour", shirts[shirt_index % shirts.size()])
			p.skin_col = skins[shirt_index % skins.size()]
			p.hair_style_v = hairstyles[shirt_index % hairstyles.size()]
			p.hair_col = Game.HAIR_COLORS.pick_random()
			shirt_index += 1
		if p.team == 0: attack.append(p)
		else: defense.append(p)
		if p != user:
			p.set_physics_process(false)
			for child in p.get_children():
				if child is AIBrain: child.set_physics_process(false)
	court.user.set_physics_process(true)
	court.ball.set_physics_process(true)
	_build_ui()
	_position_plays()
	_show_choices()

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 30
	add_child(ui)
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	var left := Control.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.anchor_right = 0.42
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left)
	joystick = VirtualJoystick.new()
	joystick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	joystick.sensitivity = float(Settings.get_v("joystick_sensitivity", 1.0))
	joystick.moved.connect(func(v):
		if mode == "play" or mode == "stations" or (mode == "ft" and ft_state == "rebound"): user.move_input = v)
	left.add_child(joystick)
	joystick.set_process_input(false)
	title = Label.new()
	title.position = Vector2(24, 18)
	title.add_theme_font_size_override("font_size", 27)
	root.add_child(title)
	detail = Label.new()
	detail.position = Vector2(24, 54)
	detail.add_theme_font_size_override("font_size", 20)
	root.add_child(detail)
	selector = VBoxContainer.new()
	selector.position = Vector2(24, 94)
	selector.add_theme_constant_override("separation", 5)
	root.add_child(selector)
	action = TouchButton.new()
	action.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	action.position = Vector2(-194, -150)
	action.custom_minimum_size = Vector2(128, 128)
	action.size = Vector2(128, 128)
	action.hold_mode = true
	action.pressed_down.connect(_action_down)
	action.released.connect(_action_up)
	root.add_child(action)
	shoot_button = TouchButton.new()
	shoot_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	shoot_button.position = Vector2(-350, -150)
	shoot_button.size = Vector2(128, 128)
	shoot_button.custom_minimum_size = Vector2(128, 128)
	shoot_button.text = "TIRA"
	shoot_button.icon = Art.icon_for("SHOOT")
	shoot_button.hold_mode = true
	shoot_button.pressed_down.connect(_play_shoot_down)
	shoot_button.released.connect(_play_shoot_up)
	root.add_child(shoot_button)
	shoot_button.visible = false
	shoot_button.set_process_input(false)
	meter = ShotMeter.new()
	meter.size = Vector2(120, 78)
	meter.visible = false
	root.add_child(meter)
	finish = Button.new()
	finish.text = ("FINE ALLENAMENTO" if Loc.lang == "it" else "FINISH PRACTICE")
	finish.add_theme_font_size_override("font_size", 20)
	finish.custom_minimum_size = Vector2(260, 50)
	finish.pressed.connect(_finish_practice)
	finish.visible = false
	root.add_child(finish)
	finish.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	finish.offset_left = -280.0
	finish.offset_right = -20.0
	finish.offset_top = 18.0
	finish.offset_bottom = 68.0
	station_back = Button.new()
	station_back.text = ("CAMBIA ESERCIZIO" if Loc.lang == "it" else "CHANGE DRILL")
	station_back.custom_minimum_size = Vector2(220, 48)
	station_back.pressed.connect(_leave_stations)
	station_back.visible = false
	root.add_child(station_back)
	station_back.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	station_back.offset_left = -260.0
	station_back.offset_right = -20.0
	station_back.offset_top = 132.0
	station_back.offset_bottom = 180.0
	var quit := Button.new()
	quit.text = ("LASCIA" if Loc.lang == "it" else "LEAVE")
	quit.custom_minimum_size = Vector2(110, 45)
	quit.pressed.connect(_confirm_quit)
	root.add_child(quit)
	quit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quit.offset_left = -130.0
	quit.offset_right = -20.0
	quit.offset_top = 76.0
	quit.offset_bottom = 121.0

func _position_plays() -> void:
	var a := [Vector2(290, -40), Vector2(440, -235), Vector2(555, 190), Vector2(325, 270), Vector2(610, -265)]
	var d := [Vector2(360, 0), Vector2(490, -170), Vector2(590, 135), Vector2(380, 235), Vector2(640, -205)]
	for i in 5:
		attack[i].global_position = a[i]
		defense[i].global_position = d[i]
		for p in [attack[i], defense[i]]:
			p.velocity = Vector2.ZERO
			p.move_input = Vector2.ZERO
			p.has_ball = false
			p.stance = p.team == 1
	court.give_ball(user)

func _show_choices() -> void:
	mode = "choose"
	station_back.visible = false
	meter.visible = false
	play_step = ""
	user.move_input = Vector2.ZERO
	joystick.set_process_input(false)
	action.visible = false
	action.set_process_input(false)
	shoot_button.visible = false
	shoot_button.set_process_input(false)
	selector.visible = true
	for child in selector.get_children(): child.queue_free()
	title.text = ("ALLENAMENTO · SCHEMI 5v5" if Loc.lang == "it" else "PRACTICE · 5v5 PLAYS")
	detail.text = ("Scegli uno schema o un esercizio di tiro." if Loc.lang == "it" else "Choose a play or a shooting drill.")
	for i in PLAYS.size():
		var index: int = i
		var b := Button.new()
		b.text = "%d  %s" % [i + 1, (PLAYS[i]["name"] if Loc.lang == "it" else ["Give and go", "Middle cut", "Pick and roll", "Pass and replace", "Weak-side cut"][i])]
		b.custom_minimum_size = Vector2(270, 48)
		b.pressed.connect(func(): _start_play(index))
		selector.add_child(b)
	for kind in ["three", "mid"]:
		var drill_kind: String = kind
		var drill := Button.new()
		drill.text = ("TIRO · 5 SPOT DA TRE" if Loc.lang == "it" else "SHOOTING · 5 THREE-POINT SPOTS") if kind == "three" else ("TIRO · 5 SPOT DALLA MEDIA" if Loc.lang == "it" else "SHOOTING · 5 MID-RANGE SPOTS")
		drill.custom_minimum_size = Vector2(270, 48)
		drill.pressed.connect(func(): _start_stations(drill_kind))
		selector.add_child(drill)
	var ft := Button.new()
	ft.text = ("FILA TIRI LIBERI" if Loc.lang == "it" else "FREE THROW LINE")
	ft.custom_minimum_size = Vector2(270, 48)
	ft.disabled = completed == 0
	ft.pressed.connect(_start_free_throws)
	selector.add_child(ft)

func _start_stations(kind: String) -> void:
	_position_plays()
	station_kind = kind
	station_index = 0
	station_makes = 0
	station_attempts = 0
	# Positions are relative to the right-hand rim, from corner to corner.
	var rim: Vector2 = court.hoop_for(0)
	var offsets: Array = [Vector2(-110, -425), Vector2(-340, -340), Vector2(-460, 0), Vector2(-340, 340), Vector2(-110, 425)] if kind == "three" else [Vector2(-115, -205), Vector2(-240, -170), Vector2(-280, 0), Vector2(-240, 170), Vector2(-115, 205)]
	station_spots.clear()
	for offset in offsets: station_spots.append(rim + Vector2(offset))
	mode = "stations"
	selector.visible = false
	station_back.visible = true
	user.set_physics_process(true)
	joystick.set_process_input(true)
	action.visible = false
	action.set_process_input(false)
	shoot_button.visible = false
	shoot_button.set_process_input(false)
	passer = attack[1]
	# Other players keep practising on the opposite half.
	for i in defense.size():
		defense[i].global_position = [Vector2(-330, -265), Vector2(-370, -260), Vector2(-180, 200), Vector2(-620, 150), Vector2(-500, -100)][i]
		defense[i].stance = false
	for i in range(2, attack.size()):
		attack[i].global_position = Vector2(-140 - i * 65, -330)
	user.global_position = station_spots[0] + Vector2(-85, 0)
	_station_next()

func _station_next() -> void:
	destination = station_spots[station_index]
	play_step = "station_move"
	shoot_button.visible = false
	shoot_button.set_process_input(false)
	meter.visible = false
	pass_active = false
	court.give_ball(passer)
	passer.global_position = court.hoop_for(0) + Vector2(-100, 0)
	title.text = "5 SPOT · " + (("DA TRE" if Loc.lang == "it" else "THREE-POINT") if station_kind == "three" else ("DALLA MEDIA" if Loc.lang == "it" else "MID-RANGE"))
	detail.text = ("Spot %d/5 · Canestri %d · Vai al cerchio per ricevere." if Loc.lang == "it" else "Spot %d/5 · Made %d · Move to the circle to receive the ball.") % [station_index + 1, station_makes]

func _leave_stations() -> void:
	if user.hanging: user.release_rim()
	user.shot_charge = -1.0
	play_charge = -1.0
	pass_active = false
	court.ball.shot_result_pending = false
	court.ball.dunk_drop = 0.0
	court.ball.live = false
	court.ball.set_physics_process(true)
	_position_plays()
	_show_choices()

func _station_result(made: bool) -> void:
	station_attempts += 1
	if made: station_makes += 1
	finish_shot_time = 0.0
	play_step = "station_result"
	detail.text = (("Canestro!" if Loc.lang == "it" else "Made it!") if made else ("Sbagliato." if Loc.lang == "it" else "Missed.")) + (" Preparati al prossimo spot." if Loc.lang == "it" else " Get ready for the next spot.")

func _start_play(index: int) -> void:
	current_play = index
	var route: Dictionary = PLAYS[index]
	_position_plays()
	user.global_position = route["start"]
	passer = attack[1]
	passer.global_position = route["mate"]
	receiver = attack[int(route["receiver"])]
	destination = route["target"]
	mode = "play"
	play_step = "pass"
	selector.visible = false
	joystick.set_process_input(true)
	action.text = ("PASSA" if Loc.lang == "it" else "PASS")
	action.icon = Art.icon_for("PASS")
	action.visible = true
	action.set_process_input(true)
	title.text = "5v5 · " + (String(route["name"]) if Loc.lang == "it" else ["Give and go", "Middle cut", "Pick and roll", "Pass and replace", "Weak-side cut"][current_play])
	detail.text = ("Passa al compagno." if Loc.lang == "it" else "Pass to your teammate.")

func _action_down() -> void:
	if mode == "play" and not pass_active and user.has_ball:
		if play_step == "pass":
			_start_pass(user, passer)
			play_step = "passing_out"
			detail.text = ("Il compagno riceve..." if Loc.lang == "it" else "Your teammate receives the ball...")
		elif play_step == "pass_again":
			_start_pass(user, receiver)
			play_step = "passing_final"
			detail.text = ("Passaggio finale..." if Loc.lang == "it" else "Final pass...")
	elif mode == "ft" and ft_state == "user_ready":
		ft_charge = 0.0
		user.shot_charge = 0.0
		user.shot_ideal = 0.5
		ft_state = "charging"
	elif mode == "ft" and ft_state == "pass_ball" and user.has_ball:
		_start_pass(user, shot_queue[1])
		ft_state = "passing"
		action.visible = false
		action.set_process_input(false)

func _action_up() -> void:
	if mode == "ft" and ft_state == "charging":
		_release_user_ft()

func _play_shoot_down() -> void:
	if not ((mode == "play" and play_step == "pass_again") or (mode == "stations" and play_step == "station_shoot")): return
	if not user.has_ball: return
	if user.can_dunk():
		_begin_user_finish()
		user.dunk_held = false
		user.do_dunk()
		return
	var drive: Vector2 = court.hoop_for(0) - user.global_position
	if not court.behind_hoop(user) and court.px_to_ft(drive.length()) < 8.0:
		_begin_user_finish()
		user.do_layup()
		return
	if court.behind_hoop(user): return
	play_charge = 0.0
	user.shot_charge = 0.0
	user.shot_ideal = clampf(0.42 + court.px_to_ft(drive.length()) * 0.012, 0.42, 0.78)

func _play_shoot_up() -> void:
	if play_charge < 0.0: return
	play_charge = -1.0
	_begin_user_finish()
	user.do_shot_release()

func _begin_user_finish() -> void:
	# A dunk/layup hides the button during its own press callback; release it
	# after the callback so it is usable again on the next attempt.
	shoot_button.call_deferred("force_release")
	finish_by_user = true
	play_step = "station_flight" if mode == "stations" else "finish_shot"
	finish_shot_time = 0.0
	shoot_button.visible = false
	shoot_button.set_process_input(false)
	action.visible = false
	action.set_process_input(false)
	detail.text = ("Concludi a canestro!" if Loc.lang == "it" else "Finish at the basket!")

func _on_practice_finish(made: bool) -> void:
	if mode == "stations" and play_step == "station_flight":
		_station_result(made)
		return
	if mode != "play" or play_step != "finish_shot": return
	finish_made = made
	finish_shot_time = 0.0
	if made:
		play_step = "finish_wait"
		detail.text = ("Canestro!" if Loc.lang == "it" else "Made it!")
	else:
		play_step = "finish_rebound"
		detail.text = ("Prendi il rimbalzo e riprova." if Loc.lang == "it" else "Grab the rebound and try again.")

func _start_pass(from: BallPlayer, to: BallPlayer) -> void:
	pass_active = true
	pass_from = from
	pass_to = to
	from.has_ball = false
	court.ball.live = true
	court.ball.set_physics_process(true)
	court.ball.pass_to(from.global_position, to.global_position, 850.0, from, to)
	Sfx.play("pass", -8.0)

func _step_pass() -> void:
	if not pass_active or court.ball._pass_time < court.ball._pass_duration: return
	pass_active = false
	court.give_ball(pass_to)
	if mode == "stations" and play_step == "station_pass":
		play_step = "station_shoot"
		shoot_button.visible = true
		shoot_button.set_process_input(true)
		detail.text = ("Spot %d/5 · Ricevuto! Tieni premuto TIRA e rilascia sul verde." if Loc.lang == "it" else "Spot %d/5 · Ball received! Hold SHOOT and release in the green.") % (station_index + 1)
	elif play_step == "passing_out":
		play_step = "cut"
		detail.text = ("Taglia verso il cerchio verde." if Loc.lang == "it" else "Cut toward the green circle.")
	elif play_step == "returning":
		play_step = "pass_again"
		detail.text = ("Passa oppure concludi tu: TIRA o SCHIACCIA vicino al ferro." if Loc.lang == "it" else "Pass or finish yourself: SHOOT or DUNK near the rim.")
		shoot_button.visible = true
		shoot_button.set_process_input(true)
	elif play_step == "passing_final":
		# Use exactly the match shot and ball, rather than a scripted fake arc.
		play_step = "finish_shot"
		finish_by_user = false
		shoot_button.visible = false
		shoot_button.set_process_input(false)
		action.visible = false
		action.set_process_input(false)
		receiver.shot_anim = 0.26
		court.attempt_shot(receiver, 0.0)
		detail.text = "%s conclude a canestro!" % receiver.display_name

func _start_free_throws() -> void:
	mode = "ft"
	shoot_button.visible = false
	shoot_button.set_process_input(false)
	meter.perfect_window = 0.0
	meter.good_window = 0.0
	Game.profile["team_practice_stage"] = "freethrow"
	selector.visible = false
	joystick.set_process_input(false)
	user.set_physics_process(false)
	user.move_input = Vector2.ZERO
	court.ball.set_physics_process(false)
	court.ball.live = false
	court.ball.shot_result_pending = false
	court.ball.dunk_drop = 0.0
	shot_queue = attack.duplicate()
	shot_round = 0
	ft_shots = 0
	finish.visible = false
	action.text = "TIRA"
	action.icon = Art.icon_for("SHOOT")
	ft_state = "walking"
	title.text = ("TIRI LIBERI · UN TIRO A TESTA" if Loc.lang == "it" else "FREE THROWS · ONE SHOT EACH")
	detail.text = ("Raggiungi la linea con la squadra." if Loc.lang == "it" else "Join the team at the line.")

func _release_user_ft() -> void:
	var err: float = ft_charge - user.shot_ideal
	var timing := ShotSystem.timing_from_error(err)
	# The same green / yellow / red contract used for normal shots.
	var made := timing == ShotSystem.Timing.PERFECT or (timing == ShotSystem.Timing.GOOD and randf() < 0.5)
	meter.show_release(ShotSystem.timing_name(timing), Color.GREEN if timing == ShotSystem.Timing.PERFECT else Color.YELLOW)
	user.shot_charge = -1.0
	_shoot_free_throw(made)

func _shoot_free_throw(made: bool) -> void:
	ft_made = made
	ft_state = "flight"
	ft_time = 0.0
	var shooter: BallPlayer = shot_queue[0]
	ft_start = shooter.global_position
	ft_end = court.hoop_for(0) + (Vector2.ZERO if made else Vector2(-randf_range(45.0, 65.0), randf_range(-30.0, 30.0)))
	shooter.has_ball = false
	shooter.shot_anim = 0.26
	court.ball.holder = null
	court.ball.set_physics_process(false)
	court.ball.visible = true
	Sfx.play("shot_release", -7.0)
	action.visible = false
	action.set_process_input(false)

func _physics_process(delta: float) -> void:
	clock += delta
	if mode == "play" or mode == "stations":
		_step_pass()
		if play_charge >= 0.0 and user.shot_charge < 0.0:
			# Player's normal safety release fired at maximum charge.
			play_charge = -1.0
			_begin_user_finish()
		if play_charge >= 0.0:
			play_charge = user.shot_charge
			meter.visible = true
			meter.charge = play_charge
			meter.ideal = user.shot_ideal
			meter.max_charge = user.MAX_CHARGE
			var dist: float = court.px_to_ft(user.global_position.distance_to(court.hoop_for(0)))
			var windows: Dictionary = ShotSystem.shot_windows(dist, court.user_heat, Game.shot_skill(dist))
			meter.perfect_window = windows["perfect"]
			meter.good_window = windows["good"]
			var head: Vector2 = CourtStage.m_project(user.global_position, Court.COURT_H) - Vector2(0, 100)
			meter.position = get_viewport().get_canvas_transform() * head - Vector2(60, 78)
			if play_charge >= user.MAX_CHARGE: _play_shoot_up()
		if play_step == "finish_wait":
			finish_shot_time += delta
			if finish_shot_time >= 0.85:
				if user.hanging: user.release_rim()
				completed += 1
				Events.toast.emit(("CANESTRO · SCHEMA COMPLETATO" if Loc.lang == "it" else "BASKET · PLAY COMPLETE"))
				_show_choices()
		elif play_step == "finish_rebound":
			if user.global_position.distance_to(court.ball.global_position) < 38.0 and court.ball.h < 50.0:
				court.give_ball(user)
				play_step = "pass_again"
				detail.text = ("Riprova il tiro o passa al compagno." if Loc.lang == "it" else "Try the shot again or pass to your teammate.")
				action.visible = true
				action.set_process_input(true)
				shoot_button.visible = true
				shoot_button.set_process_input(true)
		if mode == "stations":
			if play_step == "station_move" and user.global_position.distance_to(destination) < 38.0:
				play_step = "station_pass"
				_start_pass(passer, user)
				detail.text = ("Il compagno ti passa la palla." if Loc.lang == "it" else "Your teammate passes you the ball.")
			elif play_step == "station_result":
				finish_shot_time += delta
				if finish_shot_time >= 1.0:
					station_index += 1
					if station_index >= station_spots.size():
						var result := ("ESERCIZIO FINITO · %d/%d CANESTRI" if Loc.lang == "it" else "DRILL COMPLETE · %d/%d MADE") % [station_makes, station_attempts]
						_leave_stations()
						detail.text = result + (" · Scegli il prossimo esercizio." if Loc.lang == "it" else " · Choose the next drill.")
					else:
						_station_next()
			_step_ambient(delta)
		# Five defenders shadow their assignments without breaking the drill's
		# scripted passes; they move as the offence cuts and changes sides.
		for i in (5 if mode == "play" else 0):
			var mark: BallPlayer = attack[i]
			var guard_spot: Vector2 = mark.global_position + (court.hoop_for(0) - mark.global_position).normalized() * 62.0
			_move_npc(defense[i], guard_spot, delta)
			defense[i].stance = true
		if play_step == "cut" and user.global_position.distance_to(destination) < 42.0:
			play_step = "returning"
			detail.text = ("Ricevi il passaggio di ritorno." if Loc.lang == "it" else "Receive the return pass.")
			_start_pass(passer, user)
		# The named pick-and-roll includes a real teammate approaching the
		# defender, planting, then cutting toward the hoop after the user moves.
		if mode == "play" and current_play == 2:
			var screener: BallPlayer = attack[2]
			var goal := Vector2(390, -55) if play_step in ["pass", "passing_out", "cut"] else Vector2(680, 20)
			_move_npc(screener, goal, delta)
	elif mode == "ft":
		_step_free_throws(delta)
	# Camera and animation are continuous: no scene change or match intro.
	var projected: Vector2 = CourtStage.m_project(user.global_position, Court.COURT_H)
	game.cam.global_position = game.cam.global_position.lerp(Vector2(projected.x, -88), minf(delta * 4.0, 1.0))
	game.cam.zoom = Vector2.ONE * 0.97
	for p in court.players:
		if p != user or mode == "ft":
			p.anim_t += delta * (5.2 if p.velocity.length() > 1.0 else 1.0)
			p.dribble_phase += delta * 4.2
			p.shot_anim = maxf(0.0, p.shot_anim - delta)
			p.queue_redraw()
	queue_redraw()

func _move_npc(p: BallPlayer, target: Vector2, delta: float) -> bool:
	var diff: Vector2 = target - p.global_position
	if diff.length() < 3.0:
		p.global_position = target
		p.velocity = Vector2.ZERO
		return true
	p.velocity = diff.normalized() * 165.0
	p.global_position += diff.normalized() * minf(diff.length(), 165.0 * delta)
	if absf(diff.x) > 3.0: p.facing = signf(diff.x)
	return false

func _step_free_throws(delta: float) -> void:
	var line := Vector2(court.hoop_for(0).x - Court.FT_PX, 0)
	var all_ready := true
	for i in shot_queue.size():
		var p: BallPlayer = shot_queue[i]
		if i == 0 and ft_state in ["rebound", "pass_ball", "passing"]: continue
		var spot: Vector2 = line + Vector2(-float(i) * 95.0, 0.0)
		if not _move_npc(p, spot, delta): all_ready = false
	# Other teammates keep the gym alive: two talk, one walks and two shoot
	# at the far basket independently of the free-throw line.
	for i in defense.size():
		var ambient: BallPlayer = defense[i]
		var pos: Vector2 = [Vector2(-330, -265), Vector2(-370, -260), Vector2(-180, 200), Vector2(-620, 150), Vector2(-500, -100)][i]
		if i == 2: pos.x += sin(clock * 0.65) * 130.0
		if i < 3: _move_npc(ambient, pos, delta)
		ambient.stance = false
	_step_ambient(delta)
	if ft_state == "walking" and all_ready:
		var shooter: BallPlayer = shot_queue[0]
		court.give_ball(shooter)
		court.ball.set_physics_process(true)
		ft_time = 0.0
		if shooter == user:
			ft_state = "user_ready"
			detail.text = ("Il tuo turno: tieni premuto TIRA e rilascia." if Loc.lang == "it" else "Your turn: hold SHOOT and release.")
			action.text = "TIRA"
			action.icon = Art.icon_for("SHOOT")
			action.visible = true
			action.set_process_input(true)
		else:
			ft_state = "npc_ready"
			detail.text = "%s tira · aspetta il tuo turno" % shooter.display_name
	if ft_state == "charging":
		ft_charge += delta * 1.12
		user.shot_charge = ft_charge
		meter.visible = true
		meter.charge = ft_charge
		meter.ideal = user.shot_ideal
		meter.max_charge = user.MAX_CHARGE
		var world: Vector2 = CourtStage.m_project(user.global_position, Court.COURT_H) - Vector2(0, 100)
		meter.position = get_viewport().get_canvas_transform() * world - Vector2(60, 78)
		detail.text = ("Rilascia sul verde." if Loc.lang == "it" else "Release in the green.")
		if ft_charge >= user.MAX_CHARGE: _release_user_ft()
	elif ft_state == "npc_ready":
		ft_time += delta
		if ft_time > 1.0: _shoot_free_throw(randf() < 0.65)
	elif ft_state == "flight":
		ft_time += delta
		var t: float = clampf(ft_time / 1.05, 0.0, 1.0)
		court.ball.global_position = ft_start.lerp(ft_end, t)
		court.ball.h = lerpf(55.0, Court.RIM_HEIGHT, t) + sin(PI * t) * 180.0
		court.ball.queue_redraw()
		if t >= 1.0:
			if ft_made:
				Sfx.play("swish", -4.0)
			else:
				Sfx.play("rim", -4.0)
			var vis = game.get_node_or_null("CourtVisual")
			if vis != null: vis.net_bump(1, 0.8)
			ft_state = "drop"
			ft_time = 0.0
			ft_land = ft_end + Vector2(randf_range(-95.0, -35.0), randf_range(-60.0, 60.0))
	elif ft_state == "drop":
		ft_time += delta
		court.ball.global_position = ft_end.lerp(ft_land, clampf(ft_time / 0.55, 0.0, 1.0))
		court.ball.h = maxf(Court.RIM_HEIGHT * (1.0 - ft_time / 0.55), 0.0)
		var mesh_depth: float = HoopArt.net_reaction_depth(ft_time)
		court.ball.net_manual_contact = Vector2(mesh_depth, clampf((ft_end.x - ft_start.x) / 180.0, -1.0, 1.0)) if ft_made and mesh_depth >= 0.0 else Vector2(-1.0, 0.0)
		court.ball.queue_redraw()
		if ft_time >= 0.55:
			court.ball.net_manual_contact = Vector2(-1.0, 0.0)
			court.ball.global_position = ft_land
			court.ball.h = 0.0
			court.ball.vel = Vector2(randf_range(-100.0, -30.0), randf_range(-80.0, 80.0))
			court.ball.vh = randf_range(220.0, 320.0)
			court.ball.practice_shot = true
			court.ball.live = true
			court.ball.shot_result_pending = false
			court.ball.set_physics_process(true)
			ft_state = "rebound"
			if shot_queue[0] == user:
				user.set_physics_process(true)
				joystick.set_process_input(true)
				detail.text = ("Prendi il rimbalzo, poi passa al prossimo." if Loc.lang == "it" else "Grab the rebound, then pass to the next player.")
	elif ft_state == "rebound":
		var shooter: BallPlayer = shot_queue[0]
		ft_land = court.ball.global_position
		if shooter != user: _move_npc(shooter, ft_land, delta)
		if shooter.global_position.distance_to(ft_land) < 38.0 and court.ball.h < 50.0:
			court.give_ball(shooter)
			court.ball.set_physics_process(true)
			if shooter == user:
				user.move_input = Vector2.ZERO
				user.set_physics_process(false)
				joystick.set_process_input(false)
				ft_state = "pass_ball"
				action.text = ("PASSA" if Loc.lang == "it" else "PASS")
				action.visible = true
				action.set_process_input(true)
				detail.text = ("Passa al prossimo compagno." if Loc.lang == "it" else "Pass to the next teammate.")
			else:
				_start_pass(shooter, shot_queue[1])
				ft_state = "passing"
	elif ft_state == "passing":
		# The main ball runs independently while the pass is in flight.
		_step_pass()
		if not pass_active:
			var last: BallPlayer = shot_queue.pop_front()
			shot_queue.append(last)
			ft_shots += 1
			ft_state = "walking"
			if ft_shots >= attack.size():
				finish.visible = true
				detail.text = ("Giro completato. Continua o termina l'allenamento." if Loc.lang == "it" else "Round complete. Continue or finish practice.")

func _draw() -> void:
	if (mode == "play" and play_step == "cut") or (mode == "stations" and play_step == "station_move"):
		var target: Vector2 = CourtStage.m_project(destination, Court.COURT_H)
		var origin: Vector2 = CourtStage.m_project(user.global_position, Court.COURT_H)
		draw_arc(target, 32, 0, TAU, 32, Color(0.3, 1, 0.5, 0.9), 4)
		draw_line(origin, target, Color(0.4, 1, 0.5, 0.55), 3)
	elif mode == "play" and play_step == "pass_again":
		var target: Vector2 = CourtStage.m_project(receiver.global_position, Court.COURT_H)
		draw_arc(target, 34, 0, TAU, 32, Color(0.35, 0.75, 1.0, 0.85), 4)
	if mode == "ft" or mode == "stations":
		for ball_data in ambient_balls:
			var point: Vector2 = CourtStage.m_project(ball_data["pos"], Court.COURT_H)
			point.y -= float(ball_data["height"])
			draw_circle(point, Court.BALL_R, Color(0.95, 0.55, 0.15))

func _step_ambient(delta: float) -> void:
	# In half-court practice both match teams share the right hoop. The
	# background group must use the actual opposite basket, not hoop_for(1).
	var hoop := Vector2(-Court.COURT_W * 0.5 + Court.FIBA_HOOP_INSET, 0.0)
	for i in 2:
		var actor: BallPlayer = defense[i + 3]
		var b: Dictionary = ambient_balls[i]
		var spot: Vector2 = hoop + Vector2(Court.FT_PX if i == 0 else Court.FT_PX + 120.0, 0.0 if i == 0 else 160.0)
		match String(b["state"]):
			"ready":
				if _move_npc(actor, spot, delta):
					b["time"] = float(b["time"]) + delta
					if float(b["time"]) >= 0.7:
						b["state"] = "flight"
						b["time"] = 0.0
						b["from"] = actor.global_position
						b["land"] = hoop + Vector2(45.0, randf_range(-55.0, 55.0))
						actor.shot_anim = 0.65
				b["pos"] = actor.global_position + Vector2(12, 0)
				b["height"] = 45.0
			"flight":
				b["time"] = float(b["time"]) + delta
				var t: float = clampf(float(b["time"]) / 0.9, 0.0, 1.0)
				b["pos"] = Vector2(b["from"]).lerp(hoop, t)
				b["height"] = lerpf(50.0, Court.RIM_HEIGHT, t) + sin(PI * t) * 155.0
				if t >= 1.0:
					b["state"] = "drop"
					b["time"] = 0.0
			"drop":
				b["time"] = float(b["time"]) + delta
				var t: float = clampf(float(b["time"]) / 0.45, 0.0, 1.0)
				b["pos"] = hoop.lerp(b["land"], t)
				b["height"] = Court.RIM_HEIGHT * (1.0 - t)
				if t >= 1.0: b["state"] = "retrieve"
			"retrieve":
				if _move_npc(actor, b["land"], delta):
					b["state"] = "ready"
					b["time"] = -0.4

func _finish_practice() -> void:
	if ft_shots < attack.size(): return
	Season.attend_practice(true)
	Game.profile.erase("team_practice_day")
	Game.profile.erase("team_practice_stage")
	Game.profile["next_match_mode"] = "full"
	SceneRouter.goto("res://src/scenes/TeamCourt.tscn")

func _confirm_quit() -> void:
	var panel := GamePanel.new().build(("Lasciare allenamento?" if Loc.lang == "it" else "Leave practice?"), Vector2(700, 350))
	root.add_child(panel)
	panel.add_text(("Se esci ora, l'allenamento non sarà completato." if Loc.lang == "it" else "If you leave now, practice will not be completed."), 22)
	panel.add_button(("Esci" if Loc.lang == "it" else "Leave"), func():
		Game.profile.erase("team_practice_day")
		Game.profile.erase("team_practice_stage")
		Game.profile["next_match_mode"] = "full"
		SceneRouter.goto("res://src/scenes/TeamCourt.tscn"))
	panel.add_button(("Continua" if Loc.lang == "it" else "Continue"), func(): panel.close())
