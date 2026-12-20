extends Control

## Code-drawn faction crest for the starting-faction picker and recruit tabs.
## Each faction gets its own medallion glyph: crossed blades, star, scales,
## leaf, or rift shard. Colours come from the shared UIFactory faction table.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")

var faction := "war"
var draw_count := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func configure(id: String) -> void:
	faction = id
	queue_redraw()


func _draw() -> void:
	var extent := minf(size.x, size.y)
	if extent < 8.0:
		return
	draw_count += 1
	var color := Color(UIFactory.FACTION_COLORS.get(faction, "#9aa7bd"))
	var c := size * 0.5
	var s := extent * 0.5
	# Shadow, rim and dark field make a carved medallion.
	draw_circle(c + Vector2(0.0, s * 0.07), s * 0.98, Color(0.0, 0.0, 0.0, 0.45))
	draw_circle(c, s * 0.96, color.darkened(0.35))
	draw_circle(c, s * 0.86, Color("#101c1b"))
	draw_arc(c, s * 0.9, 0.0, TAU, 48, Color(color.lightened(0.25), 0.9), maxf(2.0, s * 0.045), true)
	for i in range(4):
		var angle := TAU * float(i) / 4.0 + PI * 0.25
		draw_circle(c + Vector2(cos(angle), sin(angle)) * s * 0.78, s * 0.035, Color(color.lightened(0.35), 0.9))
	match faction:
		"war":
			_draw_war(c, s, color)
		"fortune":
			_draw_fortune(c, s, color)
		"balance":
			_draw_balance(c, s, color)
		"nature":
			_draw_nature(c, s, color)
		"chaos":
			_draw_chaos(c, s, color)
		_:
			_draw_war(c, s, color)


func _draw_war(c: Vector2, s: float, color: Color) -> void:
	var steel := color.lightened(0.32)
	var gold := Color("#f0cf87")
	_poly(c, s, [[-0.46, 0.5], [-0.36, 0.56], [0.5, -0.42], [0.42, -0.54]], steel)
	_poly(c, s, [[0.46, 0.5], [0.36, 0.56], [-0.5, -0.42], [-0.42, -0.54]], steel)
	_line(c, s, [[-0.52, 0.26], [-0.26, 0.52]], gold, 0.075)
	_line(c, s, [[0.52, 0.26], [0.26, 0.52]], gold, 0.075)
	draw_circle(c, s * 0.14, color.lightened(0.4))
	draw_circle(c, s * 0.07, Color("#101c1b"))


func _draw_fortune(c: Vector2, s: float, color: Color) -> void:
	draw_arc(c, s * 0.62, 0.0, TAU, 36, Color(color, 0.55), maxf(1.5, s * 0.035), true)
	_poly(c, s, [
		[0.0, -0.64], [0.14, -0.14], [0.62, 0.0], [0.14, 0.14],
		[0.0, 0.64], [-0.14, 0.14], [-0.62, 0.0], [-0.14, -0.14],
	], color.lightened(0.32))
	_poly(c, s, [
		[0.0, -0.4], [0.09, -0.09], [0.4, 0.0], [0.09, 0.09],
		[0.0, 0.4], [-0.09, 0.09], [-0.4, 0.0], [-0.09, -0.09],
	], Color("#fff1c8"))
	draw_circle(c, s * 0.1, Color("#101c1b"))


func _draw_balance(c: Vector2, s: float, color: Color) -> void:
	var light := color.lightened(0.3)
	_line(c, s, [[0.0, -0.56], [0.0, 0.52]], light, 0.065)
	_line(c, s, [[-0.56, -0.28], [0.56, -0.28]], light, 0.065)
	_poly(c, s, [[0.0, -0.68], [0.12, -0.52], [0.0, -0.4], [-0.12, -0.52]], light)
	_line(c, s, [[-0.56, -0.28], [-0.62, 0.04]], color, 0.035)
	_line(c, s, [[0.56, -0.28], [0.62, 0.04]], color, 0.035)
	draw_arc(c + Vector2(-0.62, 0.06) * s, s * 0.24, 0.0, PI, 16, light, maxf(2.0, s * 0.07), true)
	draw_arc(c + Vector2(0.62, 0.06) * s, s * 0.24, 0.0, PI, 16, light, maxf(2.0, s * 0.07), true)
	_line(c, s, [[-0.26, 0.54], [0.26, 0.54]], light, 0.075)


func _draw_nature(c: Vector2, s: float, color: Color) -> void:
	_poly(c, s, [
		[0.0, -0.64], [0.3, -0.25], [0.4, 0.12], [0.16, 0.48],
		[0.0, 0.58], [-0.16, 0.48], [-0.4, 0.12], [-0.3, -0.25],
	], color.darkened(0.08))
	_poly(c, s, [
		[0.0, -0.44], [0.16, -0.16], [0.22, 0.1], [0.08, 0.32],
		[0.0, 0.38], [-0.08, 0.32], [-0.22, 0.1], [-0.16, -0.16],
	], color.lightened(0.3))
	_line(c, s, [[0.0, 0.58], [0.0, -0.5]], Color("#10211b"), 0.045)
	_line(c, s, [[0.0, 0.2], [-0.22, 0.02]], Color("#10211b"), 0.035)
	_line(c, s, [[0.0, 0.05], [0.22, -0.12]], Color("#10211b"), 0.035)


func _draw_chaos(c: Vector2, s: float, color: Color) -> void:
	draw_arc(c, s * 0.66, -2.6, -0.5, 20, color, s * 0.06, true)
	draw_arc(c, s * 0.66, 0.5, 2.6, 20, color, s * 0.06, true)
	_poly(c, s, [
		[0.08, -0.66], [-0.22, -0.12], [0.02, -0.08], [-0.12, 0.62],
		[0.34, 0.02], [0.08, -0.02], [0.28, -0.48],
	], color.lightened(0.32))
	_poly(c, s, [
		[0.08, -0.3], [-0.06, -0.08], [0.08, 0.0], [0.0, 0.3],
		[0.16, 0.0], [0.04, -0.06], [0.14, -0.22],
	], Color("#101c1b"))
	draw_circle(c + Vector2(0.02, -0.02) * s, s * 0.065, color)


func _poly(c: Vector2, s: float, points: Array, color: Color) -> void:
	var built := PackedVector2Array()
	for point in points:
		built.append(c + Vector2(float(point[0]), float(point[1])) * s)
	draw_colored_polygon(built, color)


func _line(c: Vector2, s: float, points: Array, color: Color, width: float) -> void:
	var built := PackedVector2Array()
	for point in points:
		built.append(c + Vector2(float(point[0]), float(point[1])) * s)
	draw_polyline(built, color, maxf(1.5, s * width), true)
