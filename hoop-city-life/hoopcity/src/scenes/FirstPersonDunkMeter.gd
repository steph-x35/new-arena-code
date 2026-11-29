extends Control
## Screen-space counterpart of SoloCourt's 2D dunk timing ring.
var progress := 0.0
var window := Vector2(0.75, 1.0)

func _draw() -> void:
	var bar := Rect2(Vector2(0, 12), Vector2(size.x, 14))
	draw_rect(bar.grow(3), Color(0.06, 0.07, 0.09, 0.85))
	draw_rect(bar, Color(0.34, 0.35, 0.36, 0.95))
	draw_rect(Rect2(bar.position + Vector2(bar.size.x * window.x, 0), Vector2(bar.size.x * (window.y - window.x), bar.size.y)), Color(0.30, 0.88, 0.39))
	var x: float = bar.position.x + bar.size.x * clampf(progress, 0.0, 1.0)
	draw_line(Vector2(x, 7), Vector2(x, 31), Color.WHITE, 4.0, true)
