extends Control
## Brief, unobtrusive feedback over the first-person view. No gameplay logic.
var remaining := 0.0
var duration := 0.8
var kind := ""

func play_effect(which: String) -> void:
	kind = which
	duration = 0.65 if which == "green" else 0.85
	remaining = duration
	visible = true
	queue_redraw()

func _process(delta: float) -> void:
	if remaining > 0.0:
		remaining = maxf(0.0, remaining - delta)
		visible = remaining > 0.0
		queue_redraw()

func _draw() -> void:
	if remaining <= 0.0:
		return
	var t: float = 1.0 - remaining / duration
	var alpha: float = (1.0 - t) * 0.65
	var color := Color(0.34, 1.0, 0.46, alpha) if kind == "green" else Color(1.0, 0.76, 0.26, alpha)
	var center := Vector2(size.x * 0.5, size.y * 0.35)
	var radius: float = lerpf(18.0, 80.0 if kind == "dunk" else 62.0, t)
	draw_arc(center, radius, 0, TAU, 48, color, 3.0)
	for i in 8:
		var angle: float = TAU * float(i) / 8.0 + 0.15
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(center + direction * (radius + 7.0), center + direction * (radius + 16.0 * (1.0 - t)), color, 2.0, true)
