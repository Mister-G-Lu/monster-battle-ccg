extends Button

signal deploy_requested(lane: int)
signal card_dropped(hand_index: int, lane: int, card_uid: String)

const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const TEXT := Color("#edf3ff")
const MUTED := Color("#9aabc6")
const GREEN := Color("#64daa2")
const BORDER := Color("#2b3a56")
const PANEL := Color("#1c2840")
const LANE_NAMES := ["LEFT", "CENTER", "RIGHT"]

var _lane := -1
var _is_player := false
var _is_empty := false
var _can_deploy := false


func configure(unit, lane: int, is_player: bool, selected: bool, can_deploy: bool) -> void:
	_lane = lane
	_is_player = is_player
	_is_empty = unit == null
	_can_deploy = can_deploy
	custom_minimum_size = Vector2(0, 126)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	disabled = not is_player or not _is_empty or not can_deploy
	add_theme_font_size_override("font_size", 11)
	add_theme_stylebox_override(
		"normal", UIFactory.flat_style(PANEL, GREEN if selected else BORDER, 12, 1, 0, 0)
	)
	add_theme_stylebox_override("hover", UIFactory.flat_style(Color("#263550"), GREEN, 12, 1, 0, 0))
	add_theme_stylebox_override(
		"pressed", UIFactory.flat_style(Color("#303f5c"), GREEN, 12, 1, 0, 0)
	)
	add_theme_stylebox_override("disabled", UIFactory.flat_style(PANEL, BORDER, 12, 1, 0, 0))
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 5)
	stack.add_child(_label("LANE  %s" % LANE_NAMES[lane], 10, MUTED, true))
	if unit == null:
		if is_player:
			var hint := "DROP OR DEPLOY HERE" if can_deploy else "LANE LOCKED"
			stack.add_child(_label(hint, 12, GREEN if selected and can_deploy else MUTED, true))
		else:
			stack.add_child(_label("CLEAR", 15, Color("#64728a"), true))
	else:
		var tint := Color(str(unit.get("tint", "#75839a")))
		var name_label := _label(str(unit.get("name", "Unit")), 15, TEXT, true)
		stack.add_child(name_label)
		stack.add_child(
			_label("⚔ %d     ♥ %d" % [int(unit.attack), int(unit.health)], 14, tint, true)
		)
		stack.add_child(_label(str(unit.style).to_upper(), 10, tint, true))
		if is_player and not bool(unit.get("can_attack", false)):
			stack.add_child(_label("NEW · READIES NEXT ROUND", 9, MUTED))
	add_child(stack)
	if selected and can_deploy:
		pressed.connect(func(): deploy_requested.emit(lane))


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return (
		_is_player
		and _is_empty
		and _can_deploy
		and data is Dictionary
		and str(data.get("kind", "")) == "battle_card"
		and int(data.get("hand_index", -1)) >= 0
	)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if _can_drop_data(_at_position, data):
		card_dropped.emit(int(data.hand_index), _lane, str(data.get("card_uid", "")))


func _label(text_value: String, size: int, color: Color, bold := false) -> Label:
	return UIFactory.label(text_value, size, color, bold, HORIZONTAL_ALIGNMENT_CENTER)
