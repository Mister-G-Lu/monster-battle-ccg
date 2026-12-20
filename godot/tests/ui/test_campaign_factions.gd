extends GutTest

## Faction picker UI, code-drawn crests, and faction starter data.

const CampaignMenu = preload("res://scripts/ui/campaign/campaign_menu.gd")
const FactionEmblem = preload("res://scripts/ui/common/faction_emblem.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleContent = preload("res://scripts/core/battle_content.gd")
const Fixture = preload("res://tests/support/support.gd")
const CampaignFixture = preload("res://tests/support/campaign_support.gd")
const TEST_SAVE := "user://campaign_faction_menu_test.json"
const TEST_LOG := "user://campaign_faction_menu_test_log.json"

var _saved_campaign: Dictionary = {}


func before_each() -> void:
	_saved_campaign = CampaignFixture.begin_case(TEST_SAVE, TEST_LOG)
	CampaignSession.save_error = ""
	CampaignSession.run = {}


func after_each() -> void:
	CampaignFixture.end_case(_saved_campaign, TEST_SAVE, TEST_LOG)
	UIFactory._dark_theme = null


func _has_label(node: Node, fragment: String) -> bool:
	if node is Label and (node as Label).text.contains(fragment):
		return true
	for child in node.get_children():
		if _has_label(child, fragment):
			return true
	return false


func _find_label(node: Node, fragment: String) -> Label:
	if node is Label and (node as Label).text.contains(fragment):
		return node
	for child in node.get_children():
		var found := _find_label(child, fragment)
		if found != null:
			return found
	return null


func _find_meta(node: Node, key: String, out: Array) -> void:
	if node.has_meta(key):
		out.append(node)
	for child in node.get_children():
		_find_meta(child, key, out)


func _find_emblems(node: Node, out: Array) -> void:
	if node.get_script() == FactionEmblem:
		out.append(node)
	for child in node.get_children():
		_find_emblems(child, out)


func _has_caption(node: Node, caption: String) -> bool:
	return _find_caption(node, caption) != null


func _find_caption(node: Node, caption: String) -> Button:
	if node is Button and str(node.get("caption")) == caption:
		return node
	for child in node.get_children():
		var found := _find_caption(child, caption)
		if found != null:
			return found
	return null


func _find_accept_dialog(node: Node) -> AcceptDialog:
	if node is AcceptDialog and node.title == "Settings":
		return node
	for child in node.get_children():
		var found := _find_accept_dialog(child)
		if found != null:
			return found
	return null


func _find_card_views(node: Node, out: Array) -> void:
	if node is CardView:
		out.append(node)
	for child in node.get_children():
		_find_card_views(child, out)


func _tabs_by_id(root: Node) -> Dictionary:
	var tabs: Array = []
	_find_meta(root, "faction_tab", tabs)
	var result := {}
	for tab in tabs:
		result[str(tab.get_meta("faction_tab"))] = tab
	return result


func test_faction_emblem_draws_every_faction_and_skips_tiny_sizes() -> void:
	var emblem = FactionEmblem.new()
	add_child(emblem)
	emblem.size = Vector2(72, 72)
	var last := 0
	for fid in ["war", "fortune", "balance", "nature", "chaos", "unknown"]:
		emblem.configure(fid)
		emblem.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		assert_gt(emblem.draw_count, last, "emblem should draw for %s" % fid)
		last = emblem.draw_count
	emblem.size = Vector2(4, 4)
	var before: int = emblem.draw_count
	emblem._draw()
	assert_eq(emblem.draw_count, before, "tiny emblem skips drawing")
	assert_eq(emblem.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	remove_child(emblem)
	emblem.free()


func test_factions_have_identity_and_complete_starter_decks() -> void:
	var expected_ids := ["war", "fortune", "balance", "nature", "chaos"]
	assert_eq(CampaignSession.factions.size(), expected_ids.size())
	for i in range(expected_ids.size()):
		var fid: String = str(expected_ids[i])
		var info: Dictionary = CampaignSession.faction_info(fid)
		assert_eq(str(info.get("id", "")), fid)
		assert_false(str(info.get("name", "")).is_empty())
		assert_false(str(info.get("tagline", "")).is_empty())
		assert_gt(str(info.get("identity", "")).length(), 40, "%s needs a real identity explanation" % fid)
		assert_gte((info.get("keywords", []) as Array).size(), 3)
		var starter: Dictionary = info.get("starter", {})
		var monsters: Array = starter.get("monsters", [])
		var items: Array = starter.get("items", [])
		assert_eq(monsters.size(), 10, "%s starter needs 10 monsters" % fid)
		assert_eq(items.size(), 7, "%s starter needs 7 items" % fid)
		var seen := {}
		for raw_id in monsters:
			var id := str(raw_id)
			assert_true(CampaignSession.cards.has(id), "%s monster %s missing" % [fid, id])
			var card: Dictionary = CampaignSession.cards[id]
			assert_eq(str(card.get("pool", "")), "player")
			assert_eq(str(card.get("type", "")), "monster")
			assert_true(fid in card.get("kind_list", []))
			seen[id] = true
		assert_eq(seen.size(), monsters.size(), "%s starter should not repeat cards" % fid)
		for raw_id in items:
			var id := str(raw_id)
			assert_true(CampaignSession.cards.has(id), "%s item %s missing" % [fid, id])
			var card: Dictionary = CampaignSession.cards[id]
			assert_eq(str(card.get("pool", "")), "player")
			assert_true(str(card.get("type", "")) != "monster")
			var kinds: Array = card.get("kind_list", [])
			assert_true(fid in kinds or "all" in kinds)
			seen[id] = true
		assert_eq(seen.size(), monsters.size() + items.size())
	# Faction order drives the picker and draft tabs.
	for i in range(expected_ids.size()):
		assert_eq(str(CampaignSession.factions[i].get("id", "")), expected_ids[i])


func test_every_faction_starter_starts_a_valid_battle() -> void:
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(loaded.ok)
	for info in CampaignSession.factions:
		var fid := str(info.get("id", ""))
		CampaignSession.run = {}
		CampaignSession.new_run()
		CampaignSession.choose_faction(fid)
		var enc: Dictionary = CampaignSession.encounter(loaded.setup)
		var errors: Array = BattleContent.validate_content(loaded.cards, enc)
		assert_true(errors.is_empty(), "%s starter must validate: %s" % [fid, str(errors)])
		var engine = BattleEngine.new(loaded.cards, enc, 1234)
		engine.start()
		assert_false(engine.is_over, "%s starter should start a live battle" % fid)
		assert_eq(engine.own.get_monster_total(), 10, "%s starter should hold all 10 creatures" % fid)
		assert_eq(engine.own.get_item_total(), 7, "%s starter should hold all 7 items" % fid)
		assert_not_null(engine.own.get_hand_card(0), "%s opening hand should fill" % fid)


func test_faction_picker_shows_logos_identities_and_starts_chosen_deck() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	# Starting a new campaign opens the faction choice instead of a card draft.
	menu._start_run()
	assert_eq(str(CampaignSession.run.get("phase", "")), "faction")
	assert_true(FileAccess.file_exists(TEST_SAVE))
	assert_true(_has_label(menu.body, "Pick your starting deck"))
	assert_true(_has_label(menu.body, "CAMPAIGN  /  CHOOSE YOUR FACTION"))
	for fid in ["war", "fortune", "balance", "nature", "chaos"]:
		var info: Dictionary = CampaignSession.faction_info(fid)
		assert_true(_has_label(menu.body, str(info.get("name", "")).to_upper()))
		assert_true(_has_label(menu.body, str(info.get("tagline", ""))))
		assert_true(_has_label(menu.body, str(info.get("identity", ""))))
		assert_true(_has_label(menu.body, str(info.get("keywords", [])[0])))
	var emblems: Array = []
	_find_emblems(menu.body, emblems)
	assert_eq(emblems.size(), 5, "each faction card displays a drawn crest")
	var cards: Array = []
	_find_meta(menu.body, "faction_id", cards)
	assert_eq(cards.size(), 5)
	var buttons: Array = []
	_find_meta(menu.body, "choose_faction", buttons)
	assert_eq(buttons.size(), 5)
	var war_button: Button = null
	for raw in buttons:
		if str(raw.get_meta("choose_faction")) == "war":
			war_button = raw
	assert_not_null(war_button)
	# Unknown ids do not leave the picker.
	menu._choose_faction("not_a_faction")
	assert_eq(str(CampaignSession.run.get("phase", "")), "faction")
	# Pressing the War button starts the War starter deck and opens the route.
	war_button.pressed.emit()
	assert_eq(str(CampaignSession.run.get("phase", "")), "route")
	assert_eq(str(CampaignSession.run.get("faction", "")), "war")
	assert_eq(CampaignSession.run.deck.monsters.size(), 10)
	assert_eq(CampaignSession.run.deck.items.size(), 7)
	assert_true(_has_label(menu.body, "War warband"))
	assert_true(_has_label(menu.body, "Whispering Woods"))
	var preview: Dictionary = CampaignSession.encounter({})
	var preview_deck: Dictionary = preview.get("enemy_deck", {})
	assert_gt(preview_deck.get("monsters", []).size(), 0)
	assert_gt(preview_deck.get("items", []).size(), 0)
	var lead_id := str(preview_deck.monsters[0])
	var lead_name := str(CampaignSession.cards[lead_id].get("name", ""))
	assert_true(_has_label(menu.body, "ENEMY CREATURES"), "route screen scouts enemy creatures")
	assert_true(_has_label(menu.body, lead_name))
	assert_true(_has_label(menu.body, "ENEMY ITEMS"), "route screen scouts enemy items")
	# The home screen offers Continue while a faction choice is pending.
	CampaignSession.run["phase"] = "faction"
	menu._show_home()
	assert_true(_has_caption(menu.body, "Continue campaign"))
	# New campaign asks for confirmation while a run exists.
	menu._new_campaign()
	var dialog: ConfirmationDialog = null
	for child in menu.get_children():
		if child is ConfirmationDialog:
			dialog = child
	assert_not_null(dialog)
	if dialog != null:
		menu.remove_child(dialog)
		dialog.free()
	# Camp and failed phases also ask before replacing the run and log.
	for pending_phase in ["camp", "failed"]:
		CampaignSession.run["phase"] = pending_phase
		menu._show_home()
		assert_true(_has_caption(menu.body, "Continue campaign"))
		menu._new_campaign()
		var confirm: ConfirmationDialog = null
		for child in menu.get_children():
			if child is ConfirmationDialog and not child.is_queued_for_deletion():
				confirm = child
		assert_not_null(confirm)
		if confirm != null:
			menu.remove_child(confirm)
			confirm.free()
	remove_child(menu)
	menu.free()


func test_draft_screen_marks_a_shared_neutral_item_offer() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("nature")
	CampaignSession.finish_battle(true)
	CampaignSession.run["node"] = 3
	CampaignSession.choose_draft_faction("nature")
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	assert_true(_has_label(menu.body, "NEUTRAL GEAR AVAILABLE"), "neutral cadence offer is called out")
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign menu setup and assertions
func test_draft_screen_previews_faction_offers_then_recruits_or_skips() -> void:
	CampaignSession.run = {}
	CampaignSession.new_run()
	CampaignSession.choose_faction("nature")
	CampaignSession.finish_battle(true)
	assert_eq(str(CampaignSession.run.phase), "draft")
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	assert_true(_has_label(menu.body, "Choose a faction to recruit from"))
	assert_true(_has_label(menu.body, "Pick a faction crest above to see its 3 cards."))
	var views: Array = []
	_find_card_views(menu.body, views)
	assert_true(views.is_empty(), "no cards before choosing a faction")
	var tabs := _tabs_by_id(menu.body)
	assert_eq(tabs.size(), 5)
	var emblems: Array = []
	_find_emblems(menu.body, emblems)
	assert_eq(emblems.size(), 5, "reward tabs carry faction crests")
	# Unknown ids do not grant offers.
	menu._choose_draft_faction("not_a_faction")
	assert_eq(str(CampaignSession.run.phase), "draft")
	assert_true(CampaignSession.run.draft.is_empty())
	var header := _find_label(menu.body, "NEXT ENCOUNTER")
	assert_not_null(header, "recruit screen shows the next encounter")
	if header != null:
		assert_true(header.text.contains("Wolf Den"), "header names the next encounter")
		assert_true(header.text.contains("Act I"))
		assert_true(header.text.contains("Enemy:"), "draft header scouts the next enemy creatures")
		assert_true(header.text.contains("Items:"), "draft header scouts the next enemy items")
		assert_false(header.text.contains("NATURE"), "draft header must not imply a single faction")
	# Pressing the Chaos tab shows its three faction cards and identity.
	tabs["chaos"].pressed.emit()
	assert_eq(str(CampaignSession.run.draft_faction), "chaos")
	assert_eq(CampaignSession.run.draft.size(), 3)
	views.clear()
	_find_card_views(menu.body, views)
	assert_eq(views.size(), 3)
	assert_true(_has_label(menu.body, "CHAOS  ·  Break their rules."))
	assert_true(_has_label(menu.body, str(CampaignSession.faction_info("chaos").get("identity", ""))))
	for raw_id in CampaignSession.run.draft:
		var chaos_kinds: Array = CampaignSession.cards[str(raw_id)].get("kind_list", [])
		assert_true("chaos" in chaos_kinds or "all" in chaos_kinds)
	var selected_tabs := _tabs_by_id(menu.body)
	var selected_style := selected_tabs["chaos"].get_theme_stylebox("normal") as StyleBoxFlat
	var idle_style := selected_tabs["war"].get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(selected_style.border_width_left, 3)
	assert_eq(idle_style.border_width_left, 1)
	# Switching tabs swaps all three offers to the selected faction.
	selected_tabs["fortune"].pressed.emit()
	assert_eq(str(CampaignSession.run.draft_faction), "fortune")
	assert_eq(CampaignSession.run.draft.size(), 3)
	for raw_id in CampaignSession.run.draft:
		var fortune_kinds: Array = CampaignSession.cards[str(raw_id)].get("kind_list", [])
		assert_true("fortune" in fortune_kinds or "all" in fortune_kinds)
	views.clear()
	_find_card_views(menu.body, views)
	assert_eq(views.size(), 3)
	# Pressing a card recruits it and returns to the route.
	var pick_id := str(CampaignSession.run.draft[0])
	var pick_view: CardView = null
	for raw_view in views:
		if str(raw_view._data.get("id", "")) == pick_id:
			pick_view = raw_view
	assert_not_null(pick_view)
	var before_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	pick_view.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_true(CampaignSession.run.draft.is_empty())
	assert_eq(str(CampaignSession.run.get("draft_faction", "")), "")
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), before_size + 1)
	assert_true(_has_label(menu.body, "Nature warband"))
	# Skip opens the deck-thinning step instead of adding a card.
	CampaignSession.finish_battle(true)
	menu._show_draft()
	assert_true(_has_label(menu.body, "NEXT ENCOUNTER"))
	var skipped_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	var skip := _find_caption(menu.body, "Skip & remove a card")
	assert_not_null(skip)
	skip.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "remove")
	assert_true(_has_label(menu.body, "Remove one card from your warband"))
	views.clear()
	_find_card_views(menu.body, views)
	assert_eq(views.size(), skipped_size, "deck thinning shows every deck card")
	menu._remove_card("not_in_deck")
	assert_eq(str(CampaignSession.run.phase), "remove")
	views[0].pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), skipped_size - 1)
	assert_true(_has_label(menu.body, "Nature warband"))
	# Keeping the warband cancels the thinning step without changing the deck.
	CampaignSession.finish_battle(true)
	menu._show_draft()
	var keep_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	var skip_again := _find_caption(menu.body, "Skip & remove a card")
	assert_not_null(skip_again)
	skip_again.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "remove")
	var keep := _find_caption(menu.body, "Keep warband")
	assert_not_null(keep)
	keep.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), keep_size)
	# A faction with no legal offers explains the skip option instead of an empty row.
	CampaignSession.run["phase"] = "draft"
	CampaignSession.run["draft_faction"] = "war"
	CampaignSession.run["draft"] = []
	menu._show_draft()
	assert_true(_has_label(menu.body, "No cards left to offer from this faction"))
	views.clear()
	_find_card_views(menu.body, views)
	assert_true(views.is_empty())
	remove_child(menu)
	menu.free()


