extends Control

## Overlay node for one deployed unit. Lives on the presenter's board layer
## above the slot frames so it can tween freely (deploys, lane shifts,
## attack lunges) without disturbing the layout.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const CardIllustration = preload("res://scripts/ui/cards/card_illustration.gd")
const CardArtLibrary = preload("res://scripts/ui/cards/card_art_library.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const KeywordStrip = preload("res://scripts/ui/cards/keyword_strip.gd")
const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")
const CardDetailPopup = preload("res://scripts/ui/cards/card_detail_popup.gd")

const TEXT := Color("#f1ecd9")
const MUTED := Color("#aaa994")
const HP_OK := Color("#8ecd82")
const HP_LOW := Color("#e37d62")
const ARMOR_BLUE := Color("#81c7bd")
const STATS_BASE_FONT := 16
const STATS_SCALE_2_FONT := 26
const STATS_SCALE_3_FONT := 36
const STATS_SCALE_2_HEIGHT := 132.0
const STATS_SCALE_3_HEIGHT := 190.0

var uid := ""
var side := "player"
var pos := 0
var hp := 0
var max_hp := 1
var armor := 0
var card: Dictionary = {}
var item: Dictionary = {}
var statuses: Dictionary = {}
## Stat line magnification from Settings: 1× normal, 2×, or 3× (max).
var stats_scale := 1

var _name_label: Label
var _stats_label: Label
var _powers_label: Control
var _status_label: Control
var _style: StyleBoxFlat
var _faction_color := Color("#9aa7bd")
var _faction_colors: Array = []
var _equipment_tab: Button
var _equipment_popup: PopupPanel
var _info_button: Button
var _detail_popup: PopupPanel
var _portrait_art: TextureRect
var _row: HBoxContainer
var _portrait: CardIllustration
var _stack: VBoxContainer


## Panel bounds for one deployed unit at a monster-stats size setting.
## Wider and taller panels let the stat line stay readable at 2× and 3×.
static func scaled_panel_size(base_size: Vector2, frame_width: float, scale: int) -> Vector2:
	match clampi(int(scale), 1, PlaybackSettings.MAX_STATS_SCALE):
		2:
			return Vector2(maxf(base_size.x, frame_width * 0.92), maxf(base_size.y, STATS_SCALE_2_HEIGHT))
		3:
			return Vector2(base_size.x, maxf(base_size.y, STATS_SCALE_3_HEIGHT))
	return base_size


## Readable stat-line size for one monster-stats scale setting.
static func stats_font_size(scale: int) -> int:
	match clampi(int(scale), 1, PlaybackSettings.MAX_STATS_SCALE):
		2:
			return STATS_SCALE_2_FONT
		3:
			return STATS_SCALE_3_FONT
	return STATS_BASE_FONT


func _draw() -> void:
	# The whole border is the creature's faction colour; board half (top row
	# for the opponent, bottom row for the player) tells the sides apart.
	if _style != null:
		draw_style_box(_style, Rect2(Vector2.ZERO, size))
	if _faction_colors.size() >= 2:
		UIFactory.draw_dual_frame(self, size, _faction_colors, 10.0, 3.0)


func configure(
	new_card: Dictionary, new_side: String, new_pos: int, new_hp: int, new_armor: int
) -> void:
	card = new_card
	uid = str(new_card.get("uid", ""))
	side = new_side
	pos = new_pos
	hp = new_hp
	max_hp = maxi(1, int(new_card.get("hp", 1)))
	armor = new_armor
	item = {}
	statuses = {}
	_faction_color = UIFactory.faction_color(new_card)
	_faction_colors = UIFactory.faction_colors(new_card)
	custom_minimum_size = Vector2(0, 100)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_equipment_tab = Button.new()
	_equipment_tab.focus_mode = Control.FOCUS_NONE
	_equipment_tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_equipment_tab.show_behind_parent = true
	_equipment_tab.add_theme_font_size_override("font_size", 15)
	_equipment_tab.clip_text = true
	_style_equipment_tab(_faction_color)
	_equipment_tab.add_theme_color_override("font_color", TEXT)
	_equipment_tab.add_theme_color_override("font_hover_color", Color("#fff3d6"))
	_equipment_tab.pressed.connect(_show_equipment)
	add_child(_equipment_tab)
	_info_button = Button.new()
	_info_button.text = "?"
	_info_button.tooltip_text = "Keyword details"
	_info_button.focus_mode = Control.FOCUS_NONE
	_info_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_info_button.custom_minimum_size = Vector2(24, 24)
	_info_button.add_theme_font_size_override("font_size", 16)
	_info_button.add_theme_color_override("font_color", MUTED)
	_info_button.add_theme_color_override("font_hover_color", Color("#fff3d6"))
	_info_button.add_theme_color_override("font_pressed_color", TEXT)
	_info_button.add_theme_stylebox_override("normal", UIFactory.flat_style(Color(0, 0, 0, 0.55), Color(_faction_color.r, _faction_color.g, _faction_color.b, 0.8), 12, 1, 0, 0))
	_info_button.add_theme_stylebox_override("hover", UIFactory.flat_style(_faction_color.darkened(0.45), Color("#e4d39b"), 12, 1, 0, 0))
	_info_button.add_theme_stylebox_override("pressed", UIFactory.flat_style(_faction_color.darkened(0.65), Color("#e4d39b"), 12, 1, 0, 0))
	_info_button.pressed.connect(show_detail)
	_info_button.z_index = 5
	add_child(_info_button)
	resized.connect(_place_equipment_tab)
	resized.connect(_place_info_button)
	resized.connect(_fit_power_strip)
	_place_equipment_tab()
	_place_info_button()
	var tint := _faction_color
	# Full faction-coloured border so every unit reads at a glance.
	_style = UIFactory.flat_style(Color("#172621", 0.94), tint, 10, 3, 8, 5)
	queue_redraw()
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -10
	row.offset_top = 8
	row.offset_bottom = -8
	row.add_theme_constant_override("separation", 9)
	add_child(row)
	_row = row
	var portrait := CardIllustration.new()
	portrait.custom_minimum_size = Vector2(70, 70)
	portrait.card_type = "monster"
	portrait.card_name = str(new_card.get("name", "Creature"))
	portrait.tint = tint
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	_portrait = portrait
	_portrait_art = CardArtLibrary.mount(portrait)
	CardArtLibrary.show_art(_portrait_art, str(new_card.get("art_key", "")))
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 2)
	var display_name := str(new_card.get("name", "")).strip_edges()
	if display_name.is_empty():
		display_name = "Card %s" % str(new_card.get("id", "?"))
	_name_label = UIFactory.label(display_name, 21, TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_stats_label = UIFactory.label("", STATS_BASE_FONT, TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_stats_label.add_theme_color_override("font_outline_color", Color("#0b1513"))
	_stats_label.add_theme_constant_override("outline_size", 4)
	_powers_label = KeywordStrip.new()
	_powers_label.custom_minimum_size.y = 20
	_powers_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label = KeywordStrip.new()
	_status_label.custom_minimum_size.y = 18
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label in [_name_label, _stats_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(_name_label)
	stack.add_child(_stats_label)
	stack.add_child(_powers_label)
	stack.add_child(_status_label)
	row.add_child(stack)
	_stack = stack
	_apply_stats_scale_layout()
	_refresh_labels()


func _place_equipment_tab() -> void:
	if _equipment_tab == null:
		return
	if stats_scale >= 3:
		# Keep the gear button inside the tall 3× panel so hand cards cannot cover it.
		_equipment_tab.show_behind_parent = false
		_equipment_tab.z_index = 4
		_equipment_tab.add_theme_font_size_override("font_size", 12)
		_equipment_tab.position = Vector2(10, size.y - 30)
		_equipment_tab.size = Vector2(56, 22)
	else:
		_equipment_tab.show_behind_parent = true
		_equipment_tab.z_index = 0
		_equipment_tab.add_theme_font_size_override("font_size", 15)
		_equipment_tab.position = Vector2(size.x * 0.10, size.y - 10)
		_equipment_tab.size = Vector2(size.x * 0.80, 34)


func _place_info_button() -> void:
	if _info_button == null:
		return
	_info_button.position = Vector2(6, 6)
	_info_button.size = Vector2(24, 24)


## Show the attached card beneath the unit.
func attach_item(item_card: Dictionary) -> void:
	if _equipment_popup != null:
		_equipment_popup.hide()
	item = item_card
	_refresh_labels()


func detach_item() -> void:
	item = {}
	_refresh_labels()


func set_hp(value: int) -> void:
	hp = maxi(0, value)
	_refresh_labels()


func set_armor(value: int) -> void:
	armor = maxi(0, value)
	_refresh_labels()


func set_statuses(new_statuses: Dictionary) -> void:
	statuses = new_statuses.duplicate()
	_refresh_labels()


## Change the stat-line size on a live unit (Settings dialog callback).
func set_stats_scale(scale: int) -> void:
	var next_scale := clampi(int(scale), 1, PlaybackSettings.MAX_STATS_SCALE)
	if next_scale == stats_scale and _stats_label != null:
		return
	stats_scale = next_scale
	if _stats_label == null:
		return
	_apply_stats_scale_layout()
	_refresh_labels()


func _apply_stats_scale_layout() -> void:
	if _stats_label == null:
		return
	stats_scale = clampi(stats_scale, 1, PlaybackSettings.MAX_STATS_SCALE)
	_stats_label.add_theme_font_size_override("font_size", stats_font_size(stats_scale))
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_stats_label.clip_text = true
	_stack.add_theme_constant_override("separation", 1 if stats_scale >= 3 else 2)
	_powers_label.add_theme_constant_override("separation", 3 if stats_scale >= 3 else 4)
	_status_label.add_theme_constant_override("separation", 4)
	var portrait_px := 52 if stats_scale >= 3 else 70
	_portrait.custom_minimum_size = Vector2(portrait_px, portrait_px)
	_place_equipment_tab()


func _refresh_labels() -> void:
	var low := hp <= maxi(1, int(max_hp * 0.34))
	var hp_color := HP_LOW if low else HP_OK
	var powers := _merged_powers()
	var line := "♥ %d/%d" % [hp, max_hp]
	if armor > 0:
		if stats_scale >= 3:
			line += "\nARMOR %d" % armor
		else:
			line += " · ARMOR %d" % armor
	_stats_label.text = line
	_stats_label.add_theme_color_override("font_color", hp_color)
	var faction_tag := UIFactory.faction_name(card).to_upper()
	_powers_label.set_keywords(powers, _faction_color.lightened(0.3), faction_tag, 19.0, 14, "unit", not item.is_empty())
	_powers_label.visible = not powers.is_empty()
	_status_label.set_statuses(statuses, MUTED, 15.0, 13)
	_status_label.visible = not statuses.is_empty()
	_fit_power_strip()
	if _info_button != null:
		_info_button.visible = not powers.is_empty() or not statuses.is_empty()
	_equipment_tab.visible = not item.is_empty()
	if not item.is_empty():
		var item_faction := UIFactory.faction_name(item).to_upper()
		var item_name := str(item.get("name", "Equipment"))
		if stats_scale >= 3:
			_equipment_tab.text = "▣ ITEM"
			_equipment_tab.tooltip_text = "%s · %s — click to inspect" % [item_faction, item_name]
		else:
			# Faction first so it stays readable even when a long item name clips.
			_equipment_tab.text = "▣  %s · %s  ▴" % [item_faction, item_name]
			_equipment_tab.tooltip_text = ""
		_style_equipment_tab(UIFactory.faction_color(item))
	else:
		_style_equipment_tab(_faction_color)
		_equipment_tab.tooltip_text = ""
		if _equipment_popup != null:
			_equipment_popup.hide()
	queue_redraw()


## Shrink crowded keyword/status rows to the stack width so values never clip.
func _stack_available_width() -> float:
	if size.x < 2.0:
		return 213.0
	var portrait_px := 52.0 if stats_scale >= 3 else 70.0
	return maxf(40.0, size.x - 22.0 - portrait_px - 9.0)


func _fit_power_strip() -> void:
	if _powers_label == null or _status_label == null:
		return
	var base_separation := 3 if stats_scale >= 3 else 4
	var available := _stack_available_width()
	_powers_label.fit_to_width(available, base_separation)
	_status_label.fit_to_width(available, base_separation)


## Attached equipment shows its own faction colour so mixed-faction gear is clear.
func _style_equipment_tab(color: Color) -> void:
	if _equipment_tab == null:
		return
	_equipment_tab.add_theme_stylebox_override("normal", UIFactory.flat_style(color.darkened(0.62), color.lightened(0.08), 6, 2, 6, 2))
	_equipment_tab.add_theme_stylebox_override("hover", UIFactory.flat_style(color.darkened(0.45), Color("#e4d39b"), 6, 2, 6, 2))
	_equipment_tab.add_theme_stylebox_override("pressed", UIFactory.flat_style(color.darkened(0.7), Color("#e4d39b"), 6, 2, 6, 2))


func _show_equipment() -> void:
	if item.is_empty():
		return
	if _equipment_popup != null:
		_equipment_popup.queue_free()
	_equipment_popup = PopupPanel.new()
	_equipment_popup.theme = UIFactory.dark_theme()
	add_child(_equipment_popup)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 10)
	_equipment_popup.add_child(contents)
	var preview := CardView.new()
	preview.custom_minimum_size = Vector2(280, 392)
	preview.size = Vector2(280, 392)
	contents.add_child(preview)
	preview.configure(item, -1, false, true)
	preview.tooltip_text = ""
	preview.card_selected.connect(func(_index: int): _show_card_detail(item))
	preview.inspect_requested.connect(func(_card: Dictionary): _show_card_detail(item))
	var hint := UIFactory.label("Click the card for keyword details.", 16, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	hint.custom_minimum_size.x = 280
	contents.add_child(hint)
	var close := UIFactory.popup_close_button(_equipment_popup.hide)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	contents.add_child(close)
	_equipment_popup.popup_centered()
	close.grab_focus.call_deferred()


func _merged_powers() -> Array:
	return KeywordSymbols.merge_powers(card, item)




func _show_card_detail(card_data: Dictionary) -> void:
	_show_details(card_data, {}, {})


## Open the full card/unit detail popup from the unit panel or the ? button.
func show_detail() -> void:
	if card.is_empty():
		return
	_show_details(card, item, statuses, {"hp": hp, "max_hp": max_hp, "armor": armor})


func _show_details(
	card_data: Dictionary,
	item_data: Dictionary,
	status_data: Dictionary,
	unit_state: Dictionary = {}
) -> void:
	_detail_popup = CardDetailPopup.replace_owned(
		_detail_popup, self, card_data, _on_detail_popup_hidden, item_data, status_data, unit_state)


func _on_detail_popup_hidden(popup: PopupPanel) -> void:
	if is_instance_valid(_detail_popup) and _detail_popup == popup:
		_detail_popup = null
