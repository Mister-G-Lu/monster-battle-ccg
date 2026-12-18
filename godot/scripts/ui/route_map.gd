extends Control

## A trail of carved seals for the current act.
signal enter_requested()

var nodes: Array = []
var current_id := ""
var cleared_ids: Array = []
var enter_button: Button


func configure(route_nodes: Array, active: String, cleared: Array) -> void:
	nodes = route_nodes
	current_id = active
	cleared_ids = cleared
	custom_minimum_size.y = 255
	enter_button = Button.new()
	enter_button.flat = true
	enter_button.focus_mode = Control.FOCUS_ALL
	enter_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	enter_button.tooltip_text = "Enter current encounter"
	enter_button.pressed.connect(func(): enter_requested.emit())
	add_child(enter_button)
	resized.connect(_place_button)
	_place_button()
	queue_redraw()


func _point(i: int) -> Vector2:
	var t := float(i) / maxf(1.0, float(nodes.size() - 1))
	return Vector2(105 + t * (size.x - 210), 90 + sin(t * TAU * 1.5) * 26)


func _place_button() -> void:
	if enter_button == null:
		return
	for i in range(nodes.size()):
		if str(nodes[i].get("id", "")) == current_id:
			enter_button.size = Vector2(70, 70)
			enter_button.position = _point(i) - Vector2(35, 35)
	queue_redraw()


func _draw() -> void:
	if nodes.is_empty() or size.x < 210:
		return
	var trail := PackedVector2Array()
	for i in range(nodes.size() - 1):
		var a := _point(i)
		var b := _point(i + 1)
		for j in range(25):
			var t := float(j) / 24.0
			trail.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * 24))
	if trail.size() > 1:
		draw_polyline(trail, Color(0.04, 0.08, 0.07, 0.9), 10, true)
		draw_polyline(trail, Color("#ad9661"), 3, true)
	var font := ThemeDB.fallback_font
	for i in range(nodes.size()):
		var p := _point(i)
		var id := str(nodes[i].get("id", ""))
		var active := id == current_id
		var cleared := id in cleared_ids
		var rim := Color("#f0cf87") if active else (Color("#8fb792") if cleared else Color("#6b776b"))
		if active:
			draw_circle(p, 43, Color(0.85, 0.71, 0.36, 0.15))
		draw_circle(p + Vector2(0, 4), 31, Color("#101e1c"))
		draw_circle(p, 30, rim)
		draw_circle(p, 26, Color("#35483d") if active or cleared else Color("#25352f"))
		var seal := PackedVector2Array([p+Vector2(0,-15),p+Vector2(12,0),p+Vector2(0,15),p+Vector2(-12,0)])
		draw_colored_polygon(seal, rim)
		if font != null:
			var name_text := str(nodes[i].get("name", ""))
			var kind := str(nodes[i].get("type", "")).to_upper()
			var width := maxf(150, (size.x - 100) / nodes.size())
			draw_string(font, p + Vector2(-width*0.5, 57), name_text, HORIZONTAL_ALIGNMENT_CENTER, width, 20, Color("#f0e6cc") if active or cleared else Color("#b6c0ae"))
			draw_string(font, p + Vector2(-width*0.5, 81), kind, HORIZONTAL_ALIGNMENT_CENTER, width, 14, rim)
