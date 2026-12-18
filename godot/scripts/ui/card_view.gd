extends Button

## Hand card widget: cost badge, type-colored frame, power summary.
## Emits card_selected for click-to-play and card_drag_started so the main
## screen can highlight legal targets while a drag is in flight.

signal card_selected(hand_index: int)
signal card_drag_started(hand_index: int)

const UIFactory = preload("res://scripts/ui/ui_factory.gd")

const TEXT := Color("#edf3ff")
const MUTED := Color("#9aabc6")
const BORDER := Color("#2b3a56")
const PANEL := Color("#1c2840")
const CRYSTAL := Color("#7ee0ff")
const TYPE_COLORS := {
	"monster": Color("#58c78a"),
	"equip": Color("#f1c66d"),
	"armor": Color("#6fb7ff"),
	"consume": Color("#c79bff"),
}

var _hand_index := -1
var _card_uid := ""


func configure(
	card: Dictionary, hand_index: int, selected: bool, playable: bool, affordable: bool = true
) -> void:
	_hand_index = hand_index
	_card_uid = str(card.get("uid", "")) if card is Dictionary else ""
	disabled = not playable or _card_uid.is_empty()
	custom_minimum_size = Vector2(0, 138)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var card_type := str(card.get("type", "monster")) if card is Dictionary else ""
	var accent: Color = TYPE_COLORS.get(card_type, BORDER)
	if affordable:
		modulate = Color.WHITE
	else:
		modulate = Color(0.72, 0.74, 0.82)
	if _card_uid.is_empty():
		text = "—"
		tooltip_text = "Empty hand slot (deck exhausted)"
	else:
		var cost := int(card.get("cost", 0))
		var lines: Array[String] = []
		lines.append("COST %d   ·   %s" % [cost, _type_label(card_type)])
		lines.append(str(card.get("name", "Card")))
		var description := str(card.get("description", ""))
		if description.is_empty():
			description = "No powers"
		lines.append(description)
		if card_type == "monster":
			lines.append("HP %d   ·   %s" % [int(card.get("hp", 0)), _kind_label(card)])
		else:
			lines.append(_kind_label(card))
		text = "\n".join(lines)
		tooltip_text = "%s (%s)" % [str(card.get("name", "")), str(card.get("quality", ""))]
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_theme_font_size_override("font_size", 12)
	add_theme_color_override("font_color", TEXT)
	add_theme_color_override("font_hover_color", TEXT)
	add_theme_stylebox_override(
		"normal",
		UIFactory.flat_style(PANEL, accent if selected else BORDER, 12, 3 if selected else 1, 8, 6)
	)
	add_theme_stylebox_override(
		"hover", UIFactory.flat_style(Color("#263550"), accent, 12, 2, 8, 6)
	)
	add_theme_stylebox_override(
		"pressed", UIFactory.flat_style(Color("#303f5c"), accent, 12, 3, 8, 6)
	)
	add_theme_stylebox_override(
		"disabled", UIFactory.flat_style(Color("#141b2b"), Color("#232d42"), 12, 1, 8, 6)
	)
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)


func _on_pressed() -> void:
	card_selected.emit(_hand_index)


func build_drag_payload() -> Dictionary:
	if disabled or _hand_index < 0 or _card_uid.is_empty():
		return {}
	return {"kind": "battle_card", "hand_index": _hand_index, "card_uid": _card_uid}


func _get_drag_data(_at_position: Vector2) -> Variant:
	var payload := build_drag_payload()
	if payload.is_empty():
		return null
	card_drag_started.emit(_hand_index)
	var preview := PanelContainer.new()
	preview.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(PANEL, Color("#76bbff"), 12, 2, 6, 4)
	)
	var preview_label := Label.new()
	preview_label.text = "  %s  " % text.split("\n")[1] if text.split("\n").size() > 1 else "  Card  "
	preview_label.add_theme_color_override("font_color", TEXT)
	preview.add_child(preview_label)
	set_drag_preview(preview)
	return payload


func _type_label(card_type: String) -> String:
	match card_type:
		"monster":
			return "MONSTER"
		"equip":
			return "EQUIP WEAPON"
		"armor":
			return "ARMOR"
		"consume":
			return "CONSUME"
	return card_type.to_upper()


func _kind_label(card: Dictionary) -> String:
	var kinds: Array = card.get("kind_list", [])
	if kinds.is_empty():
		return ""
	return "·  " + " / ".join(PackedStringArray(kinds)).to_upper()
