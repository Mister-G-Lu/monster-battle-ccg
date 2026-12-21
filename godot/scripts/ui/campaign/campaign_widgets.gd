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
const SCOUT_CARD_SCALE := 0.85


static func label(value: String, font_size: int, color: Color, bold := false) -> Label:
	return UIFactory.label(value, font_size, color, bold)


static func center_label(value: String, font_size: int, color: Color, bold := false) -> Label:
	var label := label(value, font_size, color, bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func title_action(host: Control, caption: String, action: Callable, primary: bool) -> Button:
	var button := TitleAction.new()
	button.caption = caption
	button.primary = primary
	button.custom_minimum_size = Vector2(380, 64)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(func():
		Sfx.play(host, "select", -4.0)
		action.call())
	return button


static func faction_tab(row: HBoxContainer, info: Dictionary, selected: String, on_choose: Callable) -> void:
	var fid := str(info.get("id", ""))
	var color := Color(UIFactory.FACTION_COLORS.get(fid, "#9aa7bd"))
	var is_selected := fid == selected
	var button := Button.new()
	button.custom_minimum_size = Vector2(178, 74)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "%s · %s" % [str(info.get("name", "")), str(info.get("tagline", ""))]
	button.set_meta("faction_tab", fid)
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(color.darkened(0.62 if is_selected else 0.82), color if is_selected else color.darkened(0.35), 12, 3 if is_selected else 1, 8, 4))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(color.darkened(0.52), color.lightened(0.15), 12, 2, 8, 4))
	button.add_theme_stylebox_override("pressed", UIFactory.flat_style(color.darkened(0.68), color, 12, 3, 8, 4))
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
	var label := UIFactory.label(str(info.get("name", "")).to_upper(), 13, color.lightened(0.24) if is_selected else Color("#d8d6c4"), true, HORIZONTAL_ALIGNMENT_CENTER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)


static func faction_card(
	row: HBoxContainer, info: Dictionary, on_choose: Callable, partner_note: String = "", partner_tip: String = "", compact: bool = false
) -> void:
	var fid := str(info.get("id", ""))
	var color := Color(UIFactory.FACTION_COLORS.get(fid, "#9aa7bd"))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(258, 0)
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
	box.add_child(center_label(str(info.get("tagline", "")), 15, GOLD))
	if compact:
		var short_identity := center_label(str(info.get("short_identity", info.get("identity", ""))), 14, TEXT)
		short_identity.custom_minimum_size = Vector2(0, 40)
		short_identity.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		box.add_child(short_identity)
	else:
		var identity := center_label(str(info.get("identity", "")), 14, TEXT)
		identity.custom_minimum_size = Vector2(0, 98)
		identity.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		box.add_child(identity)
		var keywords: Array = info.get("keywords", [])
		var keyword_label := center_label("  ·  ".join(keywords), 13, color.lightened(0.28), true)
		box.add_child(keyword_label)
		if partner_note.is_empty():
			var starter: Dictionary = info.get("starter", {})
			box.add_child(center_label("%d creatures  ·  %d items" % [starter.get("monsters", []).size(), starter.get("items", []).size()], 13, MUTED))
		else:
			box.add_child(center_label(partner_note, 13, GOLD))
	var button := Button.new()
	button.text = "Choose %s" % str(info.get("name", ""))
	button.custom_minimum_size = Vector2(0, 44)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("choose_faction", fid)
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(color.darkened(0.52), color.darkened(0.05), 10, 2, 10, 6))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(color.darkened(0.36), color.lightened(0.2), 10, 2, 10, 6))
	button.add_theme_stylebox_override("pressed", UIFactory.flat_style(color.darkened(0.62), color, 10, 2, 10, 6))
	button.add_theme_color_override("font_color", Color("#fff6e2"))
	button.pressed.connect(on_choose.bind(fid))
	box.add_child(button)


static func faction_picker_card(row: HBoxContainer, info: Dictionary, on_choose: Callable) -> void:
	faction_card(row, info, on_choose, "", "", true)


