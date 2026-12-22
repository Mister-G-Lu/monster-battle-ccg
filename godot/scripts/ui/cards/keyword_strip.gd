extends HBoxContainer

## Compact row of keyword symbols (and optional values). Card faces and unit
## panels use this instead of spelling keyword names. The full explanation is
## shown by the card/unit detail popup. Unit panels can fit the row to their
## width: crowded rows step down in size before values can clip.

const KeywordIcon = preload("res://scripts/ui/cards/keyword_icon.gd")
const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")

const DEFAULT_ICON_PX := 19.0
const DEFAULT_FONT_SIZE := 14
const DEFAULT_STATUS_ICON_PX := 15.0
const DEFAULT_STATUS_FONT_SIZE := 13
const MIN_ICON_PX := 10.0
const MIN_FONT_SIZE := 10

## Kept for callers/tests that read the faction tag from the old powers label.
var text := ""

var _powers: Array = []
var _color := Color.WHITE
var _prefix := ""
var _card_type := ""
var _has_item := false
var _base_icon_px := DEFAULT_ICON_PX
var _base_font_size := DEFAULT_FONT_SIZE
var _fit_width := 0.0
var _fit_separation := 4


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func set_keywords(
	powers: Array,
	color: Color,
	prefix: String = "",
	icon_px: float = DEFAULT_ICON_PX,
	font_size: int = DEFAULT_FONT_SIZE,
	card_type: String = "",
	has_item: bool = false
) -> void:
	_powers = powers.duplicate(true)
	_color = color
	_prefix = prefix
	_card_type = card_type
	_has_item = has_item
	_base_icon_px = icon_px
	_base_font_size = font_size
	text = prefix
	if _fit_width > 0.0:
		_apply_fit()
	else:
		_rebuild(icon_px, font_size, get_theme_constant("separation"), true)


func set_statuses(statuses: Dictionary, color: Color, icon_px: float = DEFAULT_STATUS_ICON_PX, font_size: int = DEFAULT_STATUS_FONT_SIZE) -> void:
	set_keywords(KeywordSymbols.status_items(statuses), color, "", icon_px, font_size, "status")


## Keep every symbol and value inside `available` pixels. Normal rows keep
## their full size; crowded rows step down, then hide the prefix label last.
func fit_to_width(available: float, base_separation: int = 4) -> void:
	_fit_width = maxf(0.0, available)
	_fit_separation = base_separation
	if _fit_width <= 0.0:
		return
	_apply_fit()


func _apply_fit() -> void:
	if _powers.is_empty() and _prefix.is_empty():
		_clear_children()
		return
	for show_prefix in [true, false]:
		var icon_px := _base_icon_px
		var font_size := _base_font_size
		var separation := maxi(1, _fit_separation)
		while true:
			_rebuild(icon_px, font_size, separation, show_prefix)
			if _content_width(separation) <= _fit_width + 0.5:
				return
			if icon_px <= MIN_ICON_PX and font_size <= MIN_FONT_SIZE and separation <= 1:
				break
			icon_px = maxf(MIN_ICON_PX, icon_px - 1.0)
			font_size = maxi(MIN_FONT_SIZE, font_size - 1)
			separation = maxi(1, separation - 1)
	_clear_children()
	_rebuild(MIN_ICON_PX, MIN_FONT_SIZE, 0, false)


func _rebuild(icon_px: float, font_size: int, separation: int, show_prefix: bool) -> void:
	_clear_children()
	if show_prefix and not _prefix.is_empty():
		add_child(_make_label(_prefix, _color, font_size, true))
		if not _powers.is_empty():
			add_child(_make_label("·", _color.darkened(0.18), font_size, false))
	for power in _powers:
		if not power is Dictionary:
			continue
		var pname := str(power.get("name", ""))
		if pname.is_empty():
			continue
		add_child(KeywordIcon.new(pname, _color, icon_px))
		var value := int(power.get("value", 0))
		if value > 0 and KeywordSymbols.uses_value(pname, _card_type, _has_item):
			add_child(_make_label(str(value), _color, font_size, true))
	add_theme_constant_override("separation", separation)


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()


func _content_width(separation: int) -> float:
	var total := 0.0
	var count := 0
	for child in get_children():
		if child is Label:
			var label := child as Label
			var font: Font = label.get_theme_font("font")
			var font_size := label.get_theme_font_size("font_size")
			if font != null:
				total += font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			else:
				total += child.get_combined_minimum_size().x
		else:
			total += child.get_combined_minimum_size().x
		count += 1
	return total + float(separation) * float(maxi(0, count - 1))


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
