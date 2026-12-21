extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the faction-picker screen into the campaign menu body.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color("#101c1c", 0.84), 2)
	if CampaignSession.awaiting_second_faction():
		_build_second_faction(body)
		return
	_build_first_faction(body)


func _faction_row(body: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	return row


func _build_first_faction(body: VBoxContainer) -> void:
	var mode := CampaignSession.opening_mode()
	var heading := "CAMPAIGN  /  PICK YOUR FIRST FACTION"
	var title := "Pick your first faction"
	var subtitle := "Choose the faction that leads your deck. Next, pick a second faction to mix in %d partner cards." % CampaignSession.DUO_SECONDARY_CARDS
	if mode == CampaignSession.OPENING_PACK:
		heading = "CAMPAIGN  /  CHOOSE YOUR PACK FACTION"
		title = "Pick your pack faction"
		subtitle = "Every faction pack is included. Choose the faction that gets the bigger pack."
	body.add_child(CampaignWidgets.center_label(heading, 18, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.center_label(title, 42, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.center_label(subtitle, 19, CampaignWidgets.MUTED))
	var mode_row := HBoxContainer.new()
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_row.add_theme_constant_override("separation", 10)
	body.add_child(mode_row)
	CampaignWidgets.pill_tab(mode_row, "Starter deck", mode == CampaignSession.OPENING_STARTER, "opening_mode", CampaignSession.OPENING_STARTER, menu._set_opening_mode.bind(CampaignSession.OPENING_STARTER), Vector2(190, 36))
	CampaignWidgets.pill_tab(mode_row, "Pack draft", mode == CampaignSession.OPENING_PACK, "opening_mode", CampaignSession.OPENING_PACK, menu._set_opening_mode.bind(CampaignSession.OPENING_PACK), Vector2(190, 36))
	_add_run_options(body)
	var row := _faction_row(body)
	for info in CampaignSession.factions:
		CampaignWidgets.faction_card(row, info, menu._choose_faction)
	var footnote := ""
	var cross_text := ""
	if mode == CampaignSession.OPENING_PACK:
		footnote = "Each choice opens %d faction packs. Build a %d-creature, %d-item deck from the cards. Edit up to %d creatures and %d items later." % [
			CampaignSession.factions.size(), CampaignSession.BUILD_DECK_MONSTERS, CampaignSession.BUILD_DECK_ITEMS,
			CampaignSession.MAX_DECK_MONSTERS, CampaignSession.MAX_DECK_ITEMS,
		]
		cross_text = "MIXED DECK BONUS  ·  Packs already mix all five factions. Keep %d cards from another faction in your battle deck for +%d starting crystal each battle." % [
			CampaignSession.MIXED_DECK_MIN_CARDS, CampaignSession.MIXED_DECK_CRYSTAL_BONUS,
		]
	else:
		var primary_cards := CampaignSession.STARTER_MONSTERS + CampaignSession.STARTER_ITEMS - CampaignSession.DUO_SECONDARY_CARDS - CampaignSession.STARTER_SHARED_ITEMS
		footnote = "Starter deck: %d creatures and %d items = %d first-faction cards + %d partner cards + %d shared items. Recruits can grow it to %d creatures and %d items." % [
			CampaignSession.STARTER_MONSTERS, CampaignSession.STARTER_ITEMS, primary_cards,
			CampaignSession.DUO_SECONDARY_CARDS, CampaignSession.STARTER_SHARED_ITEMS,
			CampaignSession.STARTER_MAX_MONSTERS, CampaignSession.STARTER_MAX_ITEMS,
		]
		cross_text = "TWO-FACTION STARTER  ·  Pick your second faction next to mix %d cards from its starter into your deck. Every reward draft still offers all five factions." % CampaignSession.DUO_SECONDARY_CARDS
	body.add_child(CampaignWidgets.center_label(footnote, 16, CampaignWidgets.MUTED))
	body.add_child(CampaignWidgets.center_label(cross_text, 14, CampaignWidgets.GOLD))
	var back := CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(back)


func _build_second_faction(body: VBoxContainer) -> void:
	var primary := CampaignSession.faction_id()
	var primary_name := str(CampaignSession.faction_info(primary).get("name", primary))
	body.add_child(CampaignWidgets.center_label("CAMPAIGN  /  PICK YOUR SECOND FACTION", 18, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.center_label("Pick your second faction", 42, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.center_label(
		"First faction: %s. Choose a partner to mix %d cards from its starter into your deck." % [
			primary_name, CampaignSession.DUO_SECONDARY_CARDS,
		], 19, CampaignWidgets.MUTED))
	var row := _faction_row(body)
	var partner_note := "Adds %d creatures  ·  %d items" % [
		CampaignSession.DUO_SECONDARY_MONSTERS, CampaignSession.DUO_SECONDARY_ITEMS,
	]
	for info in CampaignSession.factions:
		var fid := str(info.get("id", ""))
		if fid == primary:
			continue
		CampaignWidgets.faction_card(row, info, menu._choose_second_faction, partner_note, _partner_tooltip(fid))
	var footnote := "Your starter swaps out %d %s creatures and %d %s items for the partner's %d creatures and %d items. The %d shared items stay." % [
		CampaignSession.DUO_SECONDARY_MONSTERS, primary_name,
		CampaignSession.DUO_SECONDARY_ITEMS, primary_name,
		CampaignSession.DUO_SECONDARY_MONSTERS, CampaignSession.DUO_SECONDARY_ITEMS,
		CampaignSession.STARTER_SHARED_ITEMS,
	]
	body.add_child(CampaignWidgets.center_label(footnote, 16, CampaignWidgets.MUTED))
	var cross_text := "MIXED DECK BONUS  ·  Your %d partner cards turn on the bonus: +%d starting crystal each battle. Every reward draft still offers all five factions." % [
		CampaignSession.DUO_SECONDARY_CARDS, CampaignSession.MIXED_DECK_CRYSTAL_BONUS,
	]
	body.add_child(CampaignWidgets.center_label(cross_text, 14, CampaignWidgets.GOLD))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	body.add_child(actions)
	actions.add_child(CampaignWidgets.title_action(menu, "Change first faction", menu._clear_primary_faction, false))
	actions.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false))


func _partner_tooltip(fid: String) -> String:
	var partner_cards := CampaignSession.duo_partner_cards(fid)
	var names: Array = []
	for raw_id in (partner_cards.get("monsters", []) as Array) + (partner_cards.get("items", []) as Array):
		var card: Dictionary = CampaignSession.cards.get(str(raw_id), {})
		names.append(str(card.get("name", raw_id)))
	if names.is_empty():
		return ""
	return "Partner cards: " + ", ".join(PackedStringArray(names))


func _add_run_options(body: VBoxContainer) -> void:
	var tier := CampaignSession.selected_tier()
	var unlocked := CampaignSession.unlocked_tier()
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 8)
	body.add_child(controls)
	var difficulty_label := CampaignWidgets.label("DIFFICULTY", 14, CampaignWidgets.GOLD, true)
	difficulty_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	controls.add_child(difficulty_label)
	var previous := CampaignWidgets.pill_tab(controls, "◀", false, "tier_step", "-1", menu._step_tier.bind(-1), Vector2(36, 32))
	previous.disabled = tier <= 0
	previous.tooltip_text = "Previous difficulty tier"
	var tier_label := CampaignWidgets.center_label(CampaignSession.tier_title(tier), 16, CampaignWidgets.TEXT, true)
	tier_label.custom_minimum_size.x = 215
	controls.add_child(tier_label)
	var next := CampaignWidgets.pill_tab(controls, "▶", false, "tier_step", "1", menu._step_tier.bind(1), Vector2(36, 32))
	next.disabled = tier >= mini(unlocked, CampaignSession.tier_count())
	next.tooltip_text = "Next difficulty tier (clear the current tier to unlock)"
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 16
	controls.add_child(spacer)
	var help_label := CampaignWidgets.label("HELP", 14, CampaignWidgets.GOLD, true)
	help_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	controls.add_child(help_label)
	var crystal := CampaignWidgets.pill_tab(controls, "Crystal +1", CampaignSession.help_option_enabled(CampaignSession.HELP_OPTION_CRYSTAL), "help_option", CampaignSession.HELP_OPTION_CRYSTAL, menu._toggle_help.bind(CampaignSession.HELP_OPTION_CRYSTAL), Vector2(132, 32))
	crystal.tooltip_text = "Optional help: start every battle with 1 more crystal. No permanent stats."
	CampaignWidgets.pill_tab(controls, "Camp Rest +1", CampaignSession.help_option_enabled(CampaignSession.HELP_OPTION_REST), "help_option", CampaignSession.HELP_OPTION_REST, menu._toggle_help.bind(CampaignSession.HELP_OPTION_REST), Vector2(142, 32)).tooltip_text = "Optional help: each camp Rest removes 1 more card. No permanent stats."
	var summary := CampaignSession.tier_description(tier)
	if tier == unlocked and tier < CampaignSession.tier_count():
		var current_name := "Standard" if tier == 0 else "Tier %d" % tier
		summary += "  Clear %s to unlock Tier %d." % [current_name, tier + 1]
	var summary_label := CampaignWidgets.center_label(summary, 14, CampaignWidgets.MUTED)
	summary_label.custom_minimum_size.x = 1000
	body.add_child(summary_label)
