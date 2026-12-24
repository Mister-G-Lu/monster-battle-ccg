extends RefCounted

## Code-drawn keyword and status icons. KeywordSymbols owns the metadata and
## descriptions; KeywordIconDrawer owns icon-key mapping and vector drawing.

const STATUS_ICONS := {
	"entangled": "entangle",
	"silenced": "silence",
	"diseased": "disease",
	"rallied": "rally",
	"demoralized": "demoralize",
	"antimagicd": "antimagic",
	"charged": "charge",
	"cautious": "cautious",
	"painted": "chance",
}


static func icon_key(keyword: String) -> String:
	return str(STATUS_ICONS.get(keyword, keyword))


static func draw_icon(canvas: CanvasItem, keyword: String, center: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0:
		return
	var key := icon_key(keyword)
	match key:
		"melee":
			_icon_line(canvas, center, radius, [Vector2(-0.12, 0.12), Vector2(0.55, -0.55)], color, 0.24)
			_icon_line(canvas, center, radius, [Vector2(0.42, -0.42), Vector2(0.68, -0.68)], color, 0.12)
			_icon_line(canvas, center, radius, [Vector2(-0.4, 0.02), Vector2(0.02, 0.44)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(-0.2, 0.2), Vector2(-0.55, 0.55)], color, 0.16)
			_dot(canvas, center, radius, -0.58, 0.58, 0.1, color)
		"ranged":
			canvas.draw_arc(_pt(center, radius, -0.35, 0.0), radius * 0.7, -1.0, 1.0, 20, color, maxf(1.4, radius * 0.16), true)
			_icon_line(canvas, center, radius, [Vector2(0.03, -0.59), Vector2(0.03, 0.59)], color, 0.1)
			_icon_line(canvas, center, radius, [Vector2(-0.45, 0.0), Vector2(0.55, 0.0)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(0.35, -0.18), Vector2(0.55, 0.0), Vector2(0.35, 0.18)], color, 0.14)
		"magic":
			_star(canvas, center, radius, 4, 0.2, 0.72, color)
			_dot(canvas, center, radius, 0.48, -0.48, 0.1, color)
		"reach":
			_icon_line(canvas, center, radius, [Vector2(-0.6, 0.6), Vector2(0.45, -0.45)], color, 0.14)
			_icon_poly(canvas, center, radius, [Vector2(0.68, -0.68), Vector2(0.24, -0.5), Vector2(0.5, -0.24)], color)
			_icon_line(canvas, center, radius, [Vector2(-0.52, 0.2), Vector2(-0.2, 0.52)], color, 0.12)
		"thrash":
			_icon_line(canvas, center, radius, [Vector2(-0.62, 0.3), Vector2(-0.12, -0.2)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(-0.38, 0.58), Vector2(0.12, 0.08)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(-0.14, 0.86), Vector2(0.36, 0.36)], color, 0.16)
		"trample":
			_icon_line(canvas, center, radius, [Vector2(0.0, -0.68), Vector2(0.0, 0.22)], color, 0.2)
			_icon_poly(canvas, center, radius, [Vector2(-0.36, 0.08), Vector2(0.36, 0.08), Vector2(0.0, 0.52)], color)
			_icon_line(canvas, center, radius, [Vector2(-0.62, 0.66), Vector2(-0.28, 0.66)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(0.28, 0.66), Vector2(0.62, 0.66)], color, 0.14)
		"cleave":
			_icon_line(canvas, center, radius, [Vector2(-0.55, 0.55), Vector2(0.3, -0.3)], color, 0.14)
			_icon_poly(canvas, center, radius, [Vector2(0.08, -0.62), Vector2(0.62, -0.62), Vector2(0.74, -0.12), Vector2(0.48, 0.14), Vector2(0.32, -0.14), Vector2(0.42, -0.36), Vector2(0.12, -0.36)], color)
		"flying":
			_icon_line(canvas, center, radius, [Vector2(-0.62, 0.32), Vector2(-0.3, -0.16), Vector2(0.1, -0.46), Vector2(0.58, -0.56)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.46, 0.5), Vector2(-0.1, 0.04), Vector2(0.3, -0.2), Vector2(0.66, -0.26)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.26, 0.66), Vector2(0.06, 0.26), Vector2(0.4, 0.06), Vector2(0.7, 0.04)], color, 0.14)
		"aggro":
			_ring(canvas, center, radius, 0.0, 0.0, 0.55, color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.82, 0.0), Vector2(-0.34, 0.0)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(0.34, 0.0), Vector2(0.82, 0.0)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(0.0, -0.82), Vector2(0.0, -0.34)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(0.0, 0.34), Vector2(0.0, 0.82)], color, 0.14)
			_dot(canvas, center, radius, 0.0, 0.0, 0.12, color)
		"charge":
			_icon_poly(canvas, center, radius, [Vector2(0.16, -0.76), Vector2(-0.46, 0.06), Vector2(-0.06, 0.06), Vector2(-0.2, 0.76), Vector2(0.46, -0.1), Vector2(0.06, -0.1)], color)
		"counter":
			canvas.draw_arc(center, radius * 0.55, -0.6, 4.0, 24, color, maxf(1.4, radius * 0.16), true)
			_icon_poly(canvas, center, radius, [Vector2(-0.15, -0.6), Vector2(-0.5, -0.56), Vector2(-0.24, -0.28)], color)
		"thorns":
			_star(canvas, center, radius, 8, 0.3, 0.72, color)
		"reflect":
			_icon_line(canvas, center, radius, [Vector2(0.16, -0.68), Vector2(0.16, 0.68)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(-0.66, 0.46), Vector2(0.08, 0.0), Vector2(-0.66, -0.46)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.42, -0.46), Vector2(-0.66, -0.46), Vector2(-0.66, -0.22)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.42, 0.46), Vector2(-0.66, 0.46), Vector2(-0.66, 0.22)], color, 0.14)
		"shield":
			_shield(canvas, center, radius, color)
		"mshield":
			_shield(canvas, center, radius, color)
			_star(canvas, center, radius, 4, 0.1, 0.32, color)
		"breaker":
			_icon_line(canvas, center, radius, [Vector2(-0.52, 0.56), Vector2(0.12, -0.08)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(-0.04, -0.46), Vector2(0.54, -0.04)], color, 0.34)
		"drain_crystal":
			_gem(canvas, center, radius, color)
			_icon_line(canvas, center, radius, [Vector2(0.42, 0.2), Vector2(0.42, 0.62)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(0.22, 0.42), Vector2(0.62, 0.42)], color, 0.14)
		"disease":
			_virus(canvas, center, radius, 0.0, 0.0, 0.46, color)
		"disease_all":
			_virus(canvas, center, radius, -0.42, 0.32, 0.26, color)
			_virus(canvas, center, radius, 0.42, 0.32, 0.26, color)
			_virus(canvas, center, radius, 0.0, -0.38, 0.26, color)
		"demoralize":
			_icon_line(canvas, center, radius, [Vector2(-0.52, -0.38), Vector2(0.0, 0.04), Vector2(0.52, -0.38)], color, 0.18)
			_icon_line(canvas, center, radius, [Vector2(-0.52, 0.08), Vector2(0.0, 0.5), Vector2(0.52, 0.08)], color, 0.18)
		"antimagic":
			_star(canvas, center, radius, 4, 0.2, 0.66, color)
			_icon_line(canvas, center, radius, [Vector2(-0.66, 0.66), Vector2(0.66, -0.66)], color, 0.18)
		"rally":
			_icon_line(canvas, center, radius, [Vector2(-0.36, -0.68), Vector2(-0.36, 0.68)], color, 0.14)
			_icon_poly(canvas, center, radius, [Vector2(-0.36, -0.62), Vector2(0.58, -0.4), Vector2(-0.36, -0.1)], color)
		"stealth":
			_eye(canvas, center, radius, color)
			_icon_line(canvas, center, radius, [Vector2(-0.66, 0.66), Vector2(0.66, -0.66)], color, 0.18)
		"regenerate":
			_icon_line(canvas, center, radius, [Vector2(-0.5, 0.05), Vector2(-0.5, -0.25), Vector2(-0.3, -0.45), Vector2(-0.1, -0.4), Vector2(0.0, -0.25), Vector2(0.1, -0.4), Vector2(0.3, -0.45), Vector2(0.5, -0.25), Vector2(0.5, 0.05), Vector2(0.0, 0.65), Vector2(-0.5, 0.05)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(0.0, -0.2), Vector2(0.0, 0.26)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.23, 0.03), Vector2(0.23, 0.03)], color, 0.14)
		"immunity":
			_ring(canvas, center, radius, 0.0, 0.0, 0.6, color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.34, 0.0), Vector2(-0.1, 0.28), Vector2(0.4, -0.3)], color, 0.2)
		"cautious":
			_eye(canvas, center, radius, color)
		"boost":
			_shield(canvas, center, radius, color)
			_icon_line(canvas, center, radius, [Vector2(0.0, -0.28), Vector2(0.0, 0.28)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.28, 0.0), Vector2(0.28, 0.0)], color, 0.14)
		"heal":
			_plus(canvas, center, radius, 0.0, 0.0, 0.62, color, 0.26)
		"heal_all":
			_plus(canvas, center, radius, 0.0, 0.0, 0.36, color, 0.18)
			_plus(canvas, center, radius, -0.56, 0.42, 0.2, color, 0.12)
			_plus(canvas, center, radius, 0.56, 0.42, 0.2, color, 0.12)
		"damage":
			_star(canvas, center, radius, 8, 0.3, 0.72, color)
		"damage_all":
			_star(canvas, center, radius, 6, 0.12, 0.3, color, -0.42, 0.32)
			_star(canvas, center, radius, 6, 0.12, 0.3, color, 0.42, 0.32)
			_star(canvas, center, radius, 6, 0.12, 0.3, color, 0.0, -0.38)
		"destroy":
			_shield(canvas, center, radius, color)
			_icon_line(canvas, center, radius, [Vector2(-0.28, -0.22), Vector2(0.28, 0.32)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(0.28, -0.22), Vector2(-0.28, 0.32)], color, 0.16)
		"silence":
			_icon_poly(canvas, center, radius, [Vector2(-0.62, -0.2), Vector2(-0.32, -0.2), Vector2(-0.06, -0.5), Vector2(-0.06, 0.5), Vector2(-0.32, 0.2), Vector2(-0.62, 0.2)], color)
			canvas.draw_arc(_pt(center, radius, -0.04, 0.0), radius * 0.34, -0.85, 0.85, 16, color, maxf(1.4, radius * 0.14), true)
			_icon_line(canvas, center, radius, [Vector2(-0.66, 0.66), Vector2(0.66, -0.66)], color, 0.18)
		"entangle":
			_ellipse(canvas, center, radius, -0.24, 0.2, 0.46, 0.24, -0.7, color, 0.14)
			_ellipse(canvas, center, radius, 0.24, -0.2, 0.46, 0.24, -0.7, color, 0.14)
		"swap":
			_icon_line(canvas, center, radius, [Vector2(-0.56, -0.26), Vector2(0.56, -0.26)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(0.34, -0.48), Vector2(0.56, -0.26), Vector2(0.34, -0.04)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(0.56, 0.26), Vector2(-0.56, 0.26)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(-0.34, 0.04), Vector2(-0.56, 0.26), Vector2(-0.34, 0.48)], color, 0.16)
		"unsummon":
			_icon_line(canvas, center, radius, [Vector2(-0.52, 0.18), Vector2(-0.52, 0.62), Vector2(0.52, 0.62), Vector2(0.52, 0.18)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(0.0, 0.36), Vector2(0.0, -0.5)], color, 0.18)
			_icon_poly(canvas, center, radius, [Vector2(-0.32, -0.28), Vector2(0.32, -0.28), Vector2(0.0, -0.68)], color)
		"crystal":
			_gem(canvas, center, radius, color)
		"draft":
			_icon_line(canvas, center, radius, [Vector2(-0.56, -0.44), Vector2(0.24, -0.44), Vector2(0.24, 0.56), Vector2(-0.56, 0.56), Vector2(-0.56, -0.44)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.26, -0.62), Vector2(0.56, -0.62), Vector2(0.56, 0.38), Vector2(0.24, 0.38)], color, 0.14)
		"chance":
			_icon_line(canvas, center, radius, [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(-0.5, -0.5)], color, 0.14)
			_dot(canvas, center, radius, -0.24, -0.24, 0.1, color)
			_dot(canvas, center, radius, 0.24, 0.24, 0.1, color)
			_dot(canvas, center, radius, 0.0, 0.0, 0.1, color)
		"fear":
			_eye(canvas, center, radius, color)
			_icon_line(canvas, center, radius, [Vector2(-0.46, 0.52), Vector2(-0.26, 0.36), Vector2(-0.06, 0.52)], color, 0.12)
			_icon_line(canvas, center, radius, [Vector2(0.06, 0.52), Vector2(0.26, 0.36), Vector2(0.46, 0.52)], color, 0.12)
		"spoils":
			_icon_poly(canvas, center, radius, [Vector2(-0.42, -0.26), Vector2(0.42, -0.26), Vector2(0.28, 0.58), Vector2(-0.28, 0.58)], color)
			_icon_line(canvas, center, radius, [Vector2(-0.52, -0.26), Vector2(0.52, -0.26)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(-0.2, -0.26), Vector2(-0.32, -0.56), Vector2(-0.1, -0.46)], color, 0.12)
			_icon_line(canvas, center, radius, [Vector2(0.2, -0.26), Vector2(0.32, -0.56), Vector2(0.1, -0.46)], color, 0.12)
			_dot(canvas, center, radius, 0.0, 0.14, 0.14, color)
		"onslaught":
			_icon_line(canvas, center, radius, [Vector2(-0.62, -0.5), Vector2(-0.06, 0.0), Vector2(-0.62, 0.5)], color, 0.16)
			_icon_line(canvas, center, radius, [Vector2(-0.06, -0.5), Vector2(0.5, 0.0), Vector2(-0.06, 0.5)], color, 0.16)
			_dot(canvas, center, radius, 0.62, 0.0, 0.1, color)
		"hexed":
			_star(canvas, center, radius, 4, 0.16, 0.52, color, -0.22, -0.2)
			_icon_line(canvas, center, radius, [Vector2(0.32, -0.46), Vector2(0.32, 0.46)], color, 0.14)
			_icon_poly(canvas, center, radius, [Vector2(0.08, 0.22), Vector2(0.56, 0.22), Vector2(0.32, 0.58)], color)
		"unhealable":
			_plus(canvas, center, radius, 0.0, 0.0, 0.55, color, 0.22)
			_icon_line(canvas, center, radius, [Vector2(-0.62, -0.62), Vector2(0.62, 0.62)], color, 0.18)
		"decay":
			_icon_line(canvas, center, radius, [Vector2(-0.46, -0.68), Vector2(0.46, -0.68), Vector2(0.0, 0.0), Vector2(0.46, 0.68), Vector2(-0.46, 0.68), Vector2(0.0, 0.0), Vector2(-0.46, -0.68)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.22, -0.44), Vector2(0.22, -0.44)], color, 0.14)
			_icon_line(canvas, center, radius, [Vector2(-0.22, 0.44), Vector2(0.22, 0.44)], color, 0.14)
		_:
			_ring(canvas, center, radius, 0.0, 0.0, 0.55, color, 0.14)
			_dot(canvas, center, radius, 0.0, 0.0, 0.12, color)


