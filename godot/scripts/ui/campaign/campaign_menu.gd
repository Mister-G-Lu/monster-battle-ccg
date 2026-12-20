extends Control

const BattleTable = preload("res://scripts/ui/common/battle_table.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const CardDetailPopup = preload("res://scripts/ui/cards/card_detail_popup.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const FactionEmblem = preload("res://scripts/ui/common/faction_emblem.gd")
const TitleBackdrop = preload("res://scripts/ui/campaign/title_backdrop.gd")
const TitleAction = preload("res://scripts/ui/campaign/title_action.gd")
const RouteMap = preload("res://scripts/ui/campaign/route_map.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")
const ACTIVE_RUN_PHASES := ["faction", "route", "draft", "remove", "camp", "failed"]
const GOLD := Color("#e5bd75")
const TEXT := Color("#f1ecd9")
const MUTED := Color("#b5baa8")
const POWER_NOTES := {
	"muster": "Muster summons a Beast Whelp on turns 3 and 4.",
	"plunder": "Plunder steals one crystal from turn 2 onward.",
	"bloodlust": "Bloodlust raises enemy attack on turn 4.",
	"overgrowth": "Overgrowth grows up to two Saplings while the enemy has cards left.",
	"hunger": "Hunger damages your creatures from turn 4 onward.",
	"flamewave": "Flame Wave burns your creatures every third turn; the boss enrages below half strength.",
	"warding": "Warding reduces enemy damage taken from strong attacks.",
	"toll": "Umbral Toll drains your front creature from turn 3 and summons Wraithguard below half strength."
}

var body: VBoxContainer
var veil: ColorRect
var title_backdrop: Control
var _detail_popup: PopupPanel = null
var _new_campaign_confirm: ConfirmationDialog = null


func _ready() -> void:
	theme = UIFactory.dark_theme()
	var background := BattleTable.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	title_backdrop = TitleBackdrop.new()
	title_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_backdrop)
	veil = ColorRect.new()
	veil.color = Color("#101c1c", 0.42)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + edge, 100)
	for edge in ["top", "bottom"]:
		margins.add_theme_constant_override("margin_" + edge, 68)
	add_child(margins)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	margins.add_child(body)
	if CampaignSession.return_to_route:
		CampaignSession.return_to_route = false
		_show_route()
	else:
		_show_home()


func _run_phase() -> String:
	var current: String = CampaignSession.phase()
	return current if not current.is_empty() else "route"


func _has_active_run() -> bool:
	return CampaignSession.has_run() and _run_phase() in ACTIVE_RUN_PHASES


func _dismiss_new_campaign_confirm() -> void:
	if _new_campaign_confirm == null or not is_instance_valid(_new_campaign_confirm):
		return
	var confirm := _new_campaign_confirm
	_new_campaign_confirm = null
	confirm.hide()
	confirm.queue_free()


func _navigate_to_phase() -> void:
	_show_route()


func _clear() -> void:
	_dismiss_new_campaign_confirm()
	body.add_theme_constant_override("separation", 18)
	CardDetailPopup.dismiss(_detail_popup)
	_detail_popup = null
	if title_backdrop != null:
		title_backdrop.hide()
		veil.color = Color("#101c1c", 0.42)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()


func _begin_screen(veil_color: Color, separation: int = -1) -> void:
	_clear()
	title_backdrop.show()
	veil.color = veil_color
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	if separation >= 0:
		body.add_theme_constant_override("separation", separation)


func _label(value: String, font_size: int, color: Color, bold := false) -> Label:
	return UIFactory.label(value, font_size, color, bold)