func test_camp_screen_offers_three_boons_and_opens_reward_flows() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("nature")
	CampaignSession.run["node"] = 5
	CampaignSession.run["phase"] = "camp"
	var menu = CampaignMenu.new()
	add_child(menu)
	menu._show_camp()
	assert_true(_has_label(menu.body, "INTERLUDE  /  CAMP"))
	assert_true(_has_label(menu.body, "Make camp before"))
	assert_true(_has_label(menu.body, "CURRENT CAMP BOON"))
	var panels: Array = []
	_find_meta(menu.body, "camp_option", panels)
	assert_eq(panels.size(), 3)
	assert_true(_has_caption(menu.body, "Rest & remove 2 cards"))
	assert_true(_has_caption(menu.body, "Recruit a bonus card"))
	assert_true(_has_caption(menu.body, "Take crystal boon"))
	var crystal := _find_caption(menu.body, "Take crystal boon")
	crystal.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_eq(int(CampaignSession.run.boons.start_crystals), 1)
	assert_true(_has_label(menu.body, "Act II"))
	# Recruit camp draft opens with a back action that returns to camp.
	CampaignSession.run["phase"] = "camp"
	menu._show_route()
	var recruit := _find_caption(menu.body, "Recruit a bonus card")
	recruit.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "draft")
	assert_true(_has_label(menu.body, "CAMP  /  BONUS RECRUIT"))
	var back := _find_caption(menu.body, "Back to camp")
	assert_not_null(back)
	back.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "camp")
	assert_true(_has_label(menu.body, "INTERLUDE  /  CAMP"))
	# Rest camp removal can back out, then finishes after removing two cards.
	var rest := _find_caption(menu.body, "Rest & remove 2 cards")
	rest.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "remove")
	assert_true(_has_label(menu.body, "CAMP  /  REST"))
	assert_true(_has_label(menu.body, "Remove 2 cards from your warband"))
	var keep := _find_caption(menu.body, "Back to camp")
	assert_not_null(keep)
	keep.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "camp")
	rest = _find_caption(menu.body, "Rest & remove 2 cards")
	rest.pressed.emit()
	var views: Array = []
	_find_card_views(menu.body, views)
	assert_gt(views.size(), 0)
	var rest_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	views[0].pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "remove")
	assert_true(_has_label(menu.body, "Remove one card from your warband"))
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), rest_size - 1)
	views.clear()
	_find_card_views(menu.body, views)
	assert_gt(views.size(), 0)
	views[0].pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), rest_size - 2)
	# Removing one card turns the back action into Finish rest (no second boon).
	CampaignSession.run["phase"] = "camp"
	menu._show_route()
	var rest_partial := _find_caption(menu.body, "Rest & remove 2 cards")
	rest_partial.pressed.emit()
	views.clear()
	_find_card_views(menu.body, views)
	assert_gt(views.size(), 0)
	var partial_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	views[0].pressed.emit()
	var finish := _find_caption(menu.body, "Finish rest")
	assert_not_null(finish)
	finish.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), partial_size - 1)
	# Recruit camp draft picks a card and returns to the route.
	CampaignSession.run["phase"] = "camp"
	menu._show_route()
	var recruit_again := _find_caption(menu.body, "Recruit a bonus card")
	recruit_again.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "draft")
	var tabs := _tabs_by_id(menu.body)
	tabs["war"].pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "draft")
	views.clear()
	_find_card_views(menu.body, views)
	assert_gt(views.size(), 0)
	var pick_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	views[0].pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), pick_size + 1)
	remove_child(menu)
	menu.free()


