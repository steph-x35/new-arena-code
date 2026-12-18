extends RefCounted
class_name CourtStage
## THE court. One perspective half-court used everywhere -- solo shooting and
## full games alike -- so the venue never changes shape between modes. The only
## thing that varies is the surrounding: an indoor arena in wood, or an outdoor
## street court with trees and graffiti.
##
## Geometry is defined once here, in a simple two-point perspective: the
## baseline sits at the FAR end (small), the near edge of the court is at the
## bottom of the screen (large). `depth01` is 0 at the baseline and 1 at the
## near edge, and `squash()` converts a depth into the horizontal scale at that
## depth, which is what makes lines converge correctly.

## Court dimensions in the drawing space. The half court is 50 ft wide by
## 47 ft deep; we keep that ratio so the paint and the arc land where they
## should relative to the hoop.
const HALF_W_FT := 25.0        # from centre line of court to sideline
const DEPTH_FT := 47.0         # baseline to half-court
const PAINT_HALF_FT := 8.0     # the key is 16 ft wide
const PAINT_DEEP_FT := 19.0    # free-throw line is 19 ft from the baseline
const ARC_FT := 22.15          # three point radius, matching ShotSystem
const RIM_FROM_BASE_FT := 5.25 # rim centre sits 63 inches off the baseline

## Screen anchors. BASE_Y is the far baseline, NEAR_Y the closest floor line.
const BASE_Y := -60.0
const NEAR_Y := 300.0
const BASE_HALF_W := 300.0     # half width of the court AT the baseline
const NEAR_HALF_W := 900.0     # half width at the near edge -- the perspective
const CENTRE_X := 0.0

## Where the rim hangs, in screen space. The backboard stands on the baseline,
## so the rim is slightly in front of it and well above the floor.
const RIM_Y := -250.0
const RIM_HALF := 42.0

static func depth_of_ft(ft: float) -> float:
	## Convert "feet from the baseline" into 0..1 depth.
	return clampf(ft / DEPTH_FT, 0.0, 1.0)

static func y_at(d: float) -> float:
	## Screen Y for a depth. Non-linear so the near floor spreads out, which is
	## what a real camera does.
	var e: float = pow(clampf(d, 0.0, 1.0), 0.86)
	return lerpf(BASE_Y, NEAR_Y, e)

static func half_w_at(d: float) -> float:
	var e: float = pow(clampf(d, 0.0, 1.0), 0.86)
	return lerpf(BASE_HALF_W, NEAR_HALF_W, e)

static func scale_at(d: float) -> float:
	## How big a player standing at this depth should be drawn.
	return half_w_at(d) / BASE_HALF_W * 0.42

## Map a court position -- x in feet either side of the centre, ft from the
## baseline -- onto the screen.
static func to_screen(x_ft: float, from_base_ft: float) -> Vector2:
	var d: float = depth_of_ft(from_base_ft)
	var hw: float = half_w_at(d)
	return Vector2(CENTRE_X + (x_ft / HALF_W_FT) * hw, y_at(d))

## Inverse: which court position is under this screen point. Used to keep the
## player's movement honest in perspective.
static func to_court(p: Vector2) -> Vector2:
	var e: float = clampf((p.y - BASE_Y) / (NEAR_Y - BASE_Y), 0.0, 1.0)
	var d: float = pow(e, 1.0 / 0.86)
	var hw: float = half_w_at(d)
	return Vector2((p.x - CENTRE_X) / maxf(hw, 1.0) * HALF_W_FT, d * DEPTH_FT)