func _center_label(value: String, font_size: int, color: Color, bold := false) -> Label:
	var label := _label(value, font_size, color, bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _show_home() -> void:
	_begin_screen(Color(0.02, 0.05, 0.05, 0.08))
	var intro := VBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_theme_constant_override("separation", 12)
	body.add_child(intro)
	intro.add_child(_label("◆   MONSTER BATTLE CCG", 19, GOLD, true))
	var title := _label("THE SHADOW\nROAD", 94, Color("#f0d79c"), true)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	var display_font := SystemFont.new()
	display_font.font_names = PackedStringArray(["Georgia", "Cambria", "Liberation Serif"])
	display_font.font_weight = 700
	title.add_theme_font_override("font", display_font)
	title.add_theme_constant_override("line_spacing", -15)
	title.add_theme_color_override("font_shadow_color", Color(0.02, 0.06, 0.06, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 5)
	intro.add_child(title)
	var subtitle := _label("A monster card campaign through the wilds", 24, MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
	intro.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size.y = 16
	intro.add_child(gap)
	var first: Button
	if _has_active_run():
		first = _title_action("Continue campaign", _show_route, true)
		intro.add_child(first)
	var new_button := _title_action("New campaign", _new_campaign, first == null)
	intro.add_child(new_button)
	intro.add_child(_title_action("Training battle", _training, false))
	intro.add_child(_title_action("Settings", _open_settings, false))
	if first == null:
		first = new_button
	_focus_if_inside_tree.call_deferred(first)
	if not CampaignSession.save_error.is_empty():
		body.add_child(_label(CampaignSession.save_error, 16, Color("#e37d62")))


func _focus_if_inside_tree(button: Control) -> void:
	if is_instance_valid(button) and button.is_inside_tree():
		button.grab_focus()


func _title_action(caption: String, action: Callable, primary: bool) -> Button:
	var button := TitleAction.new()
	button.caption = caption
	button.primary = primary
	button.custom_minimum_size = Vector2(380, 64)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(func():
		Sfx.play(self, "select", -4.0)
		action.call())
	return button


func _new_campaign() -> void:
	if not _has_active_run():
		_start_run()
		return
	if _new_campaign_confirm != null and is_instance_valid(_new_campaign_confirm):
		_new_campaign_confirm.popup_centered()
		return
	var confirm := ConfirmationDialog.new()
	confirm.theme = UIFactory.dark_theme()
	confirm.title = "Start a new campaign?"
	confirm.dialog_text = "This replaces your saved run and its run log."
	confirm.confirmed.connect(_start_run)
	confirm.visibility_changed.connect(func():
		if not confirm.visible:
			if _new_campaign_confirm == confirm:
				_new_campaign_confirm = null
			confirm.queue_free())
	_new_campaign_confirm = confirm
	add_child(confirm)
	confirm.popup_centered()


func _start_run() -> void:
	CampaignSession.new_run()
	_show_route()


func _training() -> void:
	CampaignSession.battle_active = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _open_settings() -> void:
	PlaybackSettings.open_dialog(self)


func _show_route() -> void:
	if not CampaignSession.has_run():
		_show_home()
		return
	var phase := _run_phase()
	match phase:
		"faction":
			_show_faction_pick()
			return
		"draft":
			_show_draft()
			return
		"remove":
			_show_remove()
			return
		"camp":
			_show_camp()
			return
		"failed", "complete":
			_show_run_end(phase)
			return
		"route":
			_show_route_map()
			return
		_:
			_show_home()
			return


func _show_run_end(phase: String) -> void:
	_begin_screen(Color("#101c1c", 0.70))
	body.add_child(_label("RUN COMPLETE" if phase == "complete" else "RUN ENDED", 18, GOLD, true))
	body.add_child(_label("The Shadow Road" if phase == "complete" else "The road claims your warband", 52, TEXT, true))
	body.add_child(_label(
		"Every encounter is cleared." if phase == "complete" else "Try the encounter again, or return to the main menu.",
		20, MUTED))
	var end_actions := HBoxContainer.new()
	end_actions.add_theme_constant_override("separation", 16)
	body.add_child(end_actions)
	if phase == "failed":
		end_actions.add_child(_title_action("Retry encounter", _retry, true))
		end_actions.add_child(_title_action("Main menu", _show_home, false))
	else:
		end_actions.add_child(_title_action("Main menu", _show_home, true))


func _show_route_map() -> void:
	_begin_screen(Color("#101c1c", 0.70))
	var act: Dictionary = CampaignSession.current_act()
	var current: Dictionary = CampaignSession.current_node()
	var all_nodes := CampaignSession.nodes()
	var deck_sizes: Dictionary = CampaignSession.deck_pile_sizes()
	var node_index := CampaignSession.node_index()
	body.add_child(_label("CAMPAIGN  /  ROUTE  /  STEP %d OF %d" % [node_index + 1, all_nodes.size()], 18, GOLD, true))
	body.add_child(_label(str(act.get("name", "The Shadow Road")), 48, TEXT, true))
	body.add_child(_label(str(act.get("sub", "")), 22, MUTED))
	var cleared: Array = []
	for i in range(mini(node_index, all_nodes.size())):
		cleared.append(str(all_nodes[i].get("id", "")))
	var map := RouteMap.new()
	map.configure(act.get("nodes", []), str(current.get("id", "")), cleared)
	map.enter_requested.connect(_launch)
	body.add_child(map)
	body.add_child(_label("%s  ·  %s" % [str(current.get("type", "skirmish")).to_upper(), str(current.get("enemyName", ""))], 18, GOLD))
	body.add_child(_label(str(current.get("desc", "")), 20, TEXT))
	var power: Dictionary = current.get("power", {})
	if not power.is_empty():
		body.add_child(_label(str(POWER_NOTES.get(str(power.get("id", "")), "")), 18, GOLD))
	# Random pool encounters are fixed for the save; show the exact roster so
	# the player can plan around it before entering.
	var enemy_preview: Dictionary = CampaignSession.enemy_preview()
	var enemy_monsters := str(enemy_preview.get("creatures", ""))
	if not enemy_monsters.is_empty():
		var creatures_label := _label("ENEMY CREATURES  ·  " + enemy_monsters, 15, MUTED)
		creatures_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(creatures_label)
	var enemy_items := str(enemy_preview.get("items", ""))
	if not enemy_items.is_empty():
		var items_label := _label("ENEMY ITEMS  ·  " + enemy_items, 15, MUTED)
		items_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(items_label)
	var faction_name := str(CampaignSession.faction_info(CampaignSession.faction_id()).get("name", ""))
	var warband := (faction_name + " warband") if not faction_name.is_empty() else "Warband"
	var roster_text := "%s  ·  %d creatures  ·  %d items" % [
		warband, int(deck_sizes.get("monsters", 0)), int(deck_sizes.get("items", 0)),
	]
	var roster := _label(roster_text, 16, MUTED)
	# Keep the long label out of the button row: autowrap would squeeze it to one letter per line.
	roster.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.add_child(roster)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	body.add_child(actions)
	actions.add_child(_title_action("Enter encounter", _launch, true))
	actions.add_child(_title_action("Main menu", _show_home, false))

func _retry() -> void:
	if _run_phase() == "failed":
		CampaignSession.retry_current()
	_navigate_to_phase()


func _launch() -> void:
	if _run_phase() != "route" or CampaignSession.current_node().is_empty():
		_navigate_to_phase()
		return
	CampaignSession.battle_active = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _show_camp() -> void:
	_begin_screen(Color("#101c1c", 0.84), 12)
	body.add_child(_center_label("INTERLUDE  /  CAMP", 18, GOLD, true))
	var act: Dictionary = CampaignSession.current_act()
	var act_name := str(act.get("name", "the road ahead"))
	body.add_child(_center_label("Make camp before %s" % act_name, 42, TEXT, true))
	body.add_child(_center_label("Choose one camp reward. It lasts for the rest of this run.", 18, MUTED))
	var crystals := CampaignSession.starting_crystal_bonus()
	body.add_child(_center_label(
		"CURRENT CAMP BOON  ·  Start every battle with +%d crystal%s" % [crystals, "" if crystals == 1 else "s"],
		16, GOLD))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	row.add_child(_camp_choice("Rest", "Remove up to two cards from your warband.", "Rest & remove 2 cards", "rest"))
	row.add_child(_camp_choice("Recruit", "Take one extra recruit from any faction.", "Recruit a bonus card", "recruit"))
	row.add_child(_camp_choice("Crystal", "Start every later battle with +1 crystal.", "Take crystal boon", "crystal"))
	var menu := _title_action("Main menu", _show_home, false)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(menu)


func _camp_choice(title: String, description: String, caption: String, option: String) -> PanelContainer:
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
	box.add_child(_center_label(title.to_upper(), 24, GOLD, true))
	var text := _center_label(description, 17, TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(0, 52)
	box.add_child(text)
	var button := _title_action(caption, _choose_camp.bind(option), false)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(button)
	return panel


func _choose_camp(option: String) -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.choose_camp_option(option)
	_navigate_to_phase()


func _show_faction_pick() -> void:
	_begin_screen(Color("#101c1c", 0.84), 14)
	body.add_child(_center_label("CAMPAIGN  /  CHOOSE YOUR FACTION", 18, GOLD, true))
	body.add_child(_center_label("Pick your starting deck", 42, TEXT, true))
	body.add_child(_center_label("Every faction follows its own rules. Choose the identity you want to play.", 19, MUTED))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	for info in CampaignSession.factions:
		_add_faction_card(row, info)
	body.add_child(_center_label("Each choice starts with a full 10-creature, 7-item faction deck.", 16, MUTED))
	var back := _title_action("Main menu", _show_home, false)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(back)


func _add_faction_card(row: HBoxContainer, info: Dictionary) -> void:
	var fid := str(info.get("id", ""))
	var color := Color(UIFactory.FACTION_COLORS.get(fid, "#9aa7bd"))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(258, 0)
	panel.add_theme_stylebox_override("panel", UIFactory.flat_style(color.darkened(0.8).lerp(Color("#152120"), 0.5), color.darkened(0.15), 16, 2, 14, 14))
	panel.set_meta("faction_id", fid)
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
	box.add_child(_center_label(str(info.get("name", "")).to_upper(), 26, color.lightened(0.22), true))
	box.add_child(_center_label(str(info.get("tagline", "")), 15, GOLD))
	var identity := _center_label(str(info.get("identity", "")), 14, TEXT)
	identity.custom_minimum_size = Vector2(0, 98)
	identity.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	box.add_child(identity)
	var keywords: Array = info.get("keywords", [])
	var keyword_label := _center_label("  ·  ".join(keywords), 13, color.lightened(0.28), true)
	box.add_child(keyword_label)
	var starter: Dictionary = info.get("starter", {})
	box.add_child(_center_label("%d creatures  ·  %d items" % [starter.get("monsters", []).size(), starter.get("items", []).size()], 13, MUTED))
	var button := Button.new()
	button.text = "Choose %s" % str(info.get("name", ""))
	button.custom_minimum_size = Vector2(0, 44)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("choose_faction", fid)
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(color.darkened(0.52), color.darkened(0.05), 10, 2, 10, 6))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(color.darkened(0.36), color.lightened(0.2), 10, 2, 10, 6))
	button.add_theme_stylebox_override("pressed", UIFactory.flat_style(color.darkened(0.62), color, 10, 2, 10, 6))
	button.add_theme_color_override("font_color", Color("#fff6e2"))
	button.pressed.connect(_choose_faction.bind(fid))
	box.add_child(button)


func _choose_faction(id: String) -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.choose_faction(id)
	_navigate_to_phase()


func _add_draft_card(row: HBoxContainer, card: Dictionary, action: Callable, index: int) -> void:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(280, 382)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holder)
	var view := CardView.new()
	view.size = Vector2(250, 350)
	view.position = Vector2(15, 16)
	view.pivot_offset = view.size * 0.5
	var angle := deg_to_rad(float(index - 1) * 4.0)
	view.rotation = angle
	holder.add_child(view)
	var data := card.duplicate(true)
	data["uid"] = str(card.get("id", "card"))
	view.configure(data, -1, false, true)
	view.pressed.connect(func():
		Sfx.play(self, "select", -4.0)
		action.call())
	view.inspect_requested.connect(_show_card_detail)
	view.mouse_entered.connect(_draft_hover.bind(view, angle, true))
	view.mouse_exited.connect(_draft_hover.bind(view, angle, false))


func _show_card_detail(card: Dictionary) -> void:
	_detail_popup = CardDetailPopup.replace(_detail_popup, self, card)


func _draft_hover(view: Control, angle: float, entering: bool) -> void:
	var tween := view.create_tween().set_parallel(true)
	tween.tween_property(view, "rotation", 0.0 if entering else angle, 0.15)
	tween.tween_property(view, "scale", Vector2.ONE * (1.06 if entering else 1.0), 0.15)


func _draft_header_text(next_node: Dictionary, act: Dictionary) -> String:
	var header := "NEXT ENCOUNTER  ·  %s" % str(next_node.get("name", ""))
	var act_name := str(act.get("name", ""))
	if not act_name.is_empty():
		header += "  ·  %s" % act_name
	var preview: Dictionary = CampaignSession.enemy_preview()
	var creatures := str(preview.get("creatures", ""))
	var enemy_items := str(preview.get("items", ""))
	if not creatures.is_empty():
		header += "  ·  Enemy: %s" % creatures
	if not enemy_items.is_empty():
		header += "  ·  Items: %s" % enemy_items
	return header


func _offers_have_neutral(offers: Array) -> bool:
	for raw_id in offers:
		var card: Dictionary = CampaignSession.cards.get(str(raw_id), {})
		if "all" in card.get("kind_list", []):
			return true
	return false


func _show_draft() -> void:
	_begin_screen(Color("#101c1c", 0.84), 12)
	var from_camp := CampaignSession.draft_source() == "camp"
	body.add_child(_center_label("CAMP  /  BONUS RECRUIT" if from_camp else "VICTORY  /  RECRUIT", 18, GOLD, true))
	var next_node: Dictionary = CampaignSession.current_node()
	var act: Dictionary = CampaignSession.current_act()
	if not next_node.is_empty():
		body.add_child(_center_label(_draft_header_text(next_node, act), 14, GOLD, true))
	var selected := CampaignSession.draft_faction()
	var info: Dictionary = CampaignSession.faction_info(selected)
	if info.is_empty():
		body.add_child(_center_label("Choose a faction to recruit from", 40, TEXT, true))
		body.add_child(_center_label("Each faction offers its own three cards. Every fifth draft, neutral gear takes the third slot.", 18, MUTED))
	else:
		var color := Color(UIFactory.FACTION_COLORS.get(selected, "#9aa7bd"))
		body.add_child(_center_label("%s  ·  %s" % [str(info.get("name", "")).to_upper(), str(info.get("tagline", ""))], 36, color.lightened(0.22), true))
		body.add_child(_center_label(str(info.get("identity", "")), 16, MUTED))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	body.add_child(tabs)
	for faction_info in CampaignSession.factions:
		_add_faction_tab(tabs, faction_info, selected)
	if info.is_empty():
		body.add_child(_center_label("Pick a faction crest above to see its 3 cards.", 17, GOLD))
	else:
		var offers: Array = CampaignSession.current_draft_offers()
		var valid_offers: Array = []
		for raw_id in offers:
			var card_id := str(raw_id)
			if CampaignSession.cards.has(card_id):
				valid_offers.append(card_id)
		if valid_offers.is_empty():
			body.add_child(_center_label("No cards left to offer from this faction. Use the skip button to remove a card instead.", 18, GOLD))
		else:
			if _offers_have_neutral(valid_offers):
				body.add_child(_center_label("NEUTRAL GEAR AVAILABLE", 15, GOLD, true))
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 20)
			body.add_child(row)
			for raw_id in valid_offers:
				var card_id := str(raw_id)
				var card: Dictionary = CampaignSession.cards[card_id]
				_add_draft_card(row, card, _recruit.bind(card_id), row.get_child_count())
			body.add_child(_center_label("Right-click a card to see keyword details", 15, MUTED))
	var skip := _title_action("Back to camp" if from_camp else "Skip & remove a card", _skip_recruit, false)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(skip)