func test_menu_startup_and_unknown_state_edges() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.return_to_route = true
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	assert_false(CampaignSession.return_to_route, "startup consumes return_to_route")
	assert_true(_has_label(menu.body, "CAMPAIGN  /  ROUTE"))
	# Save errors appear on the home screen.
	CampaignSession.save_error = "Disk is full."
	menu._show_home()
	assert_true(_has_label(menu.body, "Disk is full."))
	CampaignSession.save_error = ""
	# Unknown phases and an empty run fall back to the home screen.
	CampaignSession.run["phase"] = "mystery"
	menu._show_route()
	assert_true(_has_caption(menu.body, "New campaign"))
	CampaignSession.run = {}
	menu._show_route()
	assert_true(_has_caption(menu.body, "New campaign"))
	remove_child(menu)
	menu.free()


func test_menu_guards_reject_invalid_actions_and_launch_states() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	# Launch and retry cannot leave camp.
	CampaignSession.run["node"] = 5
	CampaignSession.run["phase"] = "camp"
	menu._show_route()
	assert_true(_has_label(menu.body, "INTERLUDE  /  CAMP"))
	menu._launch()
	assert_false(CampaignSession.battle_active)
	assert_eq(str(CampaignSession.run.phase), "camp")
	menu._retry()
	assert_eq(str(CampaignSession.run.phase), "camp")
	menu._choose_camp("bogus")
	assert_eq(str(CampaignSession.run.phase), "camp")
	assert_true(_has_label(menu.body, "INTERLUDE  /  CAMP"))
	# Invalid choices keep the draft screen and phase.
	CampaignSession.run["node"] = 0
	CampaignSession.finish_battle(true)
	assert_eq(str(CampaignSession.run.phase), "draft")
	menu._show_route()
	assert_true(_has_label(menu.body, "VICTORY  /  RECRUIT"))
	menu._choose_faction("bogus")
	menu._choose_draft_faction("bogus")
	menu._recruit("bogus")
	menu._remove_card("bogus")
	menu._choose_camp("bogus")
	assert_eq(str(CampaignSession.run.phase), "draft")
	assert_true(_has_label(menu.body, "VICTORY  /  RECRUIT"))
	menu._skip_recruit()
	assert_eq(str(CampaignSession.run.phase), "remove")
	menu._remove_card("bogus")
	assert_eq(str(CampaignSession.run.phase), "remove")
	menu._cancel_remove()
	assert_eq(str(CampaignSession.run.phase), "route")
	# Retry works from the failed screen.
	CampaignSession.finish_battle(false)
	assert_eq(str(CampaignSession.run.phase), "failed")
	menu._show_route()
	assert_true(_has_label(menu.body, "RUN ENDED"))
	menu._retry()
	assert_eq(str(CampaignSession.run.phase), "route")
	# A route with no current node cannot launch a battle.
	CampaignSession.run["node"] = 999
	CampaignSession.run["phase"] = "route"
	menu._show_route()
	menu._launch()
	assert_false(CampaignSession.battle_active)
	assert_eq(str(CampaignSession.run.phase), "route")
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign menu setup and assertions
func test_new_campaign_confirm_reuses_dialog_and_cancel_keeps_run() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_home()
	menu._new_campaign()
	menu._new_campaign()
	var dialogs: Array = []
	for child in menu.get_children():
		if child is ConfirmationDialog and not child.is_queued_for_deletion():
			dialogs.append(child)
	assert_eq(dialogs.size(), 1, "a second request reuses the open prompt")
	var confirm: ConfirmationDialog = dialogs[0]
	assert_true(confirm.visible)
	assert_true(confirm.dialog_text.contains("run log"))
	confirm.hide()
	await get_tree().process_frame
	assert_eq(str(CampaignSession.run.get("faction", "")), "war")
	assert_eq(str(CampaignSession.run.get("phase", "")), "route")
	menu._new_campaign()
	var next_confirm: ConfirmationDialog = null
	for child in menu.get_children():
		if child is ConfirmationDialog and not child.is_queued_for_deletion():
			next_confirm = child
	assert_not_null(next_confirm)
	if next_confirm != null:
		next_confirm.confirmed.emit()
	assert_eq(str(CampaignSession.run.get("phase", "")), "faction")
	assert_true(_has_label(menu.body, "Pick your starting deck"))
	await get_tree().process_frame
	var leftover := 0
	for child in menu.get_children():
		if child is ConfirmationDialog and not child.is_queued_for_deletion():
			leftover += 1
	assert_eq(leftover, 0, "confirm cleans up its dialog")
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign menu setup and assertions
func test_menu_draft_preview_and_empty_offer_edges() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.finish_battle(true)
	CampaignSession.run["node"] = 999
	CampaignSession.run["draft_faction"] = "war"
	CampaignSession.run["draft"] = []
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	assert_true(_has_label(menu.body, "VICTORY  /  RECRUIT"))
	assert_false(_has_label(menu.body, "NEXT ENCOUNTER"))
	assert_true(_has_label(menu.body, "No cards left to offer"))
	# Unknown card ids are ignored as empty offers.
	CampaignSession.run["node"] = 1
	CampaignSession.run["draft"] = ["not_a_real_card"]
	menu._show_draft()
	assert_true(_has_label(menu.body, "No cards left to offer"))
	var views: Array = []
	_find_card_views(menu.body, views)
	assert_true(views.is_empty())
	# An empty deck still shows the removal back action.
	CampaignSession.run["phase"] = "remove"
	CampaignSession.run["remove_source"] = "victory"
	CampaignSession.run["deck"] = {"monsters": [], "items": []}
	menu._show_route()
	assert_true(_has_label(menu.body, "No cards left to remove."))
	assert_true(_has_caption(menu.body, "Keep warband"))
	menu._remove_card("bogus")
	assert_eq(str(CampaignSession.run.phase), "remove")
	menu._cancel_remove()
	assert_eq(str(CampaignSession.run.phase), "route")
	# Camp rest with an empty deck can still go back to camp.
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["node"] = 5
	CampaignSession.run["phase"] = "remove"
	CampaignSession.run["remove_source"] = "camp"
	CampaignSession.run["camp_rest_left"] = 1
	CampaignSession.run["deck"] = {"monsters": [], "items": []}
	menu._show_route()
	assert_true(_has_label(menu.body, "CAMP  /  REST"))
	assert_true(_has_caption(menu.body, "Back to camp"))
	menu._cancel_remove()
	assert_eq(str(CampaignSession.run.phase), "camp")
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign menu setup and assertions
func test_menu_home_buttons_settings_and_camp_main_menu() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["node"] = 5
	CampaignSession.run["phase"] = "camp"
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_home()
	assert_true(_has_caption(menu.body, "Continue campaign"))
	assert_true(_has_caption(menu.body, "New campaign"))
	assert_true(_has_caption(menu.body, "Training battle"))
	assert_true(_has_caption(menu.body, "Settings"))
	var settings_button := _find_caption(menu.body, "Settings")
	settings_button.pressed.emit()
	var dialog := _find_accept_dialog(menu)
	assert_not_null(dialog)
	if dialog != null:
		assert_eq(dialog.title, "Settings")
		dialog.hide()
		dialog.queue_free()
	await get_tree().process_frame
	menu._show_route()
	assert_true(_has_label(menu.body, "INTERLUDE  /  CAMP"))
	var back := _find_caption(menu.body, "Main menu")
	assert_not_null(back)
	if back != null:
		back.pressed.emit()
	assert_true(_has_caption(menu.body, "New campaign"))
	assert_true(_has_caption(menu.body, "Continue campaign"))
	assert_eq(str(CampaignSession.run.phase), "camp")
	remove_child(menu)
	menu.free()