# --------------------------------------------------------------- draw helpers

static func _pt(center: Vector2, radius: float, x: float, y: float) -> Vector2:
	return center + Vector2(x, y) * radius


static func _icon_line(canvas: CanvasItem, center: Vector2, radius: float, points: Array, color: Color, width: float = 0.16) -> void:
	var out := PackedVector2Array()
	for point in points:
		out.append(_pt(center, radius, point.x, point.y))
	canvas.draw_polyline(out, color, maxf(1.4, radius * width), true)


static func _icon_poly(canvas: CanvasItem, center: Vector2, radius: float, points: Array, color: Color) -> void:
	var out := PackedVector2Array()
	for point in points:
		out.append(_pt(center, radius, point.x, point.y))
	canvas.draw_colored_polygon(out, color)


static func _dot(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, dot_radius: float, color: Color) -> void:
	canvas.draw_circle(_pt(center, radius, x, y), maxf(1.0, radius * dot_radius), color)


static func _ring(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, ring_radius: float, color: Color, width: float = 0.14) -> void:
	canvas.draw_arc(_pt(center, radius, x, y), radius * ring_radius, 0.0, TAU, 24, color, maxf(1.4, radius * width), true)


static func _star(canvas: CanvasItem, center: Vector2, radius: float, points: int, inner: float, outer: float, color: Color, offset_x: float = 0.0, offset_y: float = 0.0) -> void:
	var out := PackedVector2Array()
	for index in range(points * 2):
		var angle := -PI * 0.5 + float(index) * PI / float(points)
		var reach := outer if index % 2 == 0 else inner
		out.append(_pt(center, radius, offset_x + cos(angle) * reach, offset_y + sin(angle) * reach))
	canvas.draw_colored_polygon(out, color)


