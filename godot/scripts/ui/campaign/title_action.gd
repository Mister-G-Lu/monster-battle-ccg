extends Button

## Carved stone actions for the title screen.
const DISABLED_BASE := Color("#2b3833")
const DISABLED_TRIM := Color("#8d998d")
const DISABLED_INK := Color("#e2e6da")
var caption := ""
var primary := false
var glow := 0.0
var _drawn_disabled := false


func _ready() -> void:
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)


func _process(delta: float) -> void:
	var target := 0.0 if disabled else (1.0 if is_hovered() or has_focus() else 0.0)
	if absf(glow - target) > 0.003:
		glow = lerpf(glow, target, 1.0 - exp(-delta * 13.0))
		queue_redraw()
	if disabled != _drawn_disabled:
		_drawn_disabled = disabled
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var edge := PackedVector2Array([Vector2(13, 0), Vector2(w-18, 0), Vector2(w, h*0.5), Vector2(w-18, h), Vector2(13, h), Vector2(0, h*0.5)])
	var shadow := PackedVector2Array()
	for p in edge:
		shadow.append(p + Vector2(0, 5))
	draw_colored_polygon(shadow, Color(0.02, 0.04, 0.04, 0.75))
	var base := Color("#39483e") if primary else Color("#20332e")
	var trim := Color("#d6af6b") if primary else Color("#708373")
	var ink := Color("#f3e5c3") if primary or glow > 0.3 else Color("#d4d9c7")
	if disabled:
		# Keep disabled actions dimmed by fill and trim, not by fading the text.
		base = DISABLED_BASE
		trim = DISABLED_TRIM
		ink = DISABLED_INK
	draw_colored_polygon(edge, base.lerp(Color("#61705a"), glow * 0.5))
	draw_polyline(PackedVector2Array([edge[0], edge[1], edge[2], edge[3], edge[4], edge[5], edge[0]]), trim.lerp(Color("#f6d694"), glow), 2.0 + glow, true)
	draw_line(Vector2(19, 5), Vector2(w-25, 5), Color(0.85, 0.76, 0.52, 0.23 + glow*0.3), 1.0, true)
	var center := Vector2(30, h*0.5)
	var rune := PackedVector2Array([center+Vector2(0,-11),center+Vector2(8,0),center+Vector2(0,11),center+Vector2(-8,0)])
	draw_colored_polygon(rune, trim.lerp(Color("#f8d997"), glow))
	draw_circle(center, 2.0, base)
	var font := get_theme_font("font")
	var font_size := 26 if primary else 24
	draw_string(font, Vector2(54, (h + font.get_ascent(font_size) - font.get_descent(font_size))*0.5), caption, HORIZONTAL_ALIGNMENT_LEFT, w-84, font_size, ink)
	if not disabled and (primary or glow > 0.2):
		draw_line(Vector2(w-36,h*0.5-6), Vector2(w-30,h*0.5), trim, 2, true)
		draw_line(Vector2(w-30,h*0.5), Vector2(w-36,h*0.5+6), trim, 2, true)
