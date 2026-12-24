extends Control

## A trail of carved seals for the current act. Cleared seals fill with moss
## green, the active seal pulses gold with an ENTER prompt, and upcoming seals
## wait in dim stone. Elite and boss seals carry a second ring.
signal enter_requested()

const GOLD := Color("#f0cf87")
const CLEARED := Color("#8fb792")
const LOCKED := Color("#6b776b")
const TRAIL_DONE := Color("#c9a35e")
const TRAIL_TODO := Color("#5c6a5e")
const TEXT_LIGHT := Color("#f0e6cc")
const TEXT_DIM := Color("#a9b4a4")
const NAME_FONT_SIZE := 20
const NAME_MIN_FONT_SIZE := 12

var nodes: Array = []
var current_id := ""
var cleared_ids: Array = []
var enter_button: Button
var _clock := 0.0
var _hover := false


func configure(route_nodes: Array, active: String, cleared: Array) -> void:
	nodes = route_nodes
	current_id = active
	cleared_ids = cleared
	custom_minimum_size.y = 255
	if enter_button == null:
		enter_button = Button.new()
		enter_button.flat = true
		enter_button.focus_mode = Control.FOCUS_ALL
		enter_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		enter_button.tooltip_text = "Enter current encounter"
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			enter_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		enter_button.pressed.connect(func(): enter_requested.emit())
		enter_button.mouse_entered.connect(func(): _hover = true)
		enter_button.mouse_exited.connect(func(): _hover = false)
		add_child(enter_button)
	if not resized.is_connected(_place_button):
		resized.connect(_place_button)
	_place_button()
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	if not nodes.is_empty():
		queue_redraw()


func _point(i: int) -> Vector2:
	var t := float(i) / maxf(1.0, float(nodes.size() - 1))
	return Vector2(105 + t * (size.x - 210), 92 + sin(t * TAU * 1.5) * 24)


func _place_button() -> void:
	if enter_button == null:
		return
	for i in range(nodes.size()):
		if str(nodes[i].get("id", "")) == current_id:
			enter_button.size = Vector2(78, 78)
			enter_button.position = _point(i) - Vector2(39, 39)
	queue_redraw()


func _label_width() -> float:
	if nodes.size() <= 1:
		return clampf(size.x - 40.0, 80.0, 260.0)
	return maxf(72.0, (size.x - 210.0) / float(nodes.size() - 1) - 8.0)


func _name_font_size(font: Font, text: String, width: float) -> int:
	var font_size := NAME_FONT_SIZE
	while font_size > NAME_MIN_FONT_SIZE:
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			break
		font_size -= 1
	return font_size


func _segment(a: Vector2, b: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for j in range(17):
		var t := float(j) / 16.0
		points.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * 22))
	return points


func _draw() -> void:
	if nodes.is_empty() or size.x < 210:
		return
	for i in range(nodes.size() - 1):
		var points := _segment(_point(i), _point(i + 1))
		var walked := str(nodes[i + 1].get("id", "")) in cleared_ids
		draw_polyline(points, Color(0.04, 0.08, 0.07, 0.9), 10, true)
		draw_polyline(points, TRAIL_DONE if walked else TRAIL_TODO, 3, true)
	var font := ThemeDB.fallback_font
	for i in range(nodes.size()):
		var p := _point(i)
		var node: Dictionary = nodes[i]
		var id := str(node.get("id", ""))
		var active := id == current_id
		var cleared := id in cleared_ids
		var kind := str(node.get("type", ""))
		var priority := kind in ["boss", "elite"]
		var rim := GOLD if active else (CLEARED if cleared else LOCKED)
		var radius := 33.0 if active else (29.0 if priority else 26.0)
		if active:
			var pulse := 0.5 + 0.5 * sin(_clock * 3.2)
			draw_circle(p, radius + 15.0 + pulse * 4.0, Color(0.94, 0.78, 0.45, 0.10 + pulse * 0.08))
			draw_arc(p, radius + 8.0 + pulse * 3.0, 0.0, TAU, 48, Color(GOLD, 0.35 + pulse * 0.35), 2.0, true)
			if enter_button != null and enter_button.has_focus():
				draw_arc(p, radius + 11.0, 0.0, TAU, 48, Color(GOLD, 0.95), 3.0, true)
		draw_circle(p + Vector2(0, 4), radius + 1.0, Color("#0d1a18"))
		draw_circle(p, radius, rim)
		draw_circle(p, radius - 4.0, Color("#3b5144") if active else (Color("#35483d") if cleared else Color("#25352f")))
		if priority:
			draw_arc(p, radius - 9.0, 0.0, TAU, 36, Color(rim, 0.75), 1.5, true)
		if kind in ["boss", "elite"] or bool(node.get("final", false)):
			# Crowned seal for bosses, double seal for elites.
			var gem := PackedVector2Array([
				p + Vector2(0, -15), p + Vector2(11, -2), p + Vector2(7, 13),
				p + Vector2(-7, 13), p + Vector2(-11, -2),
			])
			draw_colored_polygon(gem, rim.lightened(0.12 if active else 0.0))
			draw_circle(p + Vector2(0, 0), 3.5, Color("#1d2c25"))
		else:
			var seal := PackedVector2Array([
				p + Vector2(0, -13), p + Vector2(10, 0), p + Vector2(0, 13), p + Vector2(-10, 0),
			])
			draw_colored_polygon(seal, rim)
		if cleared and not active:
			var mark := p + Vector2(0, radius - 3)
			draw_circle(mark, 3.0, Color("#14211d"))
		if active:
			var hint_alpha := 0.65 + 0.35 * sin(_clock * 3.2)
			if _hover:
				hint_alpha = 1.0
			if font != null:
				draw_string(font, p + Vector2(-70, -radius - 16), "ENTER", HORIZONTAL_ALIGNMENT_CENTER, 140, 16, Color(GOLD, hint_alpha))
		if font != null:
			var name_text := str(node.get("name", ""))
			var kind_label := "FINAL BOSS" if bool(node.get("final", false)) else kind.to_upper()
			var width := _label_width()
			var name_size := _name_font_size(font, name_text, width)
			var name_color := TEXT_LIGHT if active else (Color("#d7e0cc") if cleared else TEXT_DIM)
			draw_string(font, p + Vector2(-width * 0.5, radius + 27.0), name_text, HORIZONTAL_ALIGNMENT_CENTER, width, name_size, name_color)
			draw_string(font, p + Vector2(-width * 0.5, radius + 49.0), kind_label, HORIZONTAL_ALIGNMENT_CENTER, width, 16, Color(rim, 0.95))
