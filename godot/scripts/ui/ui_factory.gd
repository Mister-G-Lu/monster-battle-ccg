extends RefCounted

## Shared presentation primitives. Keep one place for common label and panel
## styling; individual widgets remain free to compose their own layout.


static func label(
	text_value: String,
	font_size: int,
	color: Color,
	bold := false,
	alignment: int = HORIZONTAL_ALIGNMENT_LEFT,
	mouse_filter: int = Control.MOUSE_FILTER_IGNORE
) -> Label:
	var result := Label.new()
	result.text = text_value
	result.horizontal_alignment = alignment
	result.mouse_filter = mouse_filter
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	if bold:
		result.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.28))
		result.add_theme_constant_override("shadow_offset_x", 0)
		result.add_theme_constant_override("shadow_offset_y", 1)
	return result


static func flat_style(
	background: Color,
	border: Color,
	radius: int = 12,
	border_width: int = 1,
	padding_x: int = 10,
	padding_y: int = 8
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding_x
	style.content_margin_right = padding_x
	style.content_margin_top = padding_y
	style.content_margin_bottom = padding_y
	return style
