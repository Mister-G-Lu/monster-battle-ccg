extends Control

## Big blue mana-style hexagon that shows the player's crystals. Drawn in code
## so it scales with the layout and stays readable over the forest backdrop.

const CYAN_GLOW := Color(0.17, 0.55, 1.0)

var value := 0

var _value_label: Label = null
var _caption_label: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_labels()
	_layout_labels()
	_refresh()


func set_value(new_value: int) -> void:
	value = maxi(0, new_value)
	_ensure_labels()
	_layout_labels()
	_refresh()


func _refresh() -> void:
	_value_label.text = str(value)
	queue_redraw()


func _ensure_labels() -> void:
	if _value_label != null:
		return
	var number_font := SystemFont.new()
	number_font.font_names = PackedStringArray(
		["Segoe UI", "Arial", "Liberation Sans", "DejaVu Sans"]
	)
	number_font.font_weight = 800
	_value_label = Label.new()
	_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_value_label.add_theme_font_override("font", number_font)
	_value_label.add_theme_color_override("font_color", Color("#ffffff"))
	_value_label.add_theme_color_override("font_outline_color", Color("#082650"))
	_value_label.add_theme_constant_override("outline_size", 8)
	_value_label.add_theme_color_override("font_shadow_color", Color(0.01, 0.06, 0.16, 0.55))
	_value_label.add_theme_constant_override("shadow_offset_x", 0)
	_value_label.add_theme_constant_override("shadow_offset_y", 3)
	add_child(_value_label)
	_caption_label = Label.new()
	_caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.text = "CRYSTALS"
	_caption_label.add_theme_font_override("font", number_font)
	_caption_label.add_theme_font_size_override("font_size", 14)
	_caption_label.add_theme_color_override("font_color", Color("#d9f2ff"))
	_caption_label.add_theme_color_override("font_outline_color", Color("#061a36"))
	_caption_label.add_theme_constant_override("outline_size", 5)
	add_child(_caption_label)
	resized.connect(_layout_labels)


func _gem_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.43)


func _gem_radius() -> float:
	return minf(size.x * 0.335, size.y * 0.33)


## Local point just above the hexagon rim, where crystal floats spawn.
func gem_top_center() -> Vector2:
	return _gem_center() - Vector2(0, _gem_radius() * 1.07)


func _layout_labels() -> void:
	if _value_label == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var center := _gem_center()
	var radius := _gem_radius()
	var font_size := 46 if value < 10 else (40 if value < 100 else 32)
	_value_label.add_theme_font_size_override("font_size", font_size)
	_value_label.size = Vector2(size.x, radius * 1.25)
	_value_label.position = center - _value_label.size * 0.5 + Vector2(0, 1)
	_caption_label.size = Vector2(size.x, 22)
	_caption_label.position = Vector2(0, center.y + radius * 1.07 + 4.0)


func _hex_points(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(6):
		var angle := -PI * 0.5 + TAU * float(index) / 6.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	result.append(points[0])
	return result


func _draw() -> void:
	var center := _gem_center()
	var radius := _gem_radius()
	if radius <= 1.0:
		return
	# Soft blue halo so the gem reads as a mana source at a glance.
	for step in range(3):
		draw_circle(center, radius * (1.42 - 0.12 * step), Color(CYAN_GLOW, 0.07 + 0.05 * step))
	# Dark outline hexagon slightly bigger than the gem.
	var rim := _hex_points(center, radius * 1.07)
	draw_colored_polygon(rim, Color("#04142e"))
	# Faceted blue hexagon: six cut facets around an inner table.
	var outer := _hex_points(center, radius)
	var inner := _hex_points(center, radius * 0.56)
	var facet_colors := [
		Color("#a9e8ff"),
		Color("#55bcff"),
		Color("#2478e6"),
		Color("#123e98"),
		Color("#1c5cc0"),
		Color("#5cc6ff"),
	]
	for index in range(6):
		var next: int = (index + 1) % 6
		draw_colored_polygon(
			PackedVector2Array([outer[index], outer[next], inner[next], inner[index]]),
			facet_colors[index]
		)
	draw_colored_polygon(inner, Color("#2f8cf2"))
	draw_colored_polygon(
		_hex_points(center + Vector2(-radius * 0.07, -radius * 0.09), radius * 0.36),
		Color(0.72, 0.91, 1.0, 0.34)
	)
	# Specular glint on the top-left corner.
	draw_circle(center + Vector2(-radius * 0.23, -radius * 0.27), radius * 0.11, Color(1, 1, 1, 0.72))
	draw_circle(center + Vector2(-radius * 0.27, -radius * 0.31), radius * 0.05, Color(1, 1, 1, 0.92))
	# Crisp edges: dark rim, bright top-left catch light, inner table line.
	draw_polyline(_closed(rim), Color("#031024"), 3.0, true)
	draw_polyline(
		PackedVector2Array([outer[5], outer[0], outer[1]]),
		Color(0.9, 0.98, 1.0, 0.85),
		2.5,
		true
	)
	draw_polyline(_closed(inner), Color(0.82, 0.95, 1.0, 0.45), 1.6, true)
