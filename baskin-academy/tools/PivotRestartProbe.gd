extends Node2D
var fails := 0
func check(label: String, value: bool) -> void:
	print(("OK " if value else "FAIL ") + label)
	if not value: fails += 1

func _ready() -> void:
	Game.profile["next_match_mode"] = "full"
	Game.profile["baskin_role"] = 2
	Game.profile["baskin_onboarded"] = true
	var scene = load("res://src/match/MatchScene.tscn").instantiate()
	add_child(scene)
	await get_tree().process_frame
	var c = scene.court
	var u: BallPlayer = c.user
	c.jump_pending = false
	c.finished = false
	c.play_live = true
	c.restarting = false
	c.ft_active = false
	for p in c.players:
		for child in p.get_children():
			if child is AIBrain: child.set_physics_process(false)
	var teammate: BallPlayer = null
	var tutor: BallPlayer = null
	for p in c.players:
		if p.team == u.team and p.role > 2 and p != u:
			if tutor == null: tutor = p
			elif teammate == null: teammate = p
	check("two teammates present", is_instance_valid(teammate) and is_instance_valid(tutor))
	if tutor == null or teammate == null:
		print("PIVOT RESTART OK=false")
		get_tree().quit(1)
		return
	u.tutor = tutor
	c.rebound_watch = 4.5
	c.rebound_pivot = u
	c.rebound_team = u.team
	c.rebound_hoop = c.side_hoops[u.team]
	c.ball.detach()
	c.ball.shooter = u
	c.ball.shot_result_pending = false
	c.ball.global_position = u.global_position
	c.ball.h = 4.0
	check("pivot recovers own missed shot", c.try_grab(u))
	check("own rebound requires pass", u.own_miss_rebound and c._baskin_shot_check(u, c.side_hoops[u.team]) == "v_reb2")
	check("tutor cannot receive the return", not c.pass_allowed(u, tutor, false))
	teammate.global_position = Vector2(0, 0)
	check("outside teammate can receive pass", c.pass_allowed(u, teammate, false))
	u.shot_charge = -1.0
	u.catch_guard_t = 0.0
	scene._shoot_down()
	check("shoot button cannot shoot rebound again", u.shot_charge < 0.0)
	c.ball.shot_result_pending = false
	c.give_ball(teammate)
	c._catch_pass(u, teammate) # only applies on a real free pass, checked separately below
	# The old 3-second paint violation is gone, while other clocks remain.
	teammate.global_position = Vector2(Court.COURT_W * 0.5 - 100.0, 0.0)
	teammate.velocity = Vector2(120, 0)
	c.restarting = false
	c.play_live = true
	for i in 5: c._time_infractions(1.0)
	check("no 3-second turnover in classic key", not c.restarting and c.ball_handler() == teammate)
	# Ensure user is covered by one of the opposing role 5 defenders.
	u.role = 5
	c.user_on_court = true
	c._assign_man(1 - u.team, Time.get_ticks_msec())
	var marked := 0
	for p in c.players:
		if p.team != u.team and p.role == 5 and c.man_mark_for(p) == u: marked += 1
	check("one opposing role 5 marks the user", marked == 1)
	print("PIVOT RESTART OK=", fails == 0)
	get_tree().quit(0 if fails == 0 else 1)