# --------------------------------------------------------------- environment
## Indoor arena: wood panelling, banners, a lit ceiling. Drawn behind the floor.
static func draw_indoor_backdrop(c: CanvasItem, w: float, h: float) -> void:
	var top: float = -h * 0.5
	# deep wood back wall
	c.draw_rect(Rect2(-w * 0.5, top, w, BASE_Y - top + 40.0), Color(0.30, 0.19, 0.12))
	# vertical panelling
	var x: float = -w * 0.5
	while x < w * 0.5:
		c.draw_line(Vector2(x, top), Vector2(x, BASE_Y + 40.0),
			Color(0.24, 0.15, 0.09, 0.55), 3.0)
		x += 78.0
	# horizontal rails
	for k in 3:
		var y: float = top + 60.0 + k * 70.0
		c.draw_line(Vector2(-w * 0.5, y), Vector2(w * 0.5, y),
			Color(0.38, 0.25, 0.15, 0.7), 5.0)
	# stand of seats above the baseline
	c.draw_rect(Rect2(-w * 0.5, BASE_Y - 120.0, w, 120.0), Color(0.16, 0.18, 0.26))
	for row in 3:
		var sy: float = BASE_Y - 108.0 + row * 36.0
		var sx: float = -w * 0.5 + 20.0
		while sx < w * 0.5:
			c.draw_rect(Rect2(sx, sy, 26.0, 24.0), Color(0.22, 0.26, 0.38))
			# a sprinkling of spectators
			if int(sx + row * 37.0) % 3 == 0:
				c.draw_circle(Vector2(sx + 13.0, sy + 6.0), 9.0,
					Color.from_hsv(fmod(absf(sx) * 0.011 + row * 0.2, 1.0), 0.35, 0.62))
			sx += 34.0
	# lit ceiling strip
	c.draw_rect(Rect2(-w * 0.5, top, w, 26.0), Color(0.95, 0.94, 0.86, 0.30))

## Street court: sky, trees, a graffiti wall, chain fence. Same court, different
## world around it.
static func draw_street_backdrop(c: CanvasItem, w: float, h: float, t: float) -> void:
	var top: float = -h * 0.5
	# sky
	c.draw_rect(Rect2(-w * 0.5, top, w, BASE_Y - top + 40.0), Color(0.55, 0.72, 0.86))
	# distant blocks
	for k in 9:
		var bx: float = -w * 0.5 + k * (w / 9.0)
		var bh: float = 90.0 + fmod(float(k) * 53.0, 70.0)
		c.draw_rect(Rect2(bx, BASE_Y - bh - 60.0, w / 9.0 - 12.0, bh),
			Color(0.40, 0.44, 0.52))
	# graffiti wall behind the baseline
	c.draw_rect(Rect2(-w * 0.5, BASE_Y - 96.0, w, 96.0), Color(0.62, 0.60, 0.56))
	var tags := [Color(0.86, 0.25, 0.30), Color(0.25, 0.55, 0.82), Color(0.95, 0.72, 0.20)]
	for k in 7:
		var gx: float = -w * 0.5 + 40.0 + k * (w / 7.0)
		var col: Color = tags[k % tags.size()]
		c.draw_circle(Vector2(gx, BASE_Y - 52.0), 22.0, Color(col, 0.75))
		c.draw_line(Vector2(gx - 26.0, BASE_Y - 26.0), Vector2(gx + 30.0, BASE_Y - 70.0),
			Color(col.darkened(0.2), 0.8), 6.0)
	# trees either side
	for sx in [-w * 0.42, w * 0.40]:
		c.draw_rect(Rect2(sx - 10.0, BASE_Y - 150.0, 20.0, 120.0), Color(0.34, 0.24, 0.16))
		for k in 4:
			var sway: float = sin(t * 0.7 + k) * 5.0
			c.draw_circle(Vector2(sx + sway + (k % 2) * 30.0 - 15.0,
				BASE_Y - 165.0 - k * 22.0), 40.0 - k * 4.0, Color(0.20, 0.45, 0.24))
	# chain-link fence across the back
	var fx: float = -w * 0.5
	while fx < w * 0.5:
		c.draw_line(Vector2(fx, BASE_Y - 96.0), Vector2(fx + 18.0, BASE_Y),
			Color(0.75, 0.78, 0.80, 0.30), 1.5)
		c.draw_line(Vector2(fx + 18.0, BASE_Y - 96.0), Vector2(fx, BASE_Y),
			Color(0.75, 0.78, 0.80, 0.30), 1.5)
		fx += 18.0

