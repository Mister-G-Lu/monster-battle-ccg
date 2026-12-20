extends Control

## Small procedural card portrait while the extracted project has no card art.
var card_type := "monster"
var card_name := "Creature"
var tint := Color("#d57958")


# dup-ok: standard Control resize repaint hook
func _notification(what: int) -> void:
	# Custom drawing uses the control size; repaint whenever that size changes.
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0 or h <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#393b34"))
	for i in range(8):
		# Bands tile the full height; the last one must not spill past the frame.
		var t := float(i) / 8.0
		draw_rect(Rect2(0, h * t, w, h / 8.0 + 1.0), Color("#24363a").lerp(Color("#64553f"), t * 0.68))
	draw_circle(Vector2(w * 0.5, h * 0.48), h * 0.37, Color(tint, 0.13))
	draw_circle(Vector2(w * 0.5, h * 0.48), h * 0.25, Color(tint, 0.17))
	_draw_runes(w, h)
	match card_type:
		"monster": _draw_creature(w, h)
		"equip": _draw_sword(w, h)
		"armor": _draw_shield(w, h)
		"consume": _draw_spell(w, h)
		_: _draw_creature(w, h)
	draw_line(Vector2(8, h - 7), Vector2(w - 8, h - 7), Color("#ead39a", 0.56), 1.0, true)


func _draw_runes(w: float, h: float) -> void:
	for i in range(4):
		var x := w * (0.18 + 0.21 * float(i))
		draw_arc(Vector2(x, h * 0.22), 3.2, 0.2, 3.5, 14, Color("#e8ce93", 0.4), 1.0, true)


func _draw_creature(w: float, h: float) -> void:
	var variant_seed: int = absi(hash(card_name))
	var cx := w * 0.5
	var cy := h * 0.57
	var lean := (float(variant_seed % 7) - 3.0) * w * 0.012
	var body := PackedVector2Array([
		Vector2(cx - w * 0.19, cy + h * 0.22), Vector2(cx - w * 0.22, cy + h * 0.05),
		Vector2(cx - w * 0.15, cy - h * 0.10), Vector2(cx - w * 0.06 + lean, cy - h * 0.20),
		Vector2(cx + w * 0.11, cy - h * 0.15), Vector2(cx + w * 0.21, cy + h * 0.01),
		Vector2(cx + w * 0.19, cy + h * 0.22), Vector2(cx + w * 0.10, cy + h * 0.29),
		Vector2(cx - w * 0.11, cy + h * 0.29)
	])
	draw_colored_polygon(body, Color("#171e20"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - w * 0.16, cy - h * 0.13), Vector2(cx - w * 0.18, cy - h * 0.28),
		Vector2(cx - w * 0.045, cy - h * 0.19), Vector2(cx - w * 0.02, cy - h * 0.07)
	]), Color("#171e20"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + w * 0.08, cy - h * 0.16), Vector2(cx + w * 0.18, cy - h * 0.28),
		Vector2(cx + w * 0.21, cy - h * 0.03), Vector2(cx + w * 0.10, cy - h * 0.04)
	]), Color("#171e20"))
	draw_circle(Vector2(cx - w * 0.075, cy - h * 0.055), 2.5, Color("#f5d68d"))
	draw_circle(Vector2(cx + w * 0.075, cy - h * 0.055), 2.5, Color("#f5d68d"))
	draw_line(Vector2(cx - w * 0.11, cy + h * 0.26), Vector2(cx - w * 0.14, cy + h * 0.35), Color("#171e20"), 5.0, true)
	draw_line(Vector2(cx + w * 0.10, cy + h * 0.26), Vector2(cx + w * 0.14, cy + h * 0.35), Color("#171e20"), 5.0, true)
	draw_arc(Vector2(cx, cy + h * 0.015), w * 0.05, 0.1, 3.0, 18, Color(tint.lightened(0.23)), 1.6, true)


func _draw_sword(w: float, h: float) -> void:
	var cx := w * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - w * 0.04, h * 0.78), Vector2(cx - w * 0.10, h * 0.31),
		Vector2(cx, h * 0.08), Vector2(cx + w * 0.09, h * 0.31),
		Vector2(cx + w * 0.035, h * 0.78)
	]), Color("#d8d4bd"))
	draw_line(Vector2(cx, h * 0.20), Vector2(cx, h * 0.72), Color("#fff1ca", 0.75), 2.0, true)
	draw_line(Vector2(cx - w * 0.14, h * 0.72), Vector2(cx + w * 0.14, h * 0.72), Color("#9b703f"), 5.0, true)
	draw_line(Vector2(cx, h * 0.72), Vector2(cx, h * 0.90), Color("#63452f"), 6.0, true)
	draw_circle(Vector2(cx, h * 0.91), 4.0, Color("#e2bc6b"))


func _draw_shield(w: float, h: float) -> void:
	var cx := w * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - w * 0.21, h * 0.16), Vector2(cx + w * 0.21, h * 0.16),
		Vector2(cx + w * 0.17, h * 0.58), Vector2(cx, h * 0.88),
		Vector2(cx - w * 0.17, h * 0.58)
	]), Color("#c6a56a"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - w * 0.15, h * 0.23), Vector2(cx + w * 0.15, h * 0.23),
		Vector2(cx + w * 0.12, h * 0.56), Vector2(cx, h * 0.77),
		Vector2(cx - w * 0.12, h * 0.56)
	]), Color("#3d5959"))
	draw_line(Vector2(cx, h * 0.24), Vector2(cx, h * 0.72), Color("#e4ca8d"), 2.0, true)


func _draw_spell(w: float, h: float) -> void:
	var center := Vector2(w * 0.5, h * 0.5)
	for i in range(3):
		var radius := h * (0.13 + 0.09 * float(i))
		draw_arc(center, radius, _time_offset(i), _time_offset(i) + TAU * 0.72, 48, Color(tint.lightened(0.45), 0.82 - float(i) * 0.16), 2.0, true)
	for i in range(5):
		var angle := float(i) * TAU / 5.0
		draw_circle(center + Vector2(cos(angle), sin(angle)) * h * 0.29, 2.5, Color("#fff0bb"))
	draw_circle(center, 6.0, Color("#fff1ca"))


func _time_offset(index: int) -> float:
	return float(index) * 0.9
