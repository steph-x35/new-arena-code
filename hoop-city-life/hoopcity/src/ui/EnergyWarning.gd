extends Label
## Transient, non-interactive HUD feedback shared by solo and matches.
var animation: Tween

func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_top = 190.0
	custom_minimum_size = Vector2(0, 55)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 36)
	add_theme_color_override("font_color", Color(1.0, 0.78, 0.30))
	add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	add_theme_constant_override("outline_size", 5)
	modulate.a = 0.0

func show_warning() -> void:
	if animation != null and animation.is_valid():
		animation.kill()
	text = Loc.t("match.energy_low")
	modulate.a = 0.0
	animation = create_tween()
	animation.tween_property(self, "modulate:a", 1.0, 0.18)
	animation.tween_interval(1.25)
	animation.tween_property(self, "modulate:a", 0.0, 0.50)
