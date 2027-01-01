extends Node2D
## Exercise the same input path as the visible shoot button, not the Court API alone.
var fails := 0
func check(label: String, ok: bool) -> void:
	print(("OK " if ok else "FAIL ") + label)
	if not ok:
		fails += 1

func _ready() -> void:
	Game.profile["next_match_mode"] = "full"
	Game.profile["baskin_role"] = 3
	Game.profile["baskin_onboarded"] = true
	Game.profile["baskin_onboarding"] = true # stale saved objective must not reappear
	var scene = load("res://src/match/MatchScene.tscn").instantiate()
	add_child(scene)
	await get_tree().process_frame
	var c = scene.court
	var u: BallPlayer = c.user
	check("no mission from stale profile", not c.onboarding and scene.onboard_banner == null)
	for swapped in [false, true]:
		c._ends_swapped = swapped
		c.jump_pending = false
		c.finished = false
		c._start_free_throws_instant(u, 2)
		u.catch_guard_t = 1.0
		u.shot_charge = -1.0
		c._ft_ready = false
		scene._shoot_down()
		check("covered transition cannot charge", u.shot_charge < 0.0)
		c._ft_ready = true
		scene._shoot_down()
		check("role 3 side throw starts through button despite catch guard", u.shot_charge == 0.0 and c.ft_side)
		await get_tree().physics_frame
		await get_tree().physics_frame
		check("charge survives dead-ball restart", u.shot_charge > 0.0)
		scene._shoot_up()
		check("role 3 release launches free throw at side hoop", c.ball.live and c.ball.is_free_throw and c.ball.shot_is_side)
		c.ft_active = false
		c._ft_ready = false
		u.shot_charge = -1.0
	print("ROLE3 FREE THROW OK=", fails == 0)
	get_tree().quit(0 if fails == 0 else 1)
