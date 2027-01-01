extends Control
## Ten compact, readable squares, derived from the actual 1..99 rating.
var rating := 50
var colour := Color.WHITE

func _ready() -> void:
	custom_minimum_size = Vector2(135, 28)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var gap := 3.0
	var cell: float = (size.x - 9.0 * gap) / 10.0
	var height: float = minf(size.y, cell)
	for i in 10:
		var rect := Rect2(i * (cell + gap), (size.y - height) * 0.5, cell, height)
		draw_rect(rect, Color(0.17, 0.19, 0.23))
		var fill: float = clampf((float(rating) - i * 10.0) / 10.0, 0.0, 1.0)
		if fill > 0.0:
			draw_rect(Rect2(rect.position, Vector2(rect.size.x * fill, rect.size.y)), colour)
