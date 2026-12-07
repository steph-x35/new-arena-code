extends Control
## A small, original coach portrait matching the in-world animated character.
var look := {}
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	look = Avatar.colours(false, Color(0.18, 0.38, 0.48))
	look["skin"] = Color(0.62, 0.42, 0.29)
	look["hair"] = Color(0.20, 0.18, 0.16)
	look["hst"] = 2
	look["shorts"] = Color(0.15, 0.22, 0.27)
	queue_redraw()
func _draw() -> void:
	draw_circle(Vector2(45, 49), 40, Color(0.90, 0.81, 0.64))
	draw_arc(Vector2(45, 49), 40, 0, TAU, 48, Color(0.32, 0.23, 0.19), 3.0)
	Avatar.draw_body(self, Vector2(45, 84), 55, 1.0, Avatar.pose(Avatar.IDLE, 0.0), look, false, false, false)