# --------------------------------------------------------------- the floor
static func draw_floor(c: CanvasItem, indoor: bool) -> void:
	## Parquet in perspective for the arena, asphalt for the street. Boards run
	## across the court and get closer together toward the baseline, which is
	## what sells the depth.
	var steps := 34
	for k in steps:
		var d0: float = float(k) / steps
		var d1: float = float(k + 1) / steps
		var y0: float = y_at(d0)
		var y1: float = y_at(d1)
		var w0: float = half_w_at(d0)
		var w1: float = half_w_at(d1)
		var shade: float = 0.86 + 0.14 * float(k % 2)
		var col: Color
		if indoor:
			# warm maple, alternating plank tone
			col = Color(0.80, 0.60, 0.36) * shade
			col.a = 1.0
		else:
			col = Color(0.44, 0.46, 0.50) * shade
			col.a = 1.0
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(-w0, y0), Vector2(w0, y0),
			Vector2(w1, y1), Vector2(-w1, y1)]), col)

	if indoor:
		# long plank seams running INTO the screen, converging on the vanishing
		# point -- the strongest perspective cue on the floor.
		for i in range(-9, 10):
			var f: float = float(i) / 9.0
			c.draw_line(
				Vector2(f * BASE_HALF_W, y_at(0.0)),
				Vector2(f * NEAR_HALF_W, y_at(1.0)),
				Color(0.62, 0.44, 0.24, 0.30), 2.0)

## All the painted markings, in the same perspective as the floor.
static func draw_lines(c: CanvasItem, paint: Color) -> void:
	var line := Color(0.97, 0.96, 0.92, 0.92)

	# --- the key: a trapezoid, wider at the near end because of perspective
	var d_ft_top: float = 0.0
	var d_ft_bot: float = PAINT_DEEP_FT
	var tl: Vector2 = to_screen(-PAINT_HALF_FT, d_ft_top)
	var tr: Vector2 = to_screen(PAINT_HALF_FT, d_ft_top)
	var br: Vector2 = to_screen(PAINT_HALF_FT, d_ft_bot)
	var bl: Vector2 = to_screen(-PAINT_HALF_FT, d_ft_bot)
	c.draw_colored_polygon(PackedVector2Array([tl, tr, br, bl]), paint)
	for pair in [[tl, tr], [tr, br], [br, bl], [bl, tl]]:
		c.draw_line(pair[0], pair[1], line, 4.0)

	# --- free-throw circle, an ellipse squashed by the perspective
	var ft_c: Vector2 = to_screen(0.0, PAINT_DEEP_FT)
	var ft_rx: float = (6.0 / HALF_W_FT) * half_w_at(depth_of_ft(PAINT_DEEP_FT))
	var circ := PackedVector2Array()
	for k in 41:
		var a: float = TAU * float(k) / 40.0
		circ.append(ft_c + Vector2(cos(a) * ft_rx, sin(a) * ft_rx * 0.34))
	for k in circ.size() - 1:
		c.draw_line(circ[k], circ[k + 1], line, 3.0)

	# --- three point line: straight along the corners, then the arc, all of it
	# projected point by point so it curves the way the floor does.
	var arc := PackedVector2Array()
	var rim_ft := RIM_FROM_BASE_FT
	for k in 61:
		var a: float = PI * float(k) / 60.0
		var x_ft: float = cos(a) * ARC_FT
		var y_ft: float = rim_ft + sin(a) * ARC_FT
		# clamp into the corners, as the real line does
		x_ft = clampf(x_ft, -HALF_W_FT + 3.0, HALF_W_FT - 3.0)
		arc.append(to_screen(x_ft, clampf(y_ft, 0.0, DEPTH_FT)))
	for k in arc.size() - 1:
		c.draw_line(arc[k], arc[k + 1], line, 4.0)
	# the two corner straights down to the baseline
	c.draw_line(to_screen(-HALF_W_FT + 3.0, 0.0), arc[arc.size() - 1], line, 4.0)
	c.draw_line(to_screen(HALF_W_FT - 3.0, 0.0), arc[0], line, 4.0)

	# --- baseline and sidelines
	c.draw_line(to_screen(-HALF_W_FT, 0.0), to_screen(HALF_W_FT, 0.0), line, 5.0)
	c.draw_line(to_screen(-HALF_W_FT, 0.0), to_screen(-HALF_W_FT, DEPTH_FT), line, 5.0)
	c.draw_line(to_screen(HALF_W_FT, 0.0), to_screen(HALF_W_FT, DEPTH_FT), line, 5.0)
	# half-court line at the near edge
	c.draw_line(to_screen(-HALF_W_FT, DEPTH_FT), to_screen(HALF_W_FT, DEPTH_FT), line, 5.0)

	# --- restricted area under the rim
	var ra := PackedVector2Array()
	for k in 25:
		var a2: float = PI * float(k) / 24.0
		ra.append(to_screen(cos(a2) * 4.0, rim_ft + sin(a2) * 4.0))
	for k in ra.size() - 1:
		c.draw_line(ra[k], ra[k + 1], Color(1, 1, 1, 0.5), 3.0)