static func _plus(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, size: float, color: Color, width: float = 0.2) -> void:
	_icon_line(canvas, center, radius, [Vector2(x, y - size), Vector2(x, y + size)], color, width)
	_icon_line(canvas, center, radius, [Vector2(x - size, y), Vector2(x + size, y)], color, width)


static func _shield(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	_icon_line(canvas, center, radius, [Vector2(0.0, -0.7), Vector2(0.56, -0.44), Vector2(0.56, 0.06), Vector2(0.3, 0.46), Vector2(0.0, 0.7), Vector2(-0.3, 0.46), Vector2(-0.56, 0.06), Vector2(-0.56, -0.44), Vector2(0.0, -0.7)], color, 0.16)


static func _eye(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	_icon_line(canvas, center, radius, [Vector2(-0.7, 0.0), Vector2(-0.32, -0.34), Vector2(0.32, -0.34), Vector2(0.7, 0.0), Vector2(0.32, 0.34), Vector2(-0.32, 0.34), Vector2(-0.7, 0.0)], color, 0.14)
	_dot(canvas, center, radius, 0.0, 0.0, 0.18, color)


static func _gem(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	_icon_line(canvas, center, radius, [Vector2(0.0, -0.68), Vector2(0.5, -0.16), Vector2(0.3, 0.56), Vector2(-0.3, 0.56), Vector2(-0.5, -0.16), Vector2(0.0, -0.68)], color, 0.14)
	_icon_line(canvas, center, radius, [Vector2(-0.5, -0.16), Vector2(0.5, -0.16)], color, 0.1)
	_icon_line(canvas, center, radius, [Vector2(0.0, -0.68), Vector2(-0.18, 0.56)], color, 0.1)
	_icon_line(canvas, center, radius, [Vector2(0.0, -0.68), Vector2(0.18, 0.56)], color, 0.1)


static func _virus(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, size: float, color: Color) -> void:
	_ring(canvas, center, radius, x, y, size, color, 0.14)
	for index in range(6):
		var angle := float(index) * TAU / 6.0
		var inner := Vector2(x + cos(angle) * size, y + sin(angle) * size)
		var outer := Vector2(x + cos(angle) * size * 1.45, y + sin(angle) * size * 1.45)
		_icon_line(canvas, center, radius, [inner, outer], color, 0.12)
	_dot(canvas, center, radius, x - size * 0.3, y - size * 0.2, size * 0.16, color)
	_dot(canvas, center, radius, x + size * 0.3, y + size * 0.2, size * 0.16, color)


static func _ellipse(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, rx: float, ry: float, rotation: float, color: Color, width: float = 0.14) -> void:
	var out := PackedVector2Array()
	for index in range(25):
		var angle := float(index) * TAU / 24.0
		var local := Vector2(cos(angle) * rx, sin(angle) * ry).rotated(rotation)
		out.append(_pt(center, radius, x + local.x, y + local.y))
	canvas.draw_polyline(out, color, maxf(1.4, radius * width), true)
