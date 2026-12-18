extends HBoxContainer

## Compact row of keyword symbols (and optional values). Card faces and unit
## panels use this instead of spelling keyword names. The full explanation is
## shown by the card/unit detail popup.

const KeywordIcon = preload("res://scripts/ui/keyword_icon.gd")
const KeywordSymbols = preload("res://scripts/ui/keyword_symbols.gd")

## Kept for callers/tests that read the faction tag from the old powers label.
var text := ""


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func set_keywords(
	powers: Array,
	color: Color,
	prefix: String = "",
	icon_px: float = 16.0,
	font_size: int = 11,
	card_type: String = "",
	has_item: bool = false
) -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	text = prefix
	if not prefix.is_empty():
		add_child(_make_label(prefix, color, font_size, true))
		if not powers.is_empty():
			add_child(_make_label("·", color.darkened(0.18), font_size, false))
	for power in powers:
		if not power is Dictionary:
			continue
		var pname := str(power.get("name", ""))
		if pname.is_empty():
			continue
		add_child(KeywordIcon.new(pname, color, icon_px))
		var value := int(power.get("value", 0))
		if value > 0 and KeywordSymbols.uses_value(pname, card_type, has_item):
			add_child(_make_label(str(value), color, font_size, true))


func set_statuses(statuses: Dictionary, color: Color, icon_px: float = 13.0, font_size: int = 10) -> void:
	var items: Array = []
	for name in statuses:
		var value := 0
		var entry = statuses[name]
		if entry is Dictionary and str(name) in KeywordSymbols.VALUE_STATUSES:
			value = int(entry.get("value", 0))
		items.append({"name": str(name), "value": value})
	set_keywords(items, color, "", icon_px, font_size, "status")


func _make_label(value: String, color: Color, font_size: int, bold: bool) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
		label.add_theme_constant_override("shadow_offset_x", 0)
		label.add_theme_constant_override("shadow_offset_y", 1)
	return label