# ============================================================ MATCH PROJECTION
## The full-court match keeps its simulation in honest top-down coordinates --
## x along the length, y across the width -- because the AI, the passing lanes
## and the collision maths all depend on it. The tilt you see is applied at
## DRAW time only, by these three functions. Nothing in the simulation ever
## learns that the camera is angled.
##
## y = -H/2 is the FAR sideline (small, high on screen)
## y = +H/2 is the NEAR sideline (large, low on screen)

const M_SQUASH := 0.40        # how much the width flattens: a LOW camera
const M_FAR_SCALE := 0.74     # size of a player on the far sideline
const M_NEAR_SCALE := 1.16    # size of a player on the near sideline
const M_LIFT := 60.0          # how far the far side rides up the screen

## 0 at the far sideline, 1 at the near sideline.
static func m_depth(y: float, court_h: float) -> float:
	return clampf((y + court_h * 0.5) / maxf(court_h, 1.0), 0.0, 1.0)

## Project a top-down court point into the tilted view.
static func m_project(p: Vector2, court_h: float) -> Vector2:
	var d: float = m_depth(p.y, court_h)
	# Width narrows hard with distance, so the far sideline is clearly shorter
	# than the near one and the two baselines lean inward -- the court reads as
	# a deep, slanted floor instead of a flat strip.
	var wide: float = lerpf(0.76, 1.16, d)
	return Vector2(p.x * wide, p.y * M_SQUASH - M_LIFT * (1.0 - d))

## How big something standing at this depth should be drawn.
static func m_scale(y: float, court_h: float) -> float:
	return lerpf(M_FAR_SCALE, M_NEAR_SCALE, m_depth(y, court_h))


# ====================================================== SHARED HORIZONTAL COURT
## THE court, drawn once, used by every mode: scrimmage, 1v1, the street court
## and the gym drills. It is always the same full horizontal floor in the same
## perspective -- only the surroundings change (indoor arena vs outdoor park),
## and whether there are other players on it.
##
## `env` is "arena" or "street".
static func draw_full_court(c: CanvasItem, w: float, h: float, env: String,
		t := 0.0) -> void:
	if env == "street":
		_full_street_backdrop(c, w, h, t)
	else:
		_full_arena_backdrop(c, w, h)
	_full_floor(c, w, h, env)

static func _full_arena_backdrop(c: CanvasItem, w: float, h: float) -> void:
	# tiered seating and a dark bowl behind the far sideline
	var far_y: float = m_project(Vector2(0.0, -h * 0.5), h).y
	c.draw_rect(Rect2(-w, far_y - 900.0, w * 2.0, 900.0), Color(0.07, 0.08, 0.13))
	for row in 5:
		var ry: float = far_y - 60.0 - row * 58.0
		c.draw_rect(Rect2(-w, ry, w * 2.0, 46.0),
			Color(0.14, 0.16, 0.24).lerp(Color(0.20, 0.23, 0.33), float(row) / 4.0))
		var sx: float = -w
		while sx < w:
			if int(absf(sx) + row * 31.0) % 4 != 0:
				c.draw_circle(Vector2(sx + 14.0, ry + 20.0), 11.0,
					Color.from_hsv(fmod(absf(sx) * 0.007 + row * 0.17, 1.0), 0.34, 0.60))
			sx += 30.0
	# advertising hoarding along the front of the stand
	c.draw_rect(Rect2(-w, far_y - 58.0, w * 2.0, 56.0), Color(0.11, 0.16, 0.30))

## Quanto e' notte, 0..1, dall'orologio del gioco. Un solo posto che lo
## calcola: le luci del campetto e il cielo devono raccontare la stessa ora.
static func night_amount() -> float:
	var tday: float = Game.day_t() * 24.0 if Game != null else 12.0
	if tday < 6.5 or tday > 19.5:
		return 1.0
	if tday < 8.0:
		return 1.0 - (tday - 6.5) / 1.5
	if tday > 18.0:
		return (tday - 18.0) / 1.5
	return 0.0

