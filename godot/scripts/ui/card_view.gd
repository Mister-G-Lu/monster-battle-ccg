extends Button

signal card_selected(hand_index: int)

const UIFactory = preload("res://scripts/ui/ui_factory.gd")

const TEXT := Color("#edf3ff")
const BORDER := Color("#2b3a56")
const PANEL := Color("#1c2840")

var _hand_index := -1
var _card_uid := ""


func configure(card: Dictionary, hand_index: int, selected: bool, can_drag := true) -> void:
	_hand_index = hand_index
	_card_uid = str(card.get("uid", ""))
	disabled = not can_drag
	custom_minimum_size = Vector2(0, 112)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_text = "Art slot: %s" % str(card.get("art_key", "not assigned"))
	text = (
		"%s\n%s   ·   ATK %d   /   HP %d\n%s"
		% [
			str(card.name),
			str(card.style).to_upper(),
			int(card.attack),
			int(card.max_health),
			str(card.description)
		]
	)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_theme_font_size_override("font_size", 13)
	add_theme_color_override("font_color", TEXT)
	add_theme_color_override("font_hover_color", TEXT)
	var tint := Color(str(card.get("tint", "#75839a")))
	add_theme_stylebox_override(
		"normal",
		UIFactory.flat_style(PANEL, tint if selected else BORDER, 12, 2 if selected else 1, 0, 0)
	)
	add_theme_stylebox_override("hover", UIFactory.flat_style(Color("#263550"), tint, 12, 2, 0, 0))
	add_theme_stylebox_override(
		"pressed", UIFactory.flat_style(Color("#303f5c"), tint, 12, 2, 0, 0)
	)
	pressed.connect(func(): card_selected.emit(hand_index))


func build_drag_payload() -> Dictionary:
	if disabled or _hand_index < 0:
		return {}
	return {"kind": "battle_card", "hand_index": _hand_index, "card_uid": _card_uid}


func _get_drag_data(_at_position: Vector2) -> Variant:
	var payload := build_drag_payload()
	if payload.is_empty():
		return null
	var preview := PanelContainer.new()
	preview.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(PANEL, Color("#76bbff"), 12, 2, 0, 0)
	)
	var preview_label := Label.new()
	preview_label.text = "  %s  ·  %s  " % [text.split("\n")[0], str(_card_uid)]
	preview_label.add_theme_color_override("font_color", TEXT)
	preview.add_child(preview_label)
	set_drag_preview(preview)
	return payload
