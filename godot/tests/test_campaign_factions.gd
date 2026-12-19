extends GutTest

## Faction picker UI, code-drawn crests, and faction starter data.

const CampaignMenu = preload("res://scripts/ui/campaign_menu.gd")
const FactionEmblem = preload("res://scripts/ui/faction_emblem.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const Fixture = preload("res://tests/support.gd")
const TEST_SAVE := "user://campaign_faction_menu_test.json"

var _saved_run: Dictionary = {}
var _saved_battle_active := false
var _saved_return_to_route := false
var _saved_save_error := ""
var _saved_save_path := ""


func before_each() -> void:
	_saved_run = CampaignSession.run.duplicate(true)
	_saved_battle_active = CampaignSession.battle_active
	_saved_return_to_route = CampaignSession.return_to_route
	_saved_save_error = CampaignSession.save_error
	_saved_save_path = CampaignSession.save_path
	CampaignSession.save_path = TEST_SAVE
	CampaignSession.battle_active = false
	CampaignSession.return_to_route = false
	CampaignSession.save_error = ""
	CampaignSession.run = {}
	_delete_test_save()


func after_each() -> void:
	CampaignSession.run = _saved_run
	CampaignSession.battle_active = _saved_battle_active
	CampaignSession.return_to_route = _saved_return_to_route
	CampaignSession.save_error = _saved_save_error
	CampaignSession.save_path = _saved_save_path
	UIFactory._dark_theme = null
	_delete_test_save()


func _delete_test_save() -> void:
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))


func _has_label(node: Node, fragment: String) -> bool:
	if node is Label and (node as Label).text.contains(fragment):
		return true
	for child in node.get_children():
		if _has_label(child, fragment):
			return true
	return false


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
		var errors: Array = BattleEngine.validate_content(loaded.cards, enc)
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
		dialog.queue_free()
	remove_child(menu)
	menu.free()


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
	assert_true(_has_label(menu.body, "NEXT ENCOUNTER"), "recruit screen shows the next act")
	assert_true(_has_label(menu.body, "Act I"))
	assert_true(_has_label(menu.body, "NATURE"))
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
		assert_true("chaos" in CampaignSession.cards[str(raw_id)].get("kind_list", []))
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
		assert_true("fortune" in CampaignSession.cards[str(raw_id)].get("kind_list", []))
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