# One palette for the outdoor street court in both 2D and 3D.
static func street_colours() -> Dictionary:
	return {"asphalt": Color(0.16, 0.15, 0.14), "key": Color(0.62, 0.27, 0.17),
		"semicircle": Color(0.16, 0.31, 0.25), "sky": Color(0.91, 0.60, 0.43)}

static func _full_street_backdrop(c: CanvasItem, w: float, h: float,
		t: float) -> void:
	var far_y: float = m_project(Vector2(0.0, -h * 0.5), h).y
	# v2.48.3: IL CIELO SEGUE L'OROLOGIO. Prima restava azzurro a mezzanotte
	# mentre i fari si accendevano: campetto di giorno con le luci accese.
	var night: float = night_amount()
	# v2.49.1: con GRAFICA BASSA il cielo di notte resta lo stesso, ma senza
	# stelle ne' finestre accese: e' un interruttore che c'e' gia' nelle
	# Impostazioni, non una cosa nuova da imparare — e sui telefoni lenti
	# toglie un altro centinaio di comandi a frame.
	var cheap: bool = bool(Settings.get_v("lowgfx", false))
	var sky: Color = street_colours()["sky"].lerp(Color(0.045, 0.06, 0.14), night)
	c.draw_rect(Rect2(-w, far_y - 900.0, w * 2.0, 900.0), sky)
	if night > 0.02:
		# la citta' accesa rischiara l'orizzonte
		c.draw_rect(Rect2(-w, far_y - 300.0, w * 2.0, 300.0),
			Color(0.42, 0.26, 0.22, 0.22 * night))
		# stelle: deterministiche (nessun randf: il fondale si ridisegna).
		# v2.49.1: 34 invece di 70, solo nella fascia che la camera puo'
		# mostrare — sono puntini da 1,7 px, il cielo non cambia.
		for k in (0 if cheap else 34):
			var sx: float = -1600.0 + fmod(float(k) * 271.3 + 40.0, 3200.0)
			var sy: float = far_y - 880.0 + fmod(float(k) * 137.7, 560.0)
			var br: float = 0.25 + 0.60 * absf(sin(float(k) * 12.9898))
			c.draw_circle(Vector2(sx, sy), 1.7, Color(1, 0.97, 0.88, br * night))
	# sky and city block
	# v2.49.1: PRESTAZIONI. Il fondale si ridisegna ogni frame (qui non e'
	# rasterizzato come l'arena) e il giro largo [w = 2800] costava ~970
	# comandi di disegno A FRAME: e' quello che faceva scattare il campetto.
	# La camera non mostra mai oltre +/-1600 px, quindi il resto era lavoro
	# buttato. Stesso disegno, un quarto dei comandi.
	var xf: float = minf(w, 1600.0)
	var bx: float = -xf
	var i := 0
	while bx < xf:
		var bh: float = 150.0 + fmod(float(i) * 97.0, 220.0)
		var bcol: Color = Color(0.38, 0.42, 0.50).lerp(
			Color(0.30, 0.33, 0.42), fmod(float(i) * 0.3, 1.0))
		c.draw_rect(Rect2(bx, far_y - 120.0 - bh, 150.0, bh),
			bcol.lerp(Color(0.05, 0.06, 0.11), night))
		if night > 0.02 and not cheap:
			# finestre accese: e' quello che rende "citta' di notte" in 4 px
			for wy in 3:
				for wx in 2:
					if int(i * 7 + wy * 3 + wx) % 3 != 0:
						continue
					c.draw_rect(Rect2(bx + 22.0 + wx * 46.0,
						far_y - 100.0 - bh + 26.0 + wy * 42.0, 18.0, 22.0),
						Color(1.0, 0.86, 0.52, 0.55 * night))
		bx += 175.0
		i += 1
	# Nearer neighbourhood behind the fence: alternating brick homes and
	# apartment blocks with side faces, windows and recessed ground floors.
	# The older muted skyline remains behind them for atmospheric depth.
	var home_x := -xf - 60.0
	var block := 0
	while home_x < xf:
		var width: float = 180.0 + float(block % 3) * 25.0
		var height: float = 180.0 + float((block * 83) % 145)
		var roof: float = far_y - 125.0 - height
		var wall: Color = [Color(0.51, 0.34, 0.30), Color(0.46, 0.47, 0.48), Color(0.59, 0.51, 0.43)][block % 3]
		wall = wall.lerp(Color(0.11, 0.12, 0.17), night * 0.75)
		c.draw_colored_polygon(PackedVector2Array([Vector2(home_x + width, roof), Vector2(home_x + width + 22, roof - 14), Vector2(home_x + width + 22, far_y - 140), Vector2(home_x + width, far_y - 125)]), wall.darkened(0.26))
		c.draw_rect(Rect2(home_x, roof, width, height), wall)
		c.draw_rect(Rect2(home_x - 3, roof - 6, width + 6, 7), wall.darkened(0.28))
		for row in int((height - 45.0) / 43.0):
			for column in int((width - 20.0) / 40.0):
				var wp := Vector2(home_x + 15.0 + column * 40.0, roof + 18.0 + row * 43.0)
				c.draw_rect(Rect2(wp, Vector2(24, 30)), Color(0.12, 0.15, 0.19).lerp(Color(0.05, 0.06, 0.10), night))
				if night > 0.1 and (row * 3 + column + block) % 4 == 0 and not cheap:
					c.draw_rect(Rect2(wp + Vector2(3, 3), Vector2(18, 24)), Color(0.95, 0.75, 0.43, 0.5 * night))
				c.draw_line(wp + Vector2(12, 2), wp + Vector2(12, 28), Color(0.70, 0.68, 0.61, 0.55), 1.5)
				c.draw_line(wp + Vector2(-2, 31), wp + Vector2(26, 31), wall.lightened(0.24), 2.0)
		# Sidewalk storefront / doorway at the foot of the block.
		c.draw_rect(Rect2(home_x + 8, far_y - 154, width - 16, 29), wall.darkened(0.38))
		c.draw_rect(Rect2(home_x + 17, far_y - 149, width * 0.42, 22), Color(0.15, 0.24, 0.26).lerp(Color(0.06, 0.08, 0.11), night))
		c.draw_rect(Rect2(home_x + width - 42, far_y - 150, 23, 25), Color(0.18, 0.19, 0.20))
		home_x += width + 25.0
		block += 1
	# trees behind the fence — foliage follows season (dry + drop in autumn)
	var fol: float = WeatherArt.foliage()
	var leaf: Color = WeatherArt.leaf_color().lerp(Color(0.04, 0.08, 0.07), night)
	var tx: float = -xf + 120.0
	while tx < xf:
		c.draw_rect(Rect2(tx - 9.0, far_y - 190.0, 18.0, 120.0), Color(0.32, 0.23, 0.15))
		if fol > 0.05:
			for k in 3:
				c.draw_circle(Vector2(tx + sin(t * 0.6 + k) * 5.0 + (k - 1) * 26.0,
					far_y - 210.0 - k * 20.0), (42.0 - k * 6.0) * lerpf(0.35, 1.0, fol),
					Color(leaf.r, leaf.g, leaf.b, fol))
			if WeatherArt.season() == "autumn":
				for k in 5:
					var ly: float = far_y - 210.0 + fmod(t * 50.0 + float(k) * 37.0 + tx, 180.0)
					c.draw_circle(Vector2(tx + sin(t + k) * 30.0, ly), 3.0, Color(0.62, 0.32, 0.10, 0.7))
		else:
			for k in 4:
				var a: float = -2.4 + k * 0.55
				c.draw_line(Vector2(tx, far_y - 190.0),
					Vector2(tx + cos(a) * 40.0, far_y - 190.0 + sin(a) * 30.0),
					Color(0.32, 0.23, 0.15), 3.0)
			if WeatherArt.season() == "winter" or WeatherArt.weather() == "snow":
				c.draw_circle(Vector2(tx, far_y - 200.0), 16.0, Color(0.94, 0.96, 1.0, 0.7))
		tx += 380.0
	WeatherArt.draw_sky_weather(c, Vector2(-w, far_y - 900.0), Vector2(w * 2.0, 900.0), t)
	if WeatherArt.weather() == "snow" or WeatherArt.season() == "winter":
		c.draw_rect(Rect2(-w, far_y - 40.0, w * 2.0, 50.0), Color(0.92, 0.94, 0.98, 0.40))
	# graffiti wall + chain fence
	c.draw_rect(Rect2(-w, far_y - 120.0, w * 2.0, 120.0),
		Color(0.60, 0.58, 0.55).lerp(Color(0.17, 0.18, 0.22), night))
	var tags := [Color(0.86, 0.25, 0.30), Color(0.25, 0.55, 0.82), Color(0.95, 0.72, 0.20)]
	var gx: float = -xf + 90.0
	var gi := 0
	while gx < xf:
		# al centro del muro no tag casuali: lì vive il piece col nome della
		# carriera (disegnato da SoloCourt sopra il backdrop)
		if absf(gx) < 230.0:
			gx += 300.0
			gi += 1
			continue
		var col: Color = tags[gi % tags.size()]
		c.draw_circle(Vector2(gx, far_y - 66.0), 26.0, Color(col, 0.7))
		c.draw_line(Vector2(gx - 32.0, far_y - 30.0), Vector2(gx + 36.0, far_y - 96.0),
			Color(col.darkened(0.25), 0.75), 7.0)
		gx += 300.0
		gi += 1
	# RETE A MAGLIE: la stessa diagonale incrociata di prima, ma come DUE
	# polilinee a zig-zag invece di 280 singole linee. Era il singolo pezzo
	# piu' caro del fondale (560 comandi a frame) per 1,5 px di spessore.
	var fence_col := Color(0.78, 0.80, 0.82, 0.28)
	var fence_dn := PackedVector2Array()
	var fence_up := PackedVector2Array()
	var fx: float = -xf
	var fk := 0
	while fx <= xf:
		var top_y: float = far_y - 120.0
		if fk % 2 == 0:
			fence_dn.append(Vector2(fx, top_y))
			fence_up.append(Vector2(fx, far_y))
		else:
			fence_dn.append(Vector2(fx, far_y))
			fence_up.append(Vector2(fx, top_y))
		fx += 20.0
		fk += 1
	c.draw_polyline(fence_dn, fence_col, 1.5)
	c.draw_polyline(fence_up, fence_col, 1.5)

