extends Button

## A battle-slot frame: the fixed drop/click target behind a deployed unit.
## Units themselves are drawn by battle_presenter as overlay nodes so they
## can tween between frames (deploys, shifts, lunges).

signal slot_clicked(side: String, pos: int)
signal card_dropped(hand_index: int, side: String, pos: int, card_uid: String)

const UIFactory = preload("res://scripts/ui/ui_factory.gd")

const TEXT := Color("#edf3ff")
const MUTED := Color("#9aabc6")
const GREEN := Color("#64daa2")
const BORDER := Color("#2b3a56")
const PANEL := Color("#141c2e")
const SLOT_NAMES := ["FRONT", "BACK · LEFT", "BACK · RIGHT"]

var side := "player"
var pos := 0
var targetable := false


func configure(new_side: String, new_pos: int) -> void:
	side = new_side
	pos = new_pos
	custom_minimum_size = Vector2(0, 132)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_font_size_override("font_size", 11)
	_refresh_style()
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 4)
	stack.add_child(_label("SLOT %s" % SLOT_NAMES[pos], 10, MUTED, true))
	stack.add_child(_label("—", 16, Color("#4b5a75"), true))
	add_child(stack)
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)


func set_targetable(value: bool) -> void:
	if targetable == value:
		return
	targetable = value
	_refresh_style()
	queue_redraw()


func _refresh_style() -> void:
	var border := GREEN if targetable else BORDER
	add_theme_stylebox_override("normal", UIFactory.flat_style(PANEL, border, 12, 2 if targetable else 1, 6, 4))
	add_theme_stylebox_override(
		"hover", UIFactory.flat_style(Color("#1b2740"), GREEN, 12, 2, 6, 4)
	)
	add_theme_stylebox_override(
		"pressed", UIFactory.flat_style(Color("#223152"), GREEN, 12, 3, 6, 4)
	)


func _on_pressed() -> void:
	slot_clicked.emit(side, pos)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return (
		targetable
		and data is Dictionary
		and str(data.get("kind", "")) == "battle_card"
		and int(data.get("hand_index", -1)) >= 0
	)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if _can_drop_data(_at_position, data):
		card_dropped.emit(int(data.hand_index), side, pos, str(data.get("card_uid", "")))


func _label(text_value: String, size: int, color: Color, bold := false) -> Label:
	return UIFactory.label(text_value, size, color, bold, HORIZONTAL_ALIGNMENT_CENTER)
