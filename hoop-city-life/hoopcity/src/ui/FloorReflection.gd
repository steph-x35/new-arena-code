extends Node2D
## A lightweight 2D mirror of the actual animated pose on polished floors.
var pose := {}
var colours := {}
var height := 64.0
var facing := 1.0

func update_reflection(at: Vector2, h: float, direction: float, p: Dictionary, c: Dictionary, depth := 1.0) -> void:
	position = at
	scale = Vector2(depth, -depth * 0.46)
	height = h
	facing = direction
	pose = p.duplicate(true)
	# The mirror does not need the complicated dunk spin transform, ball or gear.
	pose.erase("dunk")
	colours = c
	queue_redraw()

func _ready() -> void:
	z_index = -1
	modulate = Color(0.78, 0.85, 0.94, 0.20)

func _draw() -> void:
	if not colours.is_empty():
		Avatar.draw_body(self, Vector2.ZERO, height, facing, pose, colours, false, false, false)
