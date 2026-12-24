extends RefCounted

## Shared code-built widgets for the campaign screens. Screens pass intent
## Callables (menu action methods) instead of reaching into engine/session
## rules, and all campaign styling/labels stay in one place.

const CardView = preload("res://scripts/ui/cards/card_view.gd")
const FactionEmblem = preload("res://scripts/ui/common/faction_emblem.gd")
const TitleAction = preload("res://scripts/ui/campaign/title_action.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")

const GOLD := Color("#e5bd75")
const TEXT := Color("#f1ecd9")
const MUTED := Color("#b5baa8")
const SCOUT_CARD_SIZE := Vector2(200, 280)
const SCOUT_CARD_SCALE := 1.0
const GRID_COLUMNS := 5
const GRID_GAP := 10.0
const GRID_MIN_WIDTH := 980.0
const GRID_MAX_WIDTH := 1360.0
const GRID_CARD_ASPECT := 1.4
const DRAFT_HOVER_SCALE := 1.24


static func label(value: String, font_size: int, color: Color, bold := false) -> Label:
	return UIFactory.label(value, font_size, color, bold)


static func center_label(value: String, font_size: int, color: Color, bold := false) -> Label:
	var label := label(value, font_size, color, bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## Logical viewport width after UI scale. Falls back to the 1600px design width.
static func viewport_logical_width(host: Node) -> float:
	if host != null and host.is_inside_tree():
		return host.get_viewport().get_visible_rect().size.x
	return 1600.0


## Page margins shrink with the logical viewport so larger UI scales keep room.
static func page_side_margin(logical_width: float) -> int:
	return clampi(int((logical_width - 1180.0) * 0.5), 24, 100)


static func page_top_margin(logical_height: float) -> int:
	return clampi(int(logical_height - 832.0), 24, 68)


## Inner content width inside the page side margins, with a small gutter.
static func page_span_width(host: Node) -> float:
	var logical_width := viewport_logical_width(host)
	return logical_width - 2.0 * float(page_side_margin(logical_width)) - 16.0


static func title_action(host: Control, caption: String, action: Callable, primary: bool) -> Button:
	var button := TitleAction.new()
	button.caption = caption
	button.primary = primary
	button.custom_minimum_size = Vector2(380, 64)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.set_meta("focus_key", "action:" + caption)
	button.pressed.connect(func():
		Sfx.play(host, "select", -4.0)
		action.call())
	if primary:
		button.set_meta("nav_primary", true)
	return button


static func faction_tab(row: HBoxContainer, info: Dictionary, selected: String, on_choose: Callable) -> void:
	var fid := str(info.get("id", ""))
	var color := Color(UIFactory.FACTION_COLORS.get(fid, "#9aa7bd"))
	var is_selected := fid == selected
	var button := Button.new()
	button.custom_minimum_size = Vector2(178, 74)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "%s · %s" % [str(info.get("name", "")), str(info.get("tagline", ""))]
	button.set_meta("faction_tab", fid)
	button.set_meta("focus_key", "faction_tab:" + fid)
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(color.darkened(0.62 if is_selected else 0.82), color if is_selected else color.darkened(0.35), 12, 3 if is_selected else 1, 8, 4))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(color.darkened(0.52), color.lightened(0.15), 12, 2, 8, 4))
	button.add_theme_stylebox_override("pressed", UIFactory.flat_style(color.darkened(0.68), color, 12, 3, 8, 4))
	button.add_theme_stylebox_override("focus", UIFactory.focus_style(12, 3, color.lightened(0.3)))
	button.pressed.connect(on_choose.bind(fid))
	row.add_child(button)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	button.add_child(box)
	var emblem := FactionEmblem.new()
	emblem.configure(fid)
	emblem.custom_minimum_size = Vector2(36, 36)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(emblem)
	var label := UIFactory.label(str(info.get("name", "")).to_upper(), 15, color.lightened(0.24) if is_selected else Color("#d8d6c4"), true, HORIZONTAL_ALIGNMENT_CENTER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)


