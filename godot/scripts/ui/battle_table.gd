extends Control

## A hand-painted, layered forest arena. Card slots remain normal Controls above
## this canvas; the terrain supplies atmosphere and perspective without stealing
## input or adding a heavy 3D rendering dependency.

const INK := Color("#101923")
const RIDGE_FAR := Color("#293c42")
const RIDGE_NEAR := Color("#1a302f")
const CANOPY := Color("#142924")
const TRUNK := Color("#261f1a")
const MOSS := Color("#40553a")
const STONE := Color("#59614d")
const BRASS := Color("#c6a15a")

var _clock := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var w := size.x
	var h := size.y

	# Twilight sky and a low, luminous break in the forest.
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	for band in range(24):
		var t := float(band) / 23.0
		var tint := Color("#22333b").lerp(Color("#111c22"), t)
		draw_rect(Rect2(0, h * t, w, h / 24.0 + 1.0), tint)
	var sun := Vector2(w * 0.51, h * 0.39)
	draw_circle(sun, minf(w, h) * 0.22, Color(0.88, 0.63, 0.29, 0.035))
	draw_circle(sun, minf(w, h) * 0.13, Color(0.91, 0.72, 0.42, 0.045))
	draw_circle(sun, 4.0, Color("#f0c987"))

	_draw_ridges(w, h)
	_draw_light_shafts(w, h)
	_draw_forest(w, h)
	_draw_ground(w, h)
	_draw_edge_growth(w, h)
	_draw_fireflies(w, h)


func _draw_ridges(w: float, h: float) -> void:
	var far := PackedVector2Array([
		Vector2(0, h * 0.42), Vector2(w * 0.10, h * 0.30),
		Vector2(w * 0.19, h * 0.37), Vector2(w * 0.32, h * 0.23),
		Vector2(w * 0.46, h * 0.35), Vector2(w * 0.57, h * 0.27),
		Vector2(w * 0.72, h * 0.36), Vector2(w * 0.84, h * 0.24),
		Vector2(w, h * 0.34), Vector2(w, h * 0.61), Vector2(0, h * 0.61)
	])
	draw_colored_polygon(far, RIDGE_FAR)
	var near := PackedVector2Array([
		Vector2(0, h * 0.48), Vector2(w * 0.11, h * 0.38),
		Vector2(w * 0.24, h * 0.45), Vector2(w * 0.37, h * 0.34),
		Vector2(w * 0.52, h * 0.44), Vector2(w * 0.68, h * 0.35),
		Vector2(w * 0.82, h * 0.45), Vector2(w, h * 0.37),
		Vector2(w, h * 0.72), Vector2(0, h * 0.72)
	])
	draw_colored_polygon(near, RIDGE_NEAR)
	# Fog bands make the silhouettes read at different distances.
	draw_rect(Rect2(0, h * 0.405, w, h * 0.075), Color(0.57, 0.69, 0.59, 0.055))
	draw_rect(Rect2(0, h * 0.49, w, h * 0.045), Color(0.62, 0.69, 0.52, 0.035))


func _draw_light_shafts(w: float, h: float) -> void:
	for i in range(5):
		var x := w * (0.31 + float(i) * 0.09)
		var drift := sin(_clock * 0.18 + float(i)) * w * 0.008
		var width := w * (0.025 if i % 2 == 0 else 0.04)
		var shaft := PackedVector2Array([
			Vector2(x + drift, h * 0.28), Vector2(x + width + drift, h * 0.28),
			Vector2(x + width * 2.2, h * 0.69), Vector2(x - width * 0.7, h * 0.69)
		])
		draw_colored_polygon(shaft, Color(0.91, 0.71, 0.40, 0.025))


