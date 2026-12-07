extends Node2D
## Simple traffic agent: drives its lane, brakes for the car ahead and for red lights.

var dir := 1
var speed := 200.0
var base_speed := 200.0
var col := Color.RED
var night := 0.0
const LANE_A := 380.0
const LANE_B := 480.0

func setup(x: float, d: int) -> void:
	dir = d
	position = Vector2(x, LANE_A if d > 0 else LANE_B)
	base_speed = randf_range(150, 300)
	speed = base_speed
	var palette := [Color(0.76, 0.64, 0.24), Color(0.34, 0.42, 0.49), Color(0.69, 0.70, 0.69), Color(0.22, 0.25, 0.29), Color(0.56, 0.30, 0.27)]
	col = palette[randi() % palette.size()]
	z_index = 5

func set_night(v: float) -> void:
	# Repaint only on whole light steps: headlights switch on/off at a
	# threshold, everything finer is handled by the global day/night tint.
	var step := roundf(v / 0.15) * 0.15
	if absf(step - night) < 0.001:
		return
	night = step
	queue_redraw()

## Cars in the same lane, cached once instead of rescanning every child of the
## scene on every frame. The old loop walked the whole scene tree per car, per
## frame -- with eight cars that is a scan of everything sixty times a second,
## which is what made walking through the city stutter.
var _lane_mates: Array = []
var _rescan := 0.0

func _refresh_lane_mates() -> void:
	_lane_mates.clear()
	var parent := get_parent()
	if parent == null:
		return
	for c in parent.get_children():
		if c == self or c.get_script() != get_script():
			continue
		if absf(c.position.y - position.y) > 10.0:
			continue
		_lane_mates.append(c)

func _process(delta: float) -> void:
	# Lane membership never changes, so this only has to run once.
	_rescan -= delta
	if _lane_mates.is_empty() and _rescan <= 0.0:
		_refresh_lane_mates()
		_rescan = 2.0

	# brake for the car ahead in the same lane
	var blocked := false
	for c in _lane_mates:
		if not is_instance_valid(c):
			continue
		var ahead: float = (c.position.x - position.x) * dir
		if ahead > 0 and ahead < 150:
			blocked = true
			break
	# traffic light every 900px: red for part of the cycle
	var light_red := StreetTraffic.cars_stop()
	var next_light: float = (floor(position.x / StreetTraffic.CROSSING_INTERVAL) + (1 if dir > 0 else 0)) * StreetTraffic.CROSSING_INTERVAL
	var dist_light: float = (next_light - position.x) * dir
	if light_red and dist_light > 0 and dist_light < 160:
		blocked = true

	speed = lerpf(speed, 0.0 if blocked else base_speed, 4.0 * delta)
	position.x += dir * speed * delta
	if position.x > 1900: position.x = -1900
	if position.x < -1900: position.x = 1900
	# The car's ARTWORK does not change as it drives -- only its position does,
	# and moving a Node2D already redraws it. Repainting by hand every frame
	# just burned time.

func _draw() -> void:
	# Layered side silhouette: rounded-looking body, sloping cabin, windows,
	# wheel hubs and bumpers, while keeping the game's illustrated palette.
	var body := col.lerp(col.darkened(0.5), night)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(dir, 1))
	draw_colored_polygon(PackedVector2Array([Vector2(-41,-7), Vector2(-39,-22), Vector2(-32,-27), Vector2(-20,-29), Vector2(-12,-42), Vector2(12,-43), Vector2(24,-29), Vector2(37,-25), Vector2(42,-17), Vector2(41,-7)]), body.darkened(0.18))
	draw_colored_polygon(PackedVector2Array([Vector2(-39,-12), Vector2(-37,-23), Vector2(-30,-27), Vector2(29,-27), Vector2(38,-23), Vector2(40,-12)]), body)
	draw_colored_polygon(PackedVector2Array([Vector2(-17,-29), Vector2(-10,-40), Vector2(0,-40), Vector2(0,-29)]), Color(0.24,0.35,0.39))
	draw_colored_polygon(PackedVector2Array([Vector2(3,-40), Vector2(11,-40), Vector2(21,-29), Vector2(3,-29)]), Color(0.32,0.44,0.47))
	draw_line(Vector2(-12,-38), Vector2(-5,-38), Color(0.83,0.91,0.91,0.45), 1.5)
	draw_line(Vector2(1,-28), Vector2(1,-11), body.darkened(0.35), 1)
	draw_line(Vector2(5,-24), Vector2(11,-24), Color(0.85,0.85,0.82,0.65), 1.5)
	for x in [-25.0, 25.0]:
		draw_circle(Vector2(x,-7), 9, Color(0.08,0.09,0.10))
		draw_circle(Vector2(x,-7), 4.5, Color(0.53,0.56,0.56))
		draw_circle(Vector2(x,-7), 2, Color(0.27,0.29,0.30))
	draw_rect(Rect2(35,-21,5,5), Color(1.0,0.91,0.70))
	draw_rect(Rect2(-40,-21,4,6), Color(0.72,0.20,0.16))
	draw_line(Vector2(-40,-10), Vector2(-34,-10), Color(0.7,0.7,0.66), 2)
	draw_line(Vector2(35,-10), Vector2(42,-10), Color(0.7,0.7,0.66), 2)
	if night > 0.2:
		draw_colored_polygon(PackedVector2Array([Vector2(40,-19), Vector2(160,-28), Vector2(160,8)]), Color(1,0.95,0.7,0.13 * night))
	draw_set_transform(Vector2.ZERO)