static func faction_card(
	row: HBoxContainer, info: Dictionary, on_choose: Callable, partner_note: String = "", partner_tip: String = "", compact: bool = false
) -> void:
	var fid := str(info.get("id", ""))
	var color := Color(UIFactory.FACTION_COLORS.get(fid, "#9aa7bd"))
	var panel := PanelContainer.new()
	var logical_width := viewport_logical_width(row)
	var span := logical_width - 2.0 * float(page_side_margin(logical_width))
	panel.custom_minimum_size = Vector2(clampf((span - 4.0 * 14.0 - 8.0) / 5.0, 212.0, 258.0), 0)
	panel.add_theme_stylebox_override("panel", UIFactory.flat_style(color.darkened(0.8).lerp(Color("#152120"), 0.5), color.darkened(0.15), 16, 2, 14, 14))
	panel.set_meta("faction_id", fid)
	var tip := "%s · %s" % [str(info.get("name", "")), str(info.get("tagline", ""))]
	if not partner_tip.is_empty():
		tip += "\n" + partner_tip
	panel.tooltip_text = tip
	row.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var emblem := FactionEmblem.new()
	emblem.configure(fid)
	emblem.custom_minimum_size = Vector2(84, 84)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(emblem)
	box.add_child(center_label(str(info.get("name", "")).to_upper(), 26, color.lightened(0.22), true))
	box.add_child(center_label(str(info.get("tagline", "")), 16, GOLD))
	if compact:
		var short_identity := center_label(str(info.get("short_identity", info.get("identity", ""))), 16, TEXT)
		short_identity.custom_minimum_size = Vector2(0, 40)
		short_identity.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		box.add_child(short_identity)
	else:
		var identity := center_label(str(info.get("identity", "")), 16, TEXT)
		identity.custom_minimum_size = Vector2(0, 98)
		identity.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		box.add_child(identity)
		var keywords: Array = info.get("keywords", [])
		var keyword_label := center_label("  ·  ".join(keywords), 15, color.lightened(0.28), true)
		box.add_child(keyword_label)
		if partner_note.is_empty():
			var starter: Dictionary = info.get("starter", {})
			box.add_child(center_label("%d creatures  ·  %d items" % [starter.get("monsters", []).size(), starter.get("items", []).size()], 15, MUTED))
		else:
			box.add_child(center_label(partner_note, 15, GOLD))
	var button := Button.new()
	button.text = "Choose %s" % str(info.get("name", ""))
	button.custom_minimum_size = Vector2(0, 44)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("choose_faction", fid)
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(color.darkened(0.52), color.darkened(0.05), 10, 2, 10, 6))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(color.darkened(0.36), color.lightened(0.2), 10, 2, 10, 6))
	button.add_theme_stylebox_override("pressed", UIFactory.flat_style(color.darkened(0.62), color, 10, 2, 10, 6))
	button.add_theme_stylebox_override("focus", UIFactory.focus_style(10, 2, color.lightened(0.45)))
	button.add_theme_color_override("font_color", Color("#fff6e2"))
	button.add_theme_color_override("font_focus_color", Color("#fff6e2"))
	button.pressed.connect(on_choose.bind(fid))
	box.add_child(button)


static func faction_picker_card(row: HBoxContainer, info: Dictionary, on_choose: Callable) -> void:
	faction_card(row, info, on_choose, "", "", true)