func _draw_forest(w: float, h: float) -> void:
	# Back canopy scallops, deliberately varied like an illustrated storybook.
	for i in range(13):
		var x := w * (float(i) / 12.0)
		var y := h * (0.125 + 0.035 * sin(float(i) * 2.1))
		var r := w * (0.055 + 0.018 * float((i * 7) % 4) / 3.0)
		draw_circle(Vector2(x, y), r, Color("#182b28"))
		draw_circle(Vector2(x, y + r * 0.29), r * 0.68, Color("#20382f"))
	# Framing trunks and branching limbs give the arena a strong near/far read.
	_draw_trunk(Vector2(w * 0.025, h * 0.77), Vector2(w * 0.075, h * 0.08), w * 0.065, -1.0, h)
	_draw_trunk(Vector2(w * 0.98, h * 0.74), Vector2(w * 0.94, h * 0.07), w * 0.075, 1.0, h)
	_draw_trunk(Vector2(w * 0.18, h * 0.75), Vector2(w * 0.15, h * 0.23), w * 0.033, -1.0, h)
	_draw_trunk(Vector2(w * 0.83, h * 0.77), Vector2(w * 0.86, h * 0.20), w * 0.04, 1.0, h)
	# Broken canopy glints along the edge of the sky.
	for i in range(28):
		var x := w * float(i) / 27.0
		var y := h * (0.18 + 0.035 * sin(float(i) * 5.7))
		var r := w * (0.012 + 0.006 * float((i * 11) % 5) / 4.0)
		draw_circle(Vector2(x, y), r, Color("#294537"))


func _draw_trunk(base: Vector2, top: Vector2, width: float, bend: float, h: float) -> void:
	var mid := top.lerp(base, 0.52)
	var trunk := PackedVector2Array([
		top + Vector2(-width * 0.30, 0), mid + Vector2(-width * 0.58, 0),
		base + Vector2(-width * 0.95, h * 0.02), base + Vector2(width * 0.72, h * 0.02),
		mid + Vector2(width * 0.34, 0), top + Vector2(width * 0.28, 0)
	])
	draw_colored_polygon(trunk, TRUNK)
	draw_line(top.lerp(base, 0.13), base + Vector2(bend * width * 0.12, -h * 0.11), Color("#55402a"), maxf(width * 0.10, 2.0), true)
	# A single angular branch breaks the trunk silhouette.
	var branch_start := top.lerp(base, 0.36)
	var branch_end := branch_start + Vector2(-bend * width * 1.25, -h * 0.16)
	draw_line(branch_start, branch_end, Color("#33291f"), maxf(width * 0.16, 3.0), true)


func _draw_ground(w: float, h: float) -> void:
	var earth := PackedVector2Array([
		Vector2(0, h * 0.50), Vector2(w * 0.16, h * 0.47),
		Vector2(w * 0.32, h * 0.51), Vector2(w * 0.52, h * 0.48),
		Vector2(w * 0.71, h * 0.51), Vector2(w * 0.86, h * 0.47),
		Vector2(w, h * 0.50), Vector2(w, h), Vector2(0, h)
	])
	draw_colored_polygon(earth, Color("#233d32"))
	var near_earth := PackedVector2Array([
		Vector2(0, h * 0.68), Vector2(w * 0.18, h * 0.62),
		Vector2(w * 0.35, h * 0.66), Vector2(w * 0.57, h * 0.61),
		Vector2(w * 0.80, h * 0.66), Vector2(w, h * 0.60),
		Vector2(w, h), Vector2(0, h)
	])
	draw_colored_polygon(near_earth, Color("#314a36"))
	# Scattered mossy rocks and grass flecks break up the foreground soil.
	for i in range(22):
		var x := w * float((i * 37) % 101) / 100.0
		var y := h * (0.63 + 0.34 * float((i * 19) % 17) / 16.0)
		var rx := w * (0.004 + 0.003 * float(i % 3))
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - rx, y), Vector2(x - rx * 0.45, y - h * 0.009),
			Vector2(x + rx * 0.65, y - h * 0.007), Vector2(x + rx, y),
			Vector2(x + rx * 0.4, y + h * 0.008), Vector2(x - rx * 0.7, y + h * 0.007)
		]), Color("#52614a") if i % 3 == 0 else Color("#304a37"))


