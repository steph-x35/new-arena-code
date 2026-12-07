extends Node2D
## Small illustrated city traffic signal, kept in sync with the real cars.
var last_red := false
var initialized := false

func _ready() -> void:
	z_index = 4
	set_process(true)

func _process(_delta: float) -> void:
	var red := StreetTraffic.cars_stop()
	if not initialized or red != last_red:
		initialized = true
		last_red = red
		queue_redraw()

func _draw() -> void:
	draw_line(Vector2(0, 0), Vector2(0, -104), Color(0.19, 0.21, 0.22), 5)
	draw_rect(Rect2(-11, -130, 22, 50), Color(0.14, 0.16, 0.17))
	draw_rect(Rect2(-9, -128, 18, 46), Color(0.25, 0.27, 0.27))
	draw_circle(Vector2(0, -118), 5, Color(1.0, 0.25, 0.19) if last_red else Color(0.35, 0.13, 0.12))
	draw_circle(Vector2(0, -105), 5, Color(0.36, 0.31, 0.15))
	draw_circle(Vector2(0, -92), 5, Color(0.22, 0.85, 0.39) if not last_red else Color(0.12, 0.32, 0.17))
