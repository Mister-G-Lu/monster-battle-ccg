extends PopupPanel

## Full card/unit keyword explanation. Card faces show only symbols; this
## popup is opened by clicking the card (or the unit's "?" button) and shows
## a large card preview beside every keyword's full name and effect.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")
const KeywordIcon = preload("res://scripts/ui/cards/keyword_icon.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")

const TEXT := Color("#f1ecd9")
const MUTED := Color("#b8b7a2")
const GOLD := Color("#e5bd75")
const MIN_FONT_SIZE := 16
const POPUP_WIDTH := 1080
const POPUP_MAX_HEIGHT := 820
const PREVIEW_SIZE := Vector2(300, 420)

var _content: VBoxContainer
var _preview_holder: VBoxContainer
var _preview: CardView
var _scroll: ScrollContainer
var _keyword_rows: Array = []
var _status_rows: Array = []
var _has_lore := false
var _close: Button = null


func _init() -> void:
	wrap_controls = false
	min_size = Vector2i(900, 0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(columns)
	_preview_holder = VBoxContainer.new()
	_preview_holder.custom_minimum_size = Vector2(PREVIEW_SIZE.x, 0)
	_preview_holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_child(_preview_holder)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size.x = 420
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)
	popup_hide.connect(queue_free)


## Build the popup body without showing the window (used by tests too).
## unit_state is non-empty for a deployed unit: {hp, max_hp, armor}.
func build_details(
	card: Dictionary,
	item: Dictionary = {},
	statuses: Dictionary = {},
	unit_state: Dictionary = {}
) -> void:
	_clear_content()
	_keyword_rows.clear()
	_status_rows.clear()
	_has_lore = false
	var is_unit := not unit_state.is_empty()
	var card_type := "unit" if is_unit else str(card.get("type", "monster"))
	var has_item := not item.is_empty()
	var display_name := str(card.get("name", "")).strip_edges()
	if display_name.is_empty():
		display_name = "Card %s" % str(card.get("id", "?"))
	_add_preview(card)
	var title := UIFactory.label(display_name, 28, GOLD, true, HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(title)
	var subtitle_parts: Array[String] = [
		UIFactory.card_type_name(str(card.get("type", "monster"))),
		UIFactory.faction_name(card),
		str(card.get("quality", "normal")).capitalize(),
	]
	if not item.is_empty():
		subtitle_parts.append("Item: %s" % str(item.get("name", "Equipment")))
	var subtitle := UIFactory.label("  ·  ".join(subtitle_parts), MIN_FONT_SIZE, MUTED, false, HORIZONTAL_ALIGNMENT_LEFT)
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
		_content.add_child(UIFactory.label("  ·  ".join(stats), 18, TEXT, true, HORIZONTAL_ALIGNMENT_LEFT))
	var lore := str(card.get("lore", "")).strip_edges()
	if not lore.is_empty():
		_has_lore = true
		_content.add_child(UIFactory.label("LORE", MIN_FONT_SIZE, MUTED, true, HORIZONTAL_ALIGNMENT_LEFT))
		var lore_label := UIFactory.label(lore, MIN_FONT_SIZE, TEXT, false, HORIZONTAL_ALIGNMENT_LEFT)
		lore_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(lore_label)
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
		var flavor_label := UIFactory.label(flavor, MIN_FONT_SIZE, MUTED, false, HORIZONTAL_ALIGNMENT_LEFT)
		flavor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(flavor_label)
	else:
		_content.add_child(UIFactory.label("KEYWORDS", MIN_FONT_SIZE, MUTED, true, HORIZONTAL_ALIGNMENT_LEFT))
		for power in powers:
			_add_keyword_row(power, _keyword_rows, card_type, has_item, false, lone_crystal)
	if not statuses.is_empty():
		_content.add_child(UIFactory.label("STATUSES", MIN_FONT_SIZE, MUTED, true, HORIZONTAL_ALIGNMENT_LEFT))
		for row in KeywordSymbols.status_items(statuses):
			_add_keyword_row(row, _status_rows, card_type, has_item, true)
	var close := UIFactory.popup_close_button(hide)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(close)
	_close = close


func show_details(
	card: Dictionary,
	item: Dictionary = {},
	statuses: Dictionary = {},
	unit_state: Dictionary = {}
) -> void:
	theme = UIFactory.dark_theme()
	build_details(card, item, statuses, unit_state)
	var rows := _keyword_rows.size() + _status_rows.size()
	var popup_size := Vector2i(POPUP_WIDTH, _detail_height(rows))
	UIFactory.popup_centered_sized(self, popup_size)
	_focus_close.call_deferred()


func _focus_close() -> void:
	if is_instance_valid(_close) and is_inside_tree() and _close.is_visible_in_tree():
		_close.grab_focus()


## Popup height for the current detail content; lore adds one paragraph block.
func _detail_height(rows: int) -> int:
	var height := 520 if rows == 0 else mini(POPUP_MAX_HEIGHT, 370 + rows * 96)
	if _has_lore:
		height = mini(POPUP_MAX_HEIGHT, height + 110)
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
	if not is_instance_valid(existing):
		return
	if existing is Window:
		var window := existing as Window
		var owner := window.gui_get_focus_owner()
		if owner is Control:
			(owner as Control).release_focus()
		window.hide()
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


func _add_preview(card: Dictionary) -> void:
	var preview_data: Dictionary = card.duplicate(true) if card is Dictionary else {}
	if str(preview_data.get("uid", "")).is_empty():
		preview_data["uid"] = "detail_preview"
	_preview = CardView.new()
	_preview.name = "CardPreview"
	_preview.custom_minimum_size = PREVIEW_SIZE
	_preview.size = PREVIEW_SIZE
	_preview.focus_mode = Control.FOCUS_NONE
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_holder.add_child(_preview)
	_preview.configure(preview_data, -1, false, true)
	_preview.tooltip_text = ""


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
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(KeywordIcon.new(pname, GOLD, 26.0))
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 2)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading := KeywordSymbols.display_name(pname)
	if show_value:
		heading += " %d" % value
	var name_label := UIFactory.label(heading, 18, TEXT, true, HORIZONTAL_ALIGNMENT_LEFT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(name_label)
	var desc_label := UIFactory.label(desc, MIN_FONT_SIZE, MUTED, false, HORIZONTAL_ALIGNMENT_LEFT)
	desc_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(desc_label)
	row.add_child(stack)
	_content.add_child(row)
	target_rows.append({"keyword": pname, "name": heading, "desc": desc})


func _clear_content() -> void:
	_close = null
	if _content != null:
		for child in _content.get_children():
			_content.remove_child(child)
			child.free()
	if _preview_holder != null:
		for child in _preview_holder.get_children():
			_preview_holder.remove_child(child)
			child.free()
	_preview = null
	if _scroll != null:
		_scroll.scroll_vertical = 0
