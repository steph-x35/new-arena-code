extends Control
## Zoom using the same shared avatar and profile as the in-game character.
var change_glow := 0.0
var change_tween: Tween

func play_change_effect() -> void:
	if change_tween and change_tween.is_valid(): change_tween.kill()
	change_glow = 1.0
	queue_redraw()
	change_tween = create_tween()
	change_tween.tween_method(func(amount: float):
		change_glow = amount
		queue_redraw(), 1.0, 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _ready() -> void:
	custom_minimum_size = Vector2(250, 270) if OS.has_feature("iphone_beta") else Vector2(330, 300)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.10, 0.15))
	var h: float = minf(size.x, size.y) * 3.0
	var center := Vector2(size.x * 0.5, size.y * 0.43)
	var look := Avatar.colours(true)
	look["hst"] = Game.hair_style()
	Avatar.draw_body(self, center + Vector2(0, h * 0.94), h, 0.0, Avatar.pose(Avatar.IDLE, 0.0), look, false, false, false)

	if change_glow > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.75, 1.0, 0.11 * change_glow))
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(0.62, 0.82, 1.0, 0.7 * change_glow), false, 3.0)