static func camp_choice(
	host: Control, title: String, description: String, caption: String, option: String, on_choose: Callable
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 238)
	panel.add_theme_stylebox_override(
		"panel",
		UIFactory.flat_style(Color("#162522"), Color("#b99b62"), 16, 2, 18, 16))
	panel.set_meta("camp_option", option)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(center_label(title.to_upper(), 24, GOLD, true))
	var text := center_label(description, 17, TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(0, 52)
	box.add_child(text)
	var button := title_action(host, caption, on_choose.bind(option), false)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(button)
	return panel


## Read-only view of the battle deck for the reward, route and camp screens.
## Clicking or right-clicking a card opens its detail popup through on_inspect.
static func deck_view_panel(on_inspect: Callable) -> VBoxContainer:
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 8)
	panel.add_child(center_label("WARBAND  /  CURRENT DECK", 15, GOLD, true))
	var sizes: Dictionary = CampaignSession.deck_pile_sizes()
	var ids: Array = CampaignSession.deck_card_ids()
	panel.add_child(center_label("DECK  %d creatures  ·  %d items  ·  %d cards" % [
		int(sizes.get("monsters", 0)), int(sizes.get("items", 0)), ids.size(),
	], 15, TEXT, true))
	if ids.is_empty():
		panel.add_child(center_label("Your deck is empty.", 16, GOLD))
		return panel
	panel.add_child(center_label("Click a card for keyword details and lore.", 13, MUTED))
	var on_card_press := func(card_id: String) -> void:
		var card: Dictionary = CampaignSession.cards.get(card_id, {})
		if not card.is_empty():
			on_inspect.call(card)
	card_scroll_grid(panel, ids, CampaignSession.cards, "deck_view", 365.0, on_card_press, on_inspect)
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
	view.pressed.connect(func(): on_inspect.call(data))
	view.inspect_requested.connect(on_inspect)


static func scout_header_button(on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = "SCOUT ENEMY"
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(0, 22)
	button.add_theme_font_size_override("font_size", 12)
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
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = min_size
	button.set_meta(meta_key, meta_value)
	var fill := Color("#31463b") if selected else Color("#182621")
	var edge := GOLD if selected else Color("#5b6d60")
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(fill, edge, 10, 2 if selected else 1, 12, 4))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(Color("#3e5648"), GOLD, 10, 2, 12, 4))
	button.add_theme_stylebox_override("pressed", UIFactory.flat_style(Color("#13201b"), GOLD, 10, 2, 12, 4))
	button.add_theme_color_override("font_color", Color("#fff3d6") if selected else Color("#d4d9c7"))
	button.add_theme_font_size_override("font_size", 15)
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
	dimmed := false
) -> CardView:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(250, 350)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_child(holder)
	var view := CardView.new()
	view.size = Vector2(250, 350)
	holder.add_child(view)
	var data := card.duplicate(true)
	data["uid"] = uid
	view.configure(data, -1, false, true)
	view.set_dimmed(dimmed)
	view.pressed.connect(on_press)
	view.inspect_requested.connect(on_inspect)
	return view


static func card_scroll_grid(
	parent: Control, ids: Array, cards: Dictionary, uid_prefix: String, height: float,
	on_press: Callable, on_inspect: Callable, dimmed_ids: Array = []
) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1320, height)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	for index in range(ids.size()):
		var id := str(ids[index])
		var card: Dictionary = cards.get(id, {})
		if card.is_empty():
			continue
		card_tile(
			grid, card, "%s_%d" % [uid_prefix, index], on_press.bind(id), on_inspect,
			dimmed_ids.has(id))
	return grid


static func draft_hover(view: Control, angle: float, entering: bool) -> void:
	var tween := view.create_tween().set_parallel(true)
	tween.tween_property(view, "rotation", 0.0 if entering else angle, 0.15)
	tween.tween_property(view, "scale", Vector2.ONE * (1.06 if entering else 1.0), 0.15)