func _show_remove() -> void:
	_begin_screen(Color("#101c1c", 0.84), 12)
	var from_camp := CampaignSession.remove_source() == "camp"
	var rest_left := CampaignSession.camp_rest_remaining() if from_camp else 0
	var rest_touched := from_camp and CampaignSession.camp_rest_touched()
	body.add_child(_center_label("CAMP  /  REST" if from_camp else "SKIPPED RECRUIT  /  DECK THINNING", 18, GOLD, true))
	if from_camp:
		var rest_heading := "Remove one card from your warband" if rest_left <= 1 else "Remove %d cards from your warband" % rest_left
		body.add_child(_center_label(rest_heading, 38, TEXT, true))
	else:
		body.add_child(_center_label("Remove one card from your warband", 38, TEXT, true))
	var blurb := "Skipping the recruit lets you cut one card from your deck."
	if from_camp:
		blurb = "Rest by the fire: cut %s from your deck." % ("one more card" if rest_left <= 1 else "two cards")
	body.add_child(_center_label(blurb, 17, MUTED))
	var ids: Array = CampaignSession.deck_card_ids()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1320, 356)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	var shown := 0
	for index in range(ids.size()):
		var id := str(ids[index])
		var card: Dictionary = CampaignSession.cards.get(id, {})
		if card.is_empty():
			continue
		_add_remove_card(grid, id, card, index)
		shown += 1
	if shown == 0:
		grid.visible = false
		body.add_child(_center_label("No cards left to remove.", 18, GOLD))
	else:
		body.add_child(_center_label("Click a card to remove it  ·  Right-click to inspect keywords", 15, MUTED))
	var keep_caption := "Back to camp"
	if rest_touched:
		keep_caption = "Finish rest"
	elif not from_camp:
		keep_caption = "Keep warband"
	var keep := _title_action(keep_caption, _cancel_remove, false)
	keep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(keep)


func _add_remove_card(grid: GridContainer, id: String, card: Dictionary, index: int) -> void:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(250, 350)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_child(holder)
	var view := CardView.new()
	view.size = Vector2(250, 350)
	view.position = Vector2.ZERO
	holder.add_child(view)
	var data := card.duplicate(true)
	data["uid"] = "%s_remove_%d" % [id, index]
	view.configure(data, -1, false, true)
	view.pressed.connect(func():
		Sfx.play(self, "select", -4.0)
		_remove_card(id))
	view.inspect_requested.connect(_show_card_detail)


func _add_faction_tab(row: HBoxContainer, info: Dictionary, selected: String) -> void:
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
	button.pressed.connect(_choose_draft_faction.bind(fid))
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


func _choose_draft_faction(id: String) -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.choose_draft_faction(id)
	_navigate_to_phase()


func _skip_recruit() -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.skip_recruit()
	_navigate_to_phase()


func _remove_card(id: String) -> void:
	CampaignSession.remove_card(id)
	_navigate_to_phase()


func _cancel_remove() -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.cancel_remove()
	_navigate_to_phase()


func _recruit(id: String) -> void:
	CampaignSession.choose_recruit(id)
	_navigate_to_phase()