func _draw_arena(w: float, h: float) -> void:
	# Raised, foreshortened slate clearing with a turf rim and inset lane seams.
	var top := h * 0.14
	var bottom := h * 0.89
	var outer := PackedVector2Array([
		Vector2(w * 0.055, top + h * 0.025), Vector2(w * 0.945, top + h * 0.025),
		Vector2(w * 0.875, bottom), Vector2(w * 0.125, bottom)
	])
	var shadow := PackedVector2Array([
		outer[0] + Vector2(0, h * 0.028), outer[1] + Vector2(0, h * 0.028),
		outer[2] + Vector2(0, h * 0.028), outer[3] + Vector2(0, h * 0.028)
	])
	draw_colored_polygon(shadow, Color(0.02, 0.035, 0.028, 0.60))
	draw_colored_polygon(outer, Color("#405443"))
	var stone := PackedVector2Array([
		Vector2(w * 0.071, top + h * 0.044), Vector2(w * 0.929, top + h * 0.044),
		Vector2(w * 0.858, bottom - h * 0.018), Vector2(w * 0.142, bottom - h * 0.018)
	])
	draw_colored_polygon(stone, Color("#4b5144"))
	var inlay := PackedVector2Array([
		Vector2(w * 0.088, top + h * 0.055), Vector2(w * 0.912, top + h * 0.055),
		Vector2(w * 0.842, bottom - h * 0.033), Vector2(w * 0.158, bottom - h * 0.033)
	])
	draw_colored_polygon(inlay, Color(0.12, 0.19, 0.15, 0.68))
	var outline := PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]])
	draw_polyline(outline, Color(BRASS, 0.64), 2.0, true)
	# Three etched lanes and the old dueling sigil on the center seam.
	for lane in range(4):
		var t := float(lane) / 3.0
		var upper_x := lerpf(w * 0.19, w * 0.81, t)
		var lower_x := lerpf(w * 0.14, w * 0.86, t)
		draw_line(Vector2(upper_x, top + h * 0.09), Vector2(lower_x, bottom - h * 0.085), Color(0.78, 0.77, 0.57, 0.22), 1.3, true)
	var center_y := h * 0.51
	draw_line(Vector2(w * 0.085, center_y), Vector2(w * 0.915, center_y), Color(BRASS, 0.38), 2.0, true)
	draw_arc(Vector2(w * 0.5, center_y), minf(w, h) * 0.055, 0.0, TAU, 56, Color(BRASS, 0.50), 2.0, true)
	draw_arc(Vector2(w * 0.5, center_y), minf(w, h) * 0.037, 0.0, TAU, 56, Color(BRASS, 0.27), 1.0, true)
	draw_circle(Vector2(w * 0.5, center_y), 3.5, Color("#e5c47a"))
	# Chipped edges and narrow highlights make it feel carved rather than UI-flat.
	for i in range(12):
		var t := float(i) / 11.0
		var x := lerpf(w * 0.10, w * 0.90, t)
		var y := top + h * (0.037 + 0.005 * sin(t * 23.0))
		draw_line(Vector2(x, y), Vector2(x + w * 0.012, y), Color(0.91, 0.78, 0.50, 0.30), 1.2, true)


func _draw_edge_growth(w: float, h: float) -> void:
	# Fern fans and mushrooms frame the playable plane without obscuring cards.
	for side in [-1.0, 1.0]:
		for i in range(5):
			var base := Vector2(w * (0.045 if side < 0.0 else 0.955), h * (0.57 + i * 0.078))
			var reach := w * (0.055 + 0.01 * float(i % 2))
			var tip := base + Vector2(-side * reach, -h * (0.055 + 0.009 * float(i % 3)))
			draw_line(base, tip, Color("#78904c"), 2.0, true)
			for leaf in range(4):
				var t := 0.28 + float(leaf) * 0.16
				var stem := base.lerp(tip, t)
				var dir := Vector2(-side * reach * 0.28, -h * 0.019)
				draw_line(stem, stem + dir, Color("#668747"), 3.0, true)
				draw_line(stem, stem + Vector2(-dir.x, dir.y * 0.62), Color("#506f3e"), 2.0, true)
		# A pair of tiny amber mushrooms on the near bank.
		var mx := w * (0.08 if side < 0.0 else 0.92)
		var my := h * 0.88
		draw_line(Vector2(mx, my), Vector2(mx, my - h * 0.018), Color("#d2c8a4"), 2.0, true)
		draw_arc(Vector2(mx, my - h * 0.017), w * 0.009, PI, TAU, 16, Color("#bd8251"), 3.0, true)


func _draw_fireflies(w: float, h: float) -> void:
	for i in range(11):
		var phase := _clock * (0.28 + 0.025 * float(i % 5)) + float(i) * 1.7
		var x := w * (0.12 + 0.075 * float((i * 7) % 11)) + sin(phase) * w * 0.007
		var y := h * (0.28 + 0.035 * float(i % 7)) + cos(phase * 0.8) * h * 0.012
		var pulse := 0.5 + 0.5 * sin(phase * 1.4)
		draw_circle(Vector2(x, y), 5.0, Color(0.94, 0.72, 0.36, 0.06 + pulse * 0.06))
		draw_circle(Vector2(x, y), 1.2, Color(0.98, 0.83, 0.53, 0.32 + pulse * 0.48))
