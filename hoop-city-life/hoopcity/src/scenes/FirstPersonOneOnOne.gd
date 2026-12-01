extends Node2D
## Visual-only adapter: Court, Ball and BallPlayer remain the 1v1 authority.
const RIM := Vector2(Court.COURT_W * 0.5 - Court.FIBA_HOOP_INSET, 0.0)
const LEFT_RIM := Vector2(-Court.COURT_W * 0.5 + Court.FIBA_HOOP_INSET, 0.0)
var match_scene
var court_art
var outdoor := true
var npcs: Array = []
var player_pos := Vector2.ZERO
var ball_pos := Vector2.ZERO
var ball_h := 0.0
var ball_spin := 0.0
var ball_live := false
var ball_recall := false
var solo_loose := false
var hand_left := false
var dribble_t := 0.0
var charge := 0.0
var ideal := 0.6
var charging := false
var shot_anim := 0.0
var pump_t := 0.0
var layup_left := 0.0
var layup_shot := false
var fp_layup_tracking := false
var dunk_phase := ""
var dunk_style := ""
var dunk_anim := 0.0
var dunk_ball_t := 0.0
var hang_swing_t := 0.0
var trick_t := 0.0
var trick_kind := ""
var net_t := 0.0
var net_wobble := 0.0
var dunk_progress := 0.0
var view
var stable_look := Vector2.RIGHT

func setup(scene: Node2D, outside: bool) -> void:
	match_scene = scene
	court_art = scene.get_node("CourtVisual")
	outdoor = outside
	npcs = [{"pos": Vector2.ZERO, "state": "defend", "look": {}, "moving": false}]
	_update_state()
	view = preload("res://src/scenes/SoloFirstPerson.gd").new()
	add_child(view)
	view.setup(self, outdoor)

func defending() -> bool:
	var c: Court = match_scene.court
	if c.user == null or c.ball == null:
		return false
	if c.ball.holder != null:
		return c.ball.holder != c.user
	return c.possession != c.user.team

func _first_person_target() -> Vector2:
	# Freeze the bearing within a small radius, avoiding rapid reversals
	# when the opponent or hoop crosses the player's position.
	var target := RIM
	if defending() and not npcs.is_empty():
		target = npcs[0].get("pos", RIM)
	var diff: Vector2 = target - player_pos
	if diff.length() > 75.0:
		stable_look = diff.normalized()
	return player_pos + stable_look * maxf(diff.length(), 200.0)

func view_turn_speed() -> float:
	return 5.0 if defending() else 3.2

func movement_from_view(stick: Vector2) -> Vector2:
	# Inverse of the court-to-3D mapping, using the actual rendered camera,
	# not the desired target (which can be ahead during the smooth turn).
	var d: Vector3 = view.view_direction
	var forward := Vector2(-d.z, d.x)
	if forward.length_squared() < 0.001:
		forward = stable_look
	else:
		forward = forward.normalized()
	var right := Vector2(-forward.y, forward.x)
	return (right * stick.x - forward * stick.y).limit_length(1.0)

func _dunk_prog() -> float:
	return dunk_progress

func _meter_lift() -> float:
	return match_scene.court.user.air if match_scene.court.user != null else 0.0

func local_has_ball() -> bool:
	return match_scene.court.ball.holder == match_scene.court.user

func update_view(delta: float) -> void:
	_update_state()
	net_t += delta
	view.sync()

func _update_state() -> void:
	var c: Court = match_scene.court
	var u: BallPlayer = c.user
	if u == null or c.ball == null:
		return
	player_pos = u.global_position
	dribble_t = u.dribble_phase
	hand_left = u.hand_side < 0.0
	charging = u.shot_charge >= 0.0
	charge = maxf(u.shot_charge, 0.0)
	ideal = u.shot_ideal
	shot_anim = u.shot_anim
	pump_t = u.fake_t
	layup_left = u.layup_t
	layup_shot = u.layup_t > 0.0
	trick_t = u.move_t
	trick_kind = u.move_kind
	dunk_phase = "hang" if u.hanging else ("rise" if u.dunking else "")
	dunk_progress = u.dunk_t
	dunk_style = u.dunk_style
	hang_swing_t = u.hang_t
	ball_live = not local_has_ball()
	solo_loose = not local_has_ball()
	ball_pos = c.ball.global_position
	ball_h = c.ball.h
	net_wobble = float(court_art.net_wobble[1])
	for foe in c.players:
		if foe != u:
			var look: Dictionary = foe.friendly_look.duplicate(true) if not foe.friendly_look.is_empty() else Avatar.colours(false)
			look["kit"] = false
			npcs[0] = {"pos": foe.global_position, "state": "defend" if not foe.has_ball else "dribble", "look": look, "moving": foe.velocity.length() > 5.0, "face": foe.facing, "player": foe}
			break
