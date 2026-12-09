extends Control
## Zoom using the same shared avatar and profile as the in-game character.
func _ready() -> void:
	custom_minimum_size = Vector2(330, 300)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.10, 0.15))
	var h: float = minf(size.x, size.y) * 3.0
	var center := Vector2(size.x * 0.5, size.y * 0.43)
	var look := Avatar.colours(true)
	look["hst"] = Game.hair_style()
	Avatar.draw_body(self, center + Vector2(0, h * 0.94), h, 0.0, Avatar.pose(Avatar.IDLE, 0.0), look, false, false, false)
