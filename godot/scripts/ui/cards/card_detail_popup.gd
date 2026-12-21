extends PopupPanel

## Full card/unit keyword explanation. Card faces show only symbols; this
## popup is opened by clicking the card (or the unit's "?" button) and spells
## out every keyword with its full name and effect.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")
const KeywordIcon = preload("res://scripts/ui/cards/keyword_icon.gd")

const TEXT := Color("#f1ecd9")
const MUTED := Color("#aaa994")
const GOLD := Color("#e5bd75")

var _content: VBoxContainer
var _keyword_rows: Array = []
var _status_rows: Array = []
var _has_lore := false


func _init() -> void:
	wrap_controls = false
	min_size = Vector2i(500, 0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 440
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	popup_hide.connect(queue_free)


## Build the popup body without showing the window (used by tests too).
## unit_state is non-empty for a deployed unit: {hp, max_hp, armor}.
func build_details(
	card: Dictionary,
	item: Dictionary = {},
	statuses: Dictionary = {},
	unit_state: Dictionary = {}
) -> void:
	_clear()
	_keyword_rows.clear()
	_status_rows.clear()
	_has_lore = false
	var is_unit := not unit_state.is_empty()
	var card_type := "unit" if is_unit else str(card.get("type", "monster"))
	var has_item := not item.is_empty()
	var display_name := str(card.get("name", "")).strip_edges()
	if display_name.is_empty():
		display_name = "Card %s" % str(card.get("id", "?"))
	var title := UIFactory.label(display_name, 24, GOLD, true, HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(title)
	var subtitle_parts: Array[String] = [
		UIFactory.card_type_name(str(card.get("type", "monster"))),
		UIFactory.faction_name(card),
		str(card.get("quality", "normal")).capitalize(),
	]
	if not item.is_empty():
		subtitle_parts.append("Item: %s" % str(item.get("name", "Equipment")))
	var subtitle := UIFactory.label("  ·  ".join(subtitle_parts), 13, MUTED, false, HORIZONTAL_ALIGNMENT_LEFT)
	_content.add_child(subtitle)
	var stats: Array[String] = []
	if is_unit:
		stats.append("HP %d / %d" % [int(unit_state.get("hp", 0)), int(unit_state.get("max_hp", 0))])
		if int(unit_state.get("armor", 0)) > 0:
			stats.append("Armor %d" % int(unit_state.get("armor", 0)))
	else:
		if card.has("cost"):
			stats.append("Cost %d" % int(card.get("cost", 0)))
		if card.has("hp"):
			stats.append("HP %d" % int(card.get("hp", 0)))
	if not stats.is_empty():
		_content.add_child(UIFactory.label("  ·  ".join(stats), 14, TEXT, true, HORIZONTAL_ALIGNMENT_LEFT))
	var lore := str(card.get("lore", "")).strip_edges()
	if not lore.is_empty():
		_has_lore = true
		_content.add_child(UIFactory.label("LORE", 11, MUTED, true, HORIZONTAL_ALIGNMENT_LEFT))
		_content.add_child(UIFactory.label(lore, 13, TEXT, false, HORIZONTAL_ALIGNMENT_LEFT))
	var rule := ColorRect.new()
	rule.color = Color("#718475", 0.55)
	rule.custom_minimum_size.y = 1
	_content.add_child(rule)
	var powers := KeywordSymbols.merge_powers(card, item)
	var lone_crystal := (
		not is_unit
		and card_type == "consume"
		and powers.size() == 1
		and str(powers[0].get("name", "")) == "crystal"
	)
	if powers.is_empty():
		var flavor := str(card.get("description", "")).strip_edges()
		if flavor.is_empty() or not item.is_empty():
			flavor = "No keyword effects."
		_content.add_child(UIFactory.label(flavor, 14, MUTED, false, HORIZONTAL_ALIGNMENT_LEFT))
	else:
		_content.add_child(UIFactory.label("KEYWORDS", 11, MUTED, true, HORIZONTAL_ALIGNMENT_LEFT))
		for power in powers:
			_add_keyword_row(power, _keyword_rows, card_type, has_item, false, lone_crystal)
	if not statuses.is_empty():
		_content.add_child(UIFactory.label("STATUSES", 11, MUTED, true, HORIZONTAL_ALIGNMENT_LEFT))
		for row in KeywordSymbols.status_items(statuses):
			_add_keyword_row(row, _status_rows, card_type, has_item, true)
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(hide)
	_content.add_child(close)


func show_details(
	card: Dictionary,
	item: Dictionary = {},
	statuses: Dictionary = {},
	unit_state: Dictionary = {}
) -> void:
	theme = UIFactory.dark_theme()
	build_details(card, item, statuses, unit_state)
	var rows := _keyword_rows.size() + _status_rows.size()
	var popup_size := Vector2i(500, _detail_height(rows))
	UIFactory.popup_centered_sized(self, popup_size)


## Popup height for the current detail content; lore adds one paragraph block.
func _detail_height(rows: int) -> int:
	var height := 230 if rows == 0 else mini(820, 190 + rows * 92 + 20)
	if _has_lore:
		height = mini(820, height + 76)
	return height


## Create, add, and show a detail popup under parent.
static func open(
	parent: Node,
	card: Dictionary,
	item: Dictionary = {},
	statuses: Dictionary = {},
	unit_state: Dictionary = {}
) -> PopupPanel:
	if not is_instance_valid(parent):
		return null
	var popup = load("res://scripts/ui/cards/card_detail_popup.gd").new()
	parent.add_child(popup)
	popup.show_details(card, item, statuses, unit_state)
	return popup


## Free an existing detail popup if it is still alive. Accepts an untyped
## value because closing a popup frees it while callers may still hold it.
static func dismiss(existing) -> void:
	if is_instance_valid(existing):
		existing.queue_free()


## Free the old popup, if any, and open a new detail popup under parent.
## Empty cards are ignored, leaving a live popup open. The first argument is
## untyped on purpose so a previously freed popup handle never raises a type
## error.
static func replace(
	existing,
	parent: Node,
	card: Dictionary,
	item: Dictionary = {},
	statuses: Dictionary = {},
	unit_state: Dictionary = {}
) -> PopupPanel:
	if card.is_empty():
		if is_instance_valid(existing):
			return existing
		return null
	dismiss(existing)
	return open(parent, card, item, statuses, unit_state)


## Replace the owner's detail popup and clear it through on_hidden when the
## popup closes. A freed previous handle is ignored, so inspection always opens.
static func replace_owned(
	existing,
	parent: Node,
	card: Dictionary,
	on_hidden: Callable,
	item: Dictionary = {},
	statuses: Dictionary = {},
	unit_state: Dictionary = {}
) -> PopupPanel:
	var previous = existing if is_instance_valid(existing) else null
	var popup := replace(previous, parent, card, item, statuses, unit_state)
	if popup != null and popup != previous and on_hidden.is_valid():
		popup.popup_hide.connect(on_hidden.bind(popup))
	return popup


func _add_keyword_row(
	power: Dictionary,
	target_rows: Array,
	card_type: String = "",
	has_item: bool = false,
	is_status: bool = false,
	lone_crystal: bool = false
) -> void:
	var pname := str(power.get("name", ""))
	if pname.is_empty():
		return
	var value := int(power.get("value", 0))
	var desc := KeywordSymbols.explanation(pname) if is_status else KeywordSymbols.explanation(pname, card_type, has_item, lone_crystal)
	var show_value := value > 0 and (is_status or KeywordSymbols.uses_value(pname, card_type, has_item))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(KeywordIcon.new(pname, GOLD, 24.0))
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 1)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading := KeywordSymbols.display_name(pname)
	if show_value:
		heading += " %d" % value
	var name_label := UIFactory.label(heading, 15, TEXT, true, HORIZONTAL_ALIGNMENT_LEFT)
	stack.add_child(name_label)
	var desc_label := UIFactory.label(desc, 13, MUTED, false, HORIZONTAL_ALIGNMENT_LEFT)
	desc_label.custom_minimum_size.x = 380
	stack.add_child(desc_label)
	row.add_child(stack)
	_content.add_child(row)
	target_rows.append({"keyword": pname, "name": heading, "desc": desc})


func _clear() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.free()

