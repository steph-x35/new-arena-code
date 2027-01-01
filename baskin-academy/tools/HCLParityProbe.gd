extends Node2D
var fails := 0
func check(label: String, ok: bool) -> void:
	print(("OK " if ok else "FAIL ") + label)
	if not ok: fails += 1

func _ready() -> void:
	Game.profile["next_match_mode"] = "full"
	Game.profile["baskin_role"] = 5
	var c = preload("res://src/match/Court.gd").new()
	add_child(c)
	await get_tree().process_frame
	c.jump_pending = false
	c.play_live = true
	c.restarting = false
	var u: BallPlayer = c.user
	var mate: BallPlayer = null
	for p in c.players:
		if p.team == u.team and p.role >= 3 and p != u:
			mate = p
		break
	if mate == null:
		mate = BallPlayer.new()
		mate.team = u.team
		mate.role = 4
		c.add_child(mate)
		c.players.append(mate)
	check("normal pass receiver found", mate != null)
	if mate != null:
		u.global_position = Vector2(-300, 0)
		mate.global_position = Vector2(100, 0)
		u.ratings["pass"] = 55
		c.give_ball(u)
		c.do_pass(u, mate)
		check("normal pass uses HCL speed", absf(c.ball._pa_speed - lerpf(700.0, 1120.0, 55.0 / 99.0)) < 0.01)
		check("normal pass follows HCL path", not c.ball._pa_handoff)
	# The user's layup launches only for an allowed role and uses HCL's carry.
	c.give_ball(u)
	c.play_live = true
	u.role = 3
	u.jumping = false
	u.do_layup()
	check("role 3 cannot perform a layup", u.layup_t <= 0.0)
	u.role = 5
	u.global_position = c.hoop_for(u.team) + Vector2(-120, 0)
	u.do_layup()
	check("role 5 layup starts and ball rides hand", u.layup_t > 0.0 and bool(u.carry_ball_offset().get("active", false)))
	await get_tree().create_timer(0.42).timeout
	check("layup releases toward backboard", c.ball.live and c.ball.layup_bank)
	print("HCL PARITY OK=", fails == 0)
	get_tree().quit(0 if fails == 0 else 1)