## Deterministic asphalt cracks in court coordinates, shared by 2D and 3D.
static func asphalt_cracks(w: float, h: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 104729
	# Consume the surface-patch choices used by the 2D renderer first.
	for patch in 11:
		rng.randf_range(-w * 0.46, w * 0.46)
		rng.randf_range(-h * 0.44, h * 0.44)
		rng.randf_range(20, 54)
		rng.randf_range(7, 18)
	var paths: Array = []
	for crack in 24:
		var pt := Vector2(rng.randf_range(-w * 0.42, w * 0.42), rng.randf_range(-h * 0.40, h * 0.40))
		var dir := Vector2(rng.randf_range(0.5, 1.0) * (-1.0 if crack % 2 == 0 else 1.0), rng.randf_range(-0.5, 0.5)).normalized()
		var line := PackedVector2Array([pt])
		var branch_line := PackedVector2Array()
		for segment in rng.randi_range(3, 7):
			var next: Vector2 = pt + dir.rotated(rng.randf_range(-0.65, 0.65)) * rng.randf_range(12, 28)
			next.x = clampf(next.x, -w * 0.49, w * 0.49)
			next.y = clampf(next.y, -h * 0.49, h * 0.49)
			if segment == 2:
				var branch: Vector2 = pt + dir.rotated(0.8) * rng.randf_range(9, 20)
				branch.x = clampf(branch.x, -w * 0.49, w * 0.49)
				branch.y = clampf(branch.y, -h * 0.49, h * 0.49)
				branch_line = PackedVector2Array([pt, branch])
			line.append(next)
			pt = next
		paths.append(line)
		if not branch_line.is_empty(): paths.append(branch_line)
	return paths

## ============================================================ PARQUET
## Il colore del parquet indoor, scelto nelle Impostazioni. Quattro scelte e
## basta: classico, nero, blu notte, rovere scuro. Un solo posto che le
## definisce — il campo le legge da qui, quindi nessun "colore mio" sparso.
const FLOOR_STYLES := 4

static func floor_style() -> int:
	return clampi(int(Settings.get_v("floor_style", 0)), 0, FLOOR_STYLES - 1)

## Chiave di traduzione del nome (l'indice e' quello salvato in Settings).
static func floor_name_key(i: int) -> String:
	match clampi(i, 0, FLOOR_STYLES - 1):
		1: return "floor.black"
		2: return "floor.navy"
		3: return "floor.walnut"
		_: return "floor.classic"

## Tutti i colori del pavimento in un dizionario: base, doghe, fughe, due
## strati della vernice del pitturato, cornice.
static func floor_colours(style := -1) -> Dictionary:
	var selected: int = floor_style() if style < 0 else clampi(style, 0, FLOOR_STYLES - 1)
	match selected:
		1:
			return {"base": Color(0.155, 0.155, 0.175), "plank": Color(0.125, 0.125, 0.145),
				"seam": Color(0.62, 0.62, 0.66, 0.16), "seam2": Color(0.62, 0.62, 0.66, 0.12),
				"paint": Color(0.60, 0.14, 0.18, 0.85), "paint2": Color(0.22, 0.22, 0.26, 0.38),
				"frame": Color(0.075, 0.075, 0.09)}
		2:
			return {"base": Color(0.13, 0.17, 0.28), "plank": Color(0.11, 0.145, 0.245),
				"seam": Color(0.45, 0.55, 0.75, 0.20), "seam2": Color(0.45, 0.55, 0.75, 0.14),
				"paint": Color(0.80, 0.52, 0.18, 0.78), "paint2": Color(0.20, 0.26, 0.40, 0.40),
				"frame": Color(0.07, 0.09, 0.15)}
		3:
			return {"base": Color(0.42, 0.285, 0.185), "plank": Color(0.385, 0.255, 0.16),
				"seam": Color(0.25, 0.16, 0.09, 0.35), "seam2": Color(0.25, 0.16, 0.09, 0.26),
				"paint": Color(0.55, 0.18, 0.20, 0.80), "paint2": Color(0.30, 0.20, 0.13, 0.40),
				"frame": Color(0.16, 0.11, 0.08)}
		_:
			return {"base": Color(0.86, 0.68, 0.42), "plank": Color(0.83, 0.64, 0.39),
				"seam": Color(0.55, 0.36, 0.18, 0.30), "seam2": Color(0.55, 0.36, 0.18, 0.22),
				"paint": Color(0.35, 0.22, 0.55, 0.85), "paint2": Color(0.62, 0.40, 0.22, 0.35),
				"frame": Color(0.30, 0.22, 0.16)}


static func _full_floor(c: CanvasItem, w: float, h: float, env: String) -> void:
	var wood: bool = env != "street"
	var base: Color = Color(0.86, 0.68, 0.42) if wood else Color(0.44, 0.46, 0.50)
	# floor slab, projected
	c.draw_colored_polygon(PackedVector2Array([
		m_project(Vector2(-w * 0.5, -h * 0.5), h),
		m_project(Vector2(w * 0.5, -h * 0.5), h),
		m_project(Vector2(w * 0.5, h * 0.5), h),
		m_project(Vector2(-w * 0.5, h * 0.5), h)]), base)
	# planking / asphalt grain running across the court
	var plank := 26.0
	var y: float = -h * 0.5
	var row := 0
	while y < h * 0.5:
		var y2: float = minf(y + plank, h * 0.5)
		if row % 2 == 0:
			var tone: Color = Color(0.83, 0.64, 0.39) if wood else Color(0.42, 0.44, 0.48)
			c.draw_colored_polygon(PackedVector2Array([
				m_project(Vector2(-w * 0.5, y), h), m_project(Vector2(w * 0.5, y), h),
				m_project(Vector2(w * 0.5, y2), h), m_project(Vector2(-w * 0.5, y2), h)]),
				tone)
		y = y2
		row += 1
	# v2.48.3: di notte l'asfalto e' quello che i fari illuminano. Una pozza
	# di luce calda al centro (prima il campo restava giorno pieno anche a
	# mezzanotte, mentre le luci erano accese).
	if not wood:
		var nn: float = night_amount()
		if nn > 0.02:
			var ctr: Vector2 = m_project(Vector2(0.0, 0.0), h)
			# v2.49.1: erano SEI cerchi semitrasparenti fino a 1190 px di
			# raggio, cioe' sei riempimenti a schermo intero per frame. Il
			# colore e' identico, i pixel da fondere un sesto.
			for k in 3:
				var rad: float = 300.0 + float(k) * 260.0
				c.draw_circle(ctr, rad, Color(1.0, 0.92, 0.68, 0.030 * nn))