# dup-ok: camp reward choice card reuses the faction card vertical label/action layout
static func camp_choice(
	host: Control, title: String, description: String, caption: String, option: String, on_choose: Callable
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 178)
	panel.add_theme_stylebox_override(
		"panel",
		UIFactory.flat_style(Color("#162522"), Color("#b99b62"), 16, 2, 16, 12))
	panel.set_meta("camp_option", option)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(center_label(title.to_upper(), 22, GOLD, true))
	var text := center_label(description, 16, TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(0, 42)
	box.add_child(text)
	var button := title_action(host, caption, on_choose.bind(option), false)
	button.custom_minimum_size = Vector2(300, 48)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(button)
	return panel


## Read-only view of the battle deck for the reward, route and camp screens.
## Clicking or right-clicking a card opens its detail popup through on_inspect.
static func deck_view_panel(on_inspect: Callable) -> VBoxContainer:
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 8)
	panel.add_child(center_label("WARBAND  /  CURRENT DECK", 16, GOLD, true))
	var sizes: Dictionary = CampaignSession.deck_pile_sizes()
	var ids: Array = CampaignSession.deck_card_ids()
	panel.add_child(center_label("DECK  %d creatures  ·  %d items  ·  %d cards" % [
		int(sizes.get("monsters", 0)), int(sizes.get("items", 0)), ids.size(),
	], 16, TEXT, true))
	if ids.is_empty():
		panel.add_child(center_label("Your deck is empty.", 16, GOLD))
		return panel
	panel.add_child(center_label("Click a card for keyword details and lore.", 16, MUTED))
	var on_card_press := func(card_id: String) -> void:
		var card: Dictionary = CampaignSession.card_for_display(card_id)
		if not card.is_empty():
			on_inspect.call(card)
	card_scroll_grid(panel, ids, CampaignSession.cards, "deck_view", on_card_press, on_inspect, [], CampaignSession.upgraded_card_ids())
	return panel


static func available_scout_cards(scout: Dictionary) -> Array:
	var cards = scout.get("cards", [])
	return cards.duplicate() if cards is Array else []


static func scout_panel(caption_size: int, hint_text: String, hint_size: int, on_inspect: Callable) -> VBoxContainer:
	var scout: Dictionary = CampaignSession.enemy_preview()
	var cards: Array = available_scout_cards(scout)
	if cards.is_empty():
		return null
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 8)
	panel.add_child(center_label(scout_caption(scout), caption_size, GOLD, true))
	panel.add_child(scout_row(cards, on_inspect))
	panel.add_child(center_label(hint_text, hint_size, MUTED))
	return panel


static func scout_caption(scout: Dictionary) -> String:
	var total := int(scout.get("creature_total", 0)) + int(scout.get("item_total", 0))
	return "ENEMY SCOUT  ·  %d OF %d CARDS" % [(scout.get("cards", []) as Array).size(), total]


static func scout_row(scout_cards: Array, on_inspect: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	for card in scout_cards:
		if card is Dictionary:
			_add_scout_card(row, card, on_inspect)
	return row


static func _add_scout_card(row: HBoxContainer, card: Dictionary, on_inspect: Callable) -> void:
	var holder := Control.new()
	holder.custom_minimum_size = SCOUT_CARD_SIZE * SCOUT_CARD_SCALE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holder)
	var view := CardView.new()
	view.size = SCOUT_CARD_SIZE
	view.scale = Vector2(SCOUT_CARD_SCALE, SCOUT_CARD_SCALE)
	holder.add_child(view)
	var data := card.duplicate(true)
	data["uid"] = "scout_" + str(card.get("id", "card"))
	view.configure(data, -1, false, true)
	view.enable_keyboard_focus()
	view.pressed.connect(func(): on_inspect.call(data))
	view.inspect_requested.connect(on_inspect)


static func scout_header_button(on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = "SCOUT ENEMY"
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_stylebox_override("focus", UIFactory.focus_style(8, 2))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(0, 28)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", GOLD)
	button.add_theme_color_override("font_hover_color", Color("#fff3d6"))
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(Color("#1b2c27"), Color("#708373"), 8, 1, 10, 2))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(Color("#2c443c"), GOLD, 8, 1, 10, 2))
	button.add_theme_stylebox_override("pressed", UIFactory.flat_style(Color("#14211d"), GOLD, 8, 1, 10, 2))
	button.set_meta("enemy_scout", true)
	button.pressed.connect(on_pressed)
	return button


