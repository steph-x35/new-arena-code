extends Node2D
## Draw the same HCL avatar and poses into a small transparent billboard.
## The court simulation still owns all NPC movement, identity and ball state.
var court
var npc_index := 0

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if court == null or npc_index >= court.npcs.size():
		return
	var npc: Dictionary = court.npcs[npc_index]
	var kind := Avatar.IDLE
	var amount := 0.0
	var state: String = npc.get("state", "wait")
	if state in ["wait", "relocate"]:
		kind = Avatar.DRIBBLE
	elif state == "shoot":
		kind = Avatar.SHOOT
		amount = clampf(float(npc.get("t", 0.0)), 0.0, 1.0)
	elif bool(npc.get("moving", false)):
		kind = Avatar.RUN
	# Render the original HCL identity at a higher resolution and adult
	# proportions; the sprite's pixel scale places the feet on the floor.
	var base := Vector2(128, 238)
	var height := 150.0
	var xform := Transform2D()
	if state == "rest" and not court.outdoor:
		xform = Transform2D(0.0, Vector2.ONE, 0.0, base) * Transform2D(0.0, Vector2(1.0, 0.68)) * Transform2D(0.0, Vector2.ONE, 0.0, -base)
	if state == "defend":
		kind = Avatar.DEFEND
	elif state == "dribble":
		kind = Avatar.DRIBBLE
	var pose: Dictionary = Avatar.pose(kind, court.dribble_t, amount, "", bool(npc.get("moving", false)))
	pose["head_scale"] = 0.82
	Avatar.draw_body(self, base, height, float(npc.get("face", -1.0)),
		pose, npc["look"], state in ["wait", "relocate"], false, true, 11.0, xform)
