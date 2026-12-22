extends Button

## One hand-painted stone terrain pad and its real drag/drop hit area.
signal slot_clicked(side: String, pos: int)
signal slot_inspect_requested(side: String, pos: int)
signal card_dropped(hand_index: int, side: String, pos: int, card_uid: String)

const EDGE := Color("#aaa17b")
const LICHEN := Color("#718054")
const ROMAN := ["I", "II", "III"]
const ROLE_FONT_SIZE := 16

var side := "player"
var pos := 0
var targetable := false
var hovering := false


func configure(new_side: String, new_pos: int) -> void:
	side = new_side
	pos = new_pos
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(0, 156)
	flat = true
	add_theme_stylebox_override("normal", _empty_style())
	add_theme_stylebox_override("hover", _empty_style())
	add_theme_stylebox_override("pressed", _empty_style())
	add_theme_stylebox_override("disabled", _empty_style())
	mouse_entered.connect(func(): hovering = true; queue_redraw())
	mouse_exited.connect(func(): hovering = false; queue_redraw())
	pressed.connect(_on_pressed)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0 or h <= 0:
		return
	var lift := -3.0 if hovering or targetable else 0.0
	var top := PackedVector2Array([
		Vector2(w * 0.075, h * 0.20 + lift), Vector2(w * 0.88, h * 0.08 + lift),
		Vector2(w * 0.97, h * 0.76 + lift), Vector2(w * 0.15, h * 0.94 + lift)
	])
	var lip := PackedVector2Array([
		top[3], top[2], top[2] + Vector2(0, h * 0.085),
		top[3] + Vector2(0, h * 0.085)
	])
	var shadow := PackedVector2Array([
		top[0] + Vector2(0, h * 0.11), top[1] + Vector2(0, h * 0.11),
		top[2] + Vector2(0, h * 0.11), top[3] + Vector2(0, h * 0.11)
	])
	draw_colored_polygon(shadow, Color(0.02, 0.03, 0.025, 0.72))
	draw_colored_polygon(lip, Color("#373d34"))
	draw_colored_polygon(top, Color("#686858") if hovering else Color("#53594e"))
	var inset := PackedVector2Array([
		top[0] + Vector2(w * 0.025, h * 0.035), top[1] + Vector2(-w * 0.025, h * 0.035),
		top[2] + Vector2(-w * 0.032, -h * 0.045), top[3] + Vector2(w * 0.035, -h * 0.045)
	])
	draw_colored_polygon(inset, Color("#737360") if hovering else Color("#626657"))
	var inner := PackedVector2Array([
		inset[0] + Vector2(w * 0.018, h * 0.025), inset[1] + Vector2(-w * 0.018, h * 0.025),
		inset[2] + Vector2(-w * 0.018, -h * 0.028), inset[3] + Vector2(w * 0.018, -h * 0.028)
	])
	draw_colored_polygon(inner, Color("#494e45"))
	# Fine cut-stone grain and two asymmetrical cracks give each pad a hand-cut feel.
	draw_line(inner[0].lerp(inner[1], 0.18), inner[0].lerp(inner[1], 0.42) + Vector2(-w * 0.015, h * 0.025), Color("#8a8871", 0.48), 1.3, true)
	draw_line(inner[2].lerp(inner[3], 0.57), inner[2].lerp(inner[3], 0.77) + Vector2(w * 0.02, h * 0.022), Color("#292f2b", 0.68), 1.5, true)
	draw_line(Vector2(w * 0.34, h * 0.30 + lift), Vector2(w * 0.37, h * 0.39 + lift), Color("#a6a184", 0.32), 1.0, true)
	# Moss creeps over opposite corners; the center remains calm for monster art.
	for t in [0.0, 0.12, 0.23]:
		draw_line(Vector2(w * (0.11 + t), h * 0.23 + lift), Vector2(w * (0.085 + t), h * (0.29 + t * 0.08) + lift), Color(LICHEN, 0.55), 2.0, true)
		draw_line(Vector2(w * (0.88 - t), h * 0.78 + lift), Vector2(w * (0.9 - t), h * (0.71 + t * 0.08) + lift), Color(LICHEN, 0.48), 2.0, true)
	# Engraved position mark lives on the leading lip, not over deployed units.
	var mark_color := Color("#f6d89a") if targetable else Color("#e0d5aa", 0.86)
	var font := ThemeDB.fallback_font
	if font != null:
		var role := "MELEE" if pos == 0 else "RANGED"
		draw_string(font, Vector2(w * 0.3, h * 0.88), role, HORIZONTAL_ALIGNMENT_CENTER, w * 0.4, ROLE_FONT_SIZE, mark_color)
	var edge := Color("#e9c576") if targetable else (Color("#b9b493", 0.48) if side == "player" else Color("#d2a28a", 0.48))
	draw_polyline(PackedVector2Array([top[0], top[1], top[2], top[3]]), edge, 2.0 if targetable else 1.2, true)
	if targetable:
		draw_arc(Vector2(w * 0.5, h * 0.53), minf(w, h) * 0.24, 0.0, TAU, 48, Color("#f3ca79", 0.78), 2.5, true)


func set_targetable(value: bool) -> void:
	if targetable == value:
		return
	targetable = value
	queue_redraw()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return targetable and data is Dictionary and str(data.get("kind", "")) == "battle_card" and int(data.get("hand_index", -1)) >= 0


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if _can_drop_data(_at_position, data):
		card_dropped.emit(int(data.hand_index), side, pos, str(data.get("card_uid", "")))


func _on_pressed() -> void:
	slot_clicked.emit(side, pos)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		slot_inspect_requested.emit(side, pos)
		accept_event()


func _empty_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style