static func pill_tab(
	row: HBoxContainer, caption: String, selected: bool, meta_key: String, meta_value: String,
	on_press: Callable, min_size: Vector2 = Vector2(160, 36)
) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = min_size
	button.set_meta(meta_key, meta_value)
	button.set_meta("focus_key", "%s:%s" % [meta_key, meta_value])
	var fill := Color("#31463b") if selected else Color("#182621")
	var edge := GOLD if selected else Color("#5b6d60")
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(fill, edge, 10, 2 if selected else 1, 12, 4))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(Color("#3e5648"), GOLD, 10, 2, 12, 4))
	button.add_theme_stylebox_override("pressed", UIFactory.flat_style(Color("#13201b"), GOLD, 10, 2, 12, 4))
	button.add_theme_stylebox_override("disabled", UIFactory.flat_style(Color("#24322f"), Color("#5f7064"), 10, 1, 12, 4))
	button.add_theme_stylebox_override("focus", UIFactory.focus_style(10, 2))
	button.add_theme_color_override("font_color", Color("#fff3d6") if selected else Color("#d4d9c7"))
	button.add_theme_color_override("font_disabled_color", Color("#d5dccd"))
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(on_press)
	row.add_child(button)
	return button


static func tab_row(parent: Control, separation: int = 10) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


static func hide_empty_card_grid(grid: GridContainer) -> void:
	var scroll := grid.get_parent()
	if scroll is Control:
		(scroll as Control).visible = false


static func card_tile(
	grid: GridContainer, card: Dictionary, uid: String, on_press: Callable, on_inspect: Callable,
	dimmed := false, tile_size: Vector2 = Vector2(250, 350)
) -> CardView:
	var holder := Control.new()
	holder.custom_minimum_size = tile_size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_child(holder)
	var view := CardView.new()
	view.size = tile_size
	holder.add_child(view)
	var data := card.duplicate(true)
	data["uid"] = uid
	view.configure(data, -1, false, true)
	view.set_dimmed(dimmed)
	view.enable_keyboard_focus()
	view.pressed.connect(on_press)
	view.inspect_requested.connect(on_inspect)
	return view


static func card_scroll_grid(
	parent: Control, ids: Array, cards: Dictionary, uid_prefix: String,
	on_press: Callable, on_inspect: Callable, dimmed_ids: Array = [], upgraded_ids: Array = []
) -> GridContainer:
	var span := page_span_width(parent)
	var grid_width := clampf(span, GRID_MIN_WIDTH, GRID_MAX_WIDTH)
	var tile_width := floorf((grid_width - float(GRID_COLUMNS - 1) * GRID_GAP) / float(GRID_COLUMNS))
	var tile_size := Vector2(tile_width, floorf(tile_width * GRID_CARD_ASPECT))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(
		tile_size.x * float(GRID_COLUMNS) + GRID_GAP * float(GRID_COLUMNS - 1),
		tile_size.y + 8.0
	)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.add_theme_constant_override("h_separation", int(GRID_GAP))
	grid.add_theme_constant_override("v_separation", int(GRID_GAP))
	scroll.add_child(grid)
	var first_card: CardView = null
	for index in range(ids.size()):
		var id := str(ids[index])
		var card: Dictionary = cards.get(id, {})
		if card.is_empty():
			continue
		if upgraded_ids.has(id) and CampaignSession.cards.has(id):
			card = CampaignSession.card_for_display(id)
		var tile := card_tile(
			grid, card, "%s_%d" % [uid_prefix, index], on_press.bind(id), on_inspect,
			dimmed_ids.has(id), tile_size)
		if first_card == null:
			first_card = tile
			first_card.set_meta("nav_default", true)
	return grid


static func draft_hover(view: Control, angle: float, entering: bool) -> void:
	view.z_index = 5 if entering else 0
	var tween := view.create_tween().set_parallel(true)
	tween.tween_property(view, "rotation", 0.0 if entering else angle, 0.15)
	tween.tween_property(view, "scale", Vector2.ONE * (DRAFT_HOVER_SCALE if entering else 1.0), 0.15)
