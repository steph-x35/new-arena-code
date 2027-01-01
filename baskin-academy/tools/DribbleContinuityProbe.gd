extends Node
var fails := 0
var checks := 0
func check(label: String, ok: bool) -> void:
	checks += 1
	if not ok: fails += 1
	print(("OK: " if ok else "FAIL: ") + label)
func _ready() -> void:
	var p := BallPlayer.new()
	p.visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(p)
	# Compare the actual ball trajectory against the HCL formula at each phase.
	p.has_ball = true
	p.hand_side = -1.0
	for kind in ["crossover", "behind", "hand_switch", "between", "spin", "euro", "dropstep"]:
		p.move_kind = kind
		p.move_duration = 0.45
		for fraction in [0.0, 0.25, 0.5, 0.75, 0.999]:
			p.move_t = p.move_duration * (1.0 - fraction)
			var off: Dictionary = p._dribble_ball_offset_raw()
			var expected_x: float = lerpf(-p.hand_side, p.hand_side, smoothstep(0.0, 1.0, fraction)) * 64.0 * p.height_f * 0.34
			var expected_h: float = Court.BALL_R + absf(cos(fraction * PI)) * 64.0 * p.height_f * 0.48
			check(kind + " HCL ball path", absf(float(off["x"]) - expected_x) < 0.01 and absf(float(off["h"]) - expected_h) < 0.01)
	p.anim_t = 123.0
	p.move_t = 0.0
	p._dribble_phase = 1.0
	p.velocity = Vector2.ZERO
	p._press_t = 0.0
	var height_before: float = p._dribble_ball_offset_raw()["h"]
	p.velocity = Vector2(300, 0)
	check("speed change does not teleport bounce phase", absf(p._dribble_ball_offset_raw()["h"] - height_before) < 0.01)
	p._press_t = 0.3
	check("pressure change does not teleport ball height", absf(p._dribble_ball_offset_raw()["h"] - height_before) < 0.01)
	p._press_t = 0.0
	var travel := 0.0
	for i in 60:
		var old_phase: float = p._dribble_phase
		p._update_dribble_cycle(1.0 / 60.0)
		travel += fposmod(p._dribble_phase - old_phase, PI / 1.15)
	var cycles: float = travel * 1.15 / PI
	check("dribble matches HCL cadence", absf(cycles - 4.2 * 1.15 / PI) < 0.02)
	var hb: float = 64.0 * p.height_f
	var low_ball := Avatar.drib_hand_at(0.0, 0.0, hb, Vector2(0.3, Court.BALL_R / hb), Court.BALL_R, 1.0, true)
	var high_ball := Avatar.drib_hand_at(0.0, 0.0, hb, Vector2(0.3, 0.55 + Court.BALL_R / hb), Court.BALL_R, 1.0, true)
	check("hand detaches while ball reaches floor", -low_ball.y > Court.BALL_R * 2.0 + 8.0)
	check("rebound meets hand at top", absf(high_ball.y + hb * 0.55 + Court.BALL_R * 2.0) < 0.1)
	p.queue_free()
	await get_tree().process_frame
	print("DRIBBLE CONTINUITY: %d checks, %d failures" % [checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
