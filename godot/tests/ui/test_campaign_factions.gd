extends GutTest

## Faction picker UI, code-drawn crests, and faction starter data.

const CampaignMenu = preload("res://scripts/ui/campaign/campaign_menu.gd")
const FactionEmblem = preload("res://scripts/ui/common/faction_emblem.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const CardExplorer = preload("res://scripts/core/card_explorer.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const TitleAction = preload("res://scripts/ui/campaign/title_action.gd")
const RouteMap = preload("res://scripts/ui/campaign/route_map.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleContent = preload("res://scripts/core/battle_content.gd")
const Fixture = preload("res://tests/support/support.gd")
const CampaignFixture = preload("res://tests/support/campaign_support.gd")
const UiFixture = preload("res://tests/support/ui_support.gd")
const TEST_SAVE := "user://campaign_faction_menu_test.json"
const TEST_LOG := "user://campaign_faction_menu_test_log.json"
const STARTER_DECK_MAX_SHARE := 0.70
const STARTER_MONSTER_MAX_SHARE := 0.80
const STARTER_ITEM_MAX_SHARE := 0.70

var _saved_campaign: Dictionary = {}


class HydraMenuStub extends CampaignMenu:
	var scene_opens := 0

	func _open_battle_scene() -> void:
		scene_opens += 1


func before_each() -> void:
	_saved_campaign = CampaignFixture.begin_case(TEST_SAVE, TEST_LOG)
	CampaignSession.save_error = ""
	CampaignSession.run = {}


func after_each() -> void:
	CampaignFixture.end_case(_saved_campaign, TEST_SAVE, TEST_LOG)
	UIFactory._dark_theme = null


func _settle_frames(count: int = 3) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _assert_scale_width(menu, tag: String) -> void:
	var viewport: Vector2 = get_window().get_visible_rect().size
	var side := CampaignWidgets.page_side_margin(viewport.x)
	var available := viewport.x - float(side) * 2.0
	var body_min: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(body_min.x, available + 0.5, "%s fits the logical width at 130%%" % tag)
	assert_false(menu._screen_scroll.get_h_scroll_bar().visible, "%s needs no horizontal scroll at 130%%" % tag)


func _has_label(node: Node, fragment: String) -> bool:
	if node is Label and (node as Label).text.contains(fragment):
		return true
	for child in node.get_children():
		if _has_label(child, fragment):
			return true
	return false


func _count_labels(node: Node, fragment: String) -> int:
	var count := 0
	if node is Label and (node as Label).text.contains(fragment):
		count += 1
	for child in node.get_children():
		count += _count_labels(child, fragment)
	return count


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


func _tabs_by_id(root: Node) -> Dictionary:
	var tabs: Array = []
	_find_meta(root, "faction_tab", tabs)
	var result := {}
	for tab in tabs:
		result[str(tab.get_meta("faction_tab"))] = tab
	return result


func _attack_counts(ids: Array, attack_types: Array) -> Dictionary:
	var counts := {}
	for raw_id in ids:
		var card: Dictionary = CampaignSession.cards.get(str(raw_id), {})
		for power in card.get("power_list", []):
			var power_name := str(power.get("name", "")) if power is Dictionary else ""
			if power_name in attack_types:
				counts[power_name] = int(counts.get(power_name, 0)) + 1
				break
	return counts


func _max_attack_share(counts: Dictionary) -> float:
	var total := 0
	var largest := 0
	for count in counts.values():
		total += int(count)
		largest = maxi(largest, int(count))
	return float(largest) / float(total) if total > 0 else 0.0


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
		assert_false(str(info.get("short_identity", "")).is_empty(), "%s needs a short picker line" % fid)
		assert_lte(str(info.get("short_identity", "")).length(), 44, "%s short picker line should stay compact" % fid)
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


func test_starter_decks_offer_varied_attack_choices() -> void:
	var attack_types := ["melee", "ranged", "magic"]
	for info in CampaignSession.factions:
		var fid := str(info.get("id", ""))
		var starter: Dictionary = info.get("starter", {})
		var monsters: Array = starter.get("monsters", [])
		var items: Array = starter.get("items", [])
		var monster_counts := _attack_counts(monsters, attack_types)
		var item_counts := _attack_counts(items, attack_types)
		var deck_counts := _attack_counts(monsters + items, attack_types)
		assert_gte(monster_counts.size(), 2, "%s starter monsters should use at least two attack types" % fid)
		assert_lte(
			_max_attack_share(monster_counts), STARTER_MONSTER_MAX_SHARE,
			"%s starter monsters should not be dominated by one attack type" % fid
		)
		assert_gte(item_counts.size(), 2, "%s starter items should add at least two attack choices" % fid)
		assert_lte(_max_attack_share(item_counts), STARTER_ITEM_MAX_SHARE, "%s starter items should stay varied" % fid)
		for attack in attack_types:
			assert_true(deck_counts.has(attack), "%s starter should offer %s attacks" % [fid, attack])
		assert_lte(
			_max_attack_share(deck_counts), STARTER_DECK_MAX_SHARE,
			"%s starter should not be dominated by one attack type" % fid
		)
		var opening_ids: Array = monsters.slice(0, 2) + items.slice(0, 2)
		var opening_counts := _attack_counts(opening_ids, attack_types)
		assert_gte(opening_counts.size(), 2, "%s opening hand should show at least two attack types" % fid)
		var has_non_melee := false
		for attack in opening_counts:
			if str(attack) != "melee":
				has_non_melee = true
		assert_true(has_non_melee, "%s opening hand should include a non-melee attack" % fid)


func test_war_starter_keeps_melee_identity_and_can_act_from_back_row() -> void:
	var info: Dictionary = CampaignSession.faction_info("war")
	var monsters: Array = info.get("starter", {}).get("monsters", [])
	var items: Array = info.get("starter", {}).get("items", [])
	var melee_capable := 0
	var back_row_melee := 0
	for raw_id in monsters:
		var card: Dictionary = CampaignSession.cards.get(str(raw_id), {})
		var has_melee := false
		var has_back_row_attack := false
		for power in card.get("power_list", []):
			if not power is Dictionary:
				continue
			var power_name := str(power.get("name", ""))
			if power_name == "melee":
				has_melee = true
			if power_name in ["ranged", "reach"]:
				has_back_row_attack = true
		if has_melee:
			melee_capable += 1
		if has_melee and has_back_row_attack:
			back_row_melee += 1
	assert_gte(melee_capable, 8, "War starter should stay melee-first")
	assert_eq(back_row_melee, 1, "War starter keeps Headless as its Reach melee unit beside Long Spear")
	assert_true(monsters.has("110061"), "War starter should include Reach melee Headless")
	assert_true(monsters.has("110101"), "War starter keeps Twinaxe as a melee damage unit")
	assert_true(items.has("31019"), "War starter should include Long Spear")
	var has_reach_item := false
	for raw_id in items:
		var item: Dictionary = CampaignSession.cards.get(str(raw_id), {})
		for power in item.get("power_list", []):
			if power is Dictionary and str(power.get("name", "")) == "reach":
				has_reach_item = true
	assert_true(has_reach_item, "Long Spear should carry Reach for other War melee units")


func test_faction_picker_shows_logos_identities_and_starts_chosen_deck() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	# Starting a new campaign opens the faction choice instead of a card draft.
	menu._start_run()
	assert_eq(str(CampaignSession.run.get("phase", "")), "faction")
	assert_true(FileAccess.file_exists(TEST_SAVE))
	assert_true(_has_label(menu.body, "Pick your first faction"))
	assert_true(_has_label(menu.body, "CAMPAIGN  /  PICK YOUR FIRST FACTION"))
	assert_true(_has_label(menu.body, "Choose the faction that leads your deck."))
	assert_true(_has_label(menu.body, "TWO-FACTION STARTER  ·  Next, pick a partner and mix in 5 cards."))
	assert_true(_has_label(menu.body, "Every faction starts with 10 creatures and 7 items."))
	assert_eq(_count_labels(menu.body, "10 creatures"), 1, "shared starter count appears once at the bottom")
	assert_eq(_count_labels(menu.body, "creatures  ·  7 items"), 0, "per-card starter counts are removed from the first picker")
	var bottom_label: Label = _find_label(menu.body, "Every faction starts with 10 creatures and 7 items.")
	assert_not_null(bottom_label)
	assert_eq(bottom_label.get_index(), menu.body.get_child_count() - 2, "shared starter count sits above the Main menu button")
	assert_gt(bottom_label.get_index(), _find_label(menu.body, "TWO-FACTION STARTER").get_index(), "shared starter count sits below the two-faction line")
	for fid in ["war", "fortune", "balance", "nature", "chaos"]:
		var info: Dictionary = CampaignSession.faction_info(fid)
		assert_true(_has_label(menu.body, str(info.get("name", "")).to_upper()))
		assert_true(_has_label(menu.body, str(info.get("tagline", ""))))
		assert_true(_has_label(menu.body, str(info.get("short_identity", ""))))
		assert_false(_has_label(menu.body, str(info.get("identity", ""))), "first picker uses the short role line for %s" % fid)
		assert_false(_has_label(menu.body, str(info.get("keywords", [])[0])), "first picker hides keywords for %s" % fid)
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
	# Pressing the War button picks the first faction and opens the partner step.
	war_button.pressed.emit()
	assert_eq(str(CampaignSession.run.get("phase", "")), "faction")
	assert_eq(str(CampaignSession.run.get("faction", "")), "war")
	assert_eq(str(CampaignSession.run.get("secondary_faction", "")), "")
	assert_true(CampaignSession.awaiting_second_faction())
	assert_true(CampaignSession.run.deck.monsters.is_empty())
	assert_true(_has_label(menu.body, "Pick your second faction"))
	assert_true(_has_label(menu.body, "CAMPAIGN  /  PICK YOUR SECOND FACTION"))
	assert_true(_has_label(menu.body, "First faction: War."))
	assert_true(_has_caption(menu.body, "Change first faction"))
	var fortune: Dictionary = CampaignSession.faction_info("fortune")
	assert_true(_has_label(menu.body, str(fortune.get("identity", ""))), "second picker keeps the full role line")
	assert_true(_has_label(menu.body, str(fortune.get("keywords", [])[0])), "second picker keeps the keyword row")
	assert_false(_has_label(menu.body, str(fortune.get("short_identity", ""))), "second picker does not reuse the compact line")
	var partner_cards: Array = []
	_find_meta(menu.body, "faction_id", partner_cards)
	assert_eq(partner_cards.size(), 4, "only the four other factions are offered as partners")
	assert_eq(_tabs_by_id(menu.body).size(), 0)
	var partner_buttons: Array = []
	_find_meta(menu.body, "choose_faction", partner_buttons)
	assert_eq(partner_buttons.size(), 4)
	for raw in partner_buttons:
		assert_ne(str(raw.get_meta("choose_faction")), "war", "the first faction cannot be its own partner")
	var fortune_panel: Control = null
	for raw in partner_cards:
		if str(raw.get_meta("faction_id")) == "fortune":
			fortune_panel = raw
	assert_not_null(fortune_panel)
	assert_true(str(fortune_panel.tooltip_text).contains("Partner cards: Dust Maiden, Notarat, Tux Shooter, Short Bow, Plain Clothes"), "partner tooltip names the exact 5 cards")
	menu._choose_second_faction("war")
	menu._choose_second_faction("not_a_faction")
	assert_true(CampaignSession.awaiting_second_faction(), "invalid partners keep the partner step open")
	await get_tree().process_frame
	var partner_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(partner_size.y, 764.0, "partner picker fits 1600x900")
	assert_lte(partner_size.x, 1400.0, "partner picker fits the margins")
	_find_caption(menu.body, "Change first faction").pressed.emit()
	assert_eq(str(CampaignSession.run.get("faction", "")), "")
	assert_false(CampaignSession.awaiting_second_faction())
	assert_true(_has_label(menu.body, "Pick your first faction"))
	_meta_button(menu.body, "choose_faction", "war").pressed.emit()
	var fortune_button := _meta_button(menu.body, "choose_faction", "fortune")
	assert_not_null(fortune_button)
	fortune_button.pressed.emit()
	assert_eq(str(CampaignSession.run.get("phase", "")), "route")
	assert_eq(str(CampaignSession.run.get("faction", "")), "war")
	assert_eq(str(CampaignSession.run.get("secondary_faction", "")), "fortune")
	assert_eq(CampaignSession.run.deck.monsters.size(), 10)
	assert_eq(CampaignSession.run.deck.items.size(), 7)
	assert_eq(CampaignSession.mixed_deck_card_count(), 5)
	assert_eq(CampaignSession.starting_crystals(), 4)
	assert_true(_has_label(menu.body, "War + Fortune warband"))
	assert_true(_has_label(menu.body, "Mixed deck +1"))
	assert_true(_has_label(menu.body, "Whispering Woods"))
	var preview: Dictionary = CampaignSession.enemy_preview()
	var scout_cards: Array = preview.get("cards", [])
	assert_eq(scout_cards.size(), 3, "route scout shows three enemy cards")
	var scout_views: Array = []
	UiFixture.find_card_views(menu.body, scout_views)
	assert_eq(scout_views.size(), 3, "route screen renders the enemy scout as CardViews")
	for i in range(scout_views.size()):
		assert_eq(str(scout_views[i]._data.get("id", "")), str(scout_cards[i].get("id", "")))
		assert_eq(scout_views[i]._title_label.text, str(scout_cards[i].get("name", "")).strip_edges(), "route scout card face shows the actual card name")
	assert_true(_has_label(menu.body, "ENEMY SCOUT"), "route screen labels the visual enemy scout")
	assert_false(_has_label(menu.body, "ENEMY CREATURES"), "route screen drops the text roster")
	assert_false(_has_label(menu.body, "Thicket Prowlers"), "route screen drops the enemy deck name")
	assert_true(_has_label(menu.body, "SKIRMISH  ·  Forest Trail"), "route line names the encounter, not the deck")
	await get_tree().process_frame
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "route screen fits the 1600x900 window")
	scout_views[0].pressed.emit()
	assert_not_null(menu._detail_popup, "clicking a scout card opens its keyword details")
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


# dup-ok: scenario test repeats standard campaign screen setup and assertions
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
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "NEUTRAL GEAR AVAILABLE"), "neutral cadence offer is called out")
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "neutral draft fits the 1600x900 window")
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
	UiFixture.find_card_views(menu.body, views)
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
	var next_preview: Dictionary = CampaignSession.enemy_preview()
	var next_cards: Array = next_preview.get("cards", [])
	assert_false(next_cards.is_empty())
	var next_enemy_name := str(next_cards[0].get("name", ""))
	assert_false(next_enemy_name.is_empty())
	var header := _find_label(menu.body, "NEXT ENCOUNTER")
	assert_not_null(header, "recruit screen shows the next encounter")
	if header != null:
		assert_true(header.text.contains("Wolf Den"), "header names the next encounter")
		assert_true(header.text.contains("Act I"))
		assert_false(header.text.contains("Enemy:"), "draft header drops the enemy card-name list")
		assert_false(header.text.contains("Items:"), "draft header drops the enemy item list")
		assert_false(header.text.contains(next_enemy_name), "draft header no longer names specific enemy cards")
		assert_false(header.text.contains("NATURE"), "draft header must not imply a single faction")
	# Pressing the Chaos tab shows its three faction cards and identity.
	tabs["chaos"].pressed.emit()
	assert_eq(str(CampaignSession.run.draft_faction), "chaos")
	assert_eq(CampaignSession.run.draft.size(), 3)
	views.clear()
	UiFixture.find_card_views(menu.body, views)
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
	UiFixture.find_card_views(menu.body, views)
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
	# View deck opens the current deck, and skipping declines the reward cleanly.
	CampaignSession.finish_battle(true)
	menu._show_draft()
	assert_true(_has_label(menu.body, "NEXT ENCOUNTER"))
	var skipped_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	var view_deck := _find_caption(menu.body, "View deck")
	assert_not_null(view_deck, "draft screen offers View deck")
	if view_deck != null:
		view_deck.pressed.emit()
		var deck_popup = menu._deck_popup
		assert_not_null(deck_popup, "View deck opens the current deck popup")
		if deck_popup != null:
			assert_true(_has_label(deck_popup, "WARBAND  /  CURRENT DECK"))
			var deck_views: Array = []
			UiFixture.find_card_views(deck_popup, deck_views)
			assert_eq(deck_views.size(), skipped_size, "deck popup lists every deck card")
			menu._dismiss_deck_popup()
			await get_tree().process_frame
			assert_null(menu._deck_popup, "dismissing the deck popup clears its handle")
	var skip := _find_caption(menu.body, "Skip recruit")
	assert_not_null(skip, "draft screen offers Skip recruit")
	if skip != null:
		skip.pressed.emit()
		assert_eq(str(CampaignSession.run.phase), "route")
		assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), skipped_size)
		assert_true(_has_label(menu.body, "Nature warband"))
	# A faction with no legal offers explains the skip option instead of an empty row.
	CampaignSession.run["phase"] = "draft"
	CampaignSession.run["draft_faction"] = "war"
	CampaignSession.run["draft"] = []
	menu._show_draft()
	assert_true(_has_label(menu.body, "No cards left to offer from this faction"))
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_true(views.is_empty())
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_faction_picker_and_draft_encourage_a_second_faction() -> void:
	CampaignSession.new_run()
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_faction_pick()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "TWO-FACTION STARTER  ·  Next, pick a partner and mix in 5 cards."))
	assert_true(_has_label(menu.body, "Every faction starts with 10 creatures and 7 items."))
	var pick_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(pick_size.y, 764.0, "faction picker with the second-faction hint fits 1600x900")
	assert_lte(pick_size.x, 1400.0, "faction picker hint fits the margins")
	menu._choose_faction("war")
	menu._choose_second_faction("fortune")
	CampaignSession.finish_battle(true)
	menu._show_draft()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Duo War + Fortune: 5 cards with another faction. All five tabs stay open for rewards; check them for gaps:"))
	assert_true(_has_label(menu.body, "MIXED DECK BONUS  ·  +1 starting crystal each battle"))
	for note in ["Fortune adds crystals", "Balance adds Reflect", "Nature adds Regeneration", "Chaos adds disruption"]:
		assert_true(_has_label(menu.body, note), "hint names what a second faction adds: %s" % note)
	var draft_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(draft_size.y, 764.0, "draft with the second-faction hint fits 1600x900")
	assert_lte(draft_size.x, 1400.0, "draft hint fits the margins")
	CampaignSession.choose_draft_faction("fortune")
	var pick_id := ""
	for raw_id in CampaignSession.run.draft:
		if "fortune" in CampaignSession.cards[str(raw_id)].get("kind_list", []):
			pick_id = str(raw_id)
			break
	assert_false(pick_id.is_empty())
	CampaignSession.choose_recruit(pick_id)
	assert_eq(str(CampaignSession.run.phase), "route")
	CampaignSession.finish_battle(true)
	menu._show_draft()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Duo War + Fortune: 6 cards with another faction. All five tabs stay open for rewards; check them for gaps:"))
	assert_true(_has_label(menu.body, "MIXED DECK BONUS  ·  +1 starting crystal each battle"))
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "mixed draft hint fits 1600x900")
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_mixed_deck_bonus_shows_in_draft_route_and_camp() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	for id in ["120021", "120031", "120041", "120101"]:
		CampaignSession.run.deck.monsters.append(id)
	CampaignSession.finish_battle(true, 1)
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "MIXED DECK BONUS  ·  +1 starting crystal each battle"))
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "mixed bonus draft fits 1600x900")
	CampaignSession.run["phase"] = "route"
	menu._show_route()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Mixed deck +1"))
	CampaignSession.run["node"] = 5
	CampaignSession.run["phase"] = "camp"
	menu._show_camp()
	assert_true(_has_label(menu.body, "STARTING CRYSTALS  ·  4 each battle"))
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_draft_second_faction_hint_lists_war_for_other_starters() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("fortune")
	CampaignSession.finish_battle(true)
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "No second faction yet. Try another tab to cover Fortune's gaps:"))
	assert_true(_has_label(menu.body, "War adds Reach and Rally"))
	assert_true(_has_label(menu.body, "Chaos adds disruption"))
	var hint_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(hint_size.y, 764.0, "Fortune hint fits 1600x900")
	assert_lte(hint_size.x, 1400.0, "Fortune hint fits the margins")
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_pack_draft_hint_counts_reserve_cards() -> void:
	CampaignSession.new_run("pack")
	CampaignSession.choose_faction("war")
	assert_true(CampaignSession.auto_build_deck())
	assert_true(CampaignSession.finish_build())
	assert_eq(CampaignSession.phase(), "route")
	CampaignSession.finish_battle(true)
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	await get_tree().process_frame
	# Pack collection: 32 cards = 5 neutral gear + 7 War faction cards + 20 cards from
	# the other four packs. Deck and reserve both count.
	assert_true(_has_label(menu.body, "Mixed deck: 20 cards with another faction beside War."), "pack hint counts deck and reserve cards")
	assert_true(_has_label(menu.body, "MIXED DECK BONUS  ·  +1 starting crystal each battle"))
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_draft_hint_counts_dual_faction_card_as_mixed() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.finish_battle(true)
	CampaignSession.run.deck.monsters.append("190101")
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Mixed deck: 1 card with another faction beside War. Check the other tabs for gaps:"))
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "dual-card draft hint fits 1600x900")
	remove_child(menu)
	menu.free()
	# The same bridge card counts as mixed when its second faction is the starter.
	CampaignSession.new_run()
	CampaignSession.choose_faction("nature")
	CampaignSession.finish_battle(true)
	CampaignSession.run.deck.monsters.append("190101")
	menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Mixed deck: 1 card with another faction beside Nature. Check the other tabs for gaps:"))
	remove_child(menu)
	menu.free()


func test_camp_screen_offers_four_rewards_and_opens_reward_flows() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("nature")
	CampaignSession.run["node"] = 5
	CampaignSession.run["phase"] = "camp"
	var menu = CampaignMenu.new()
	add_child(menu)
	menu._show_camp()
	assert_true(_has_label(menu.body, "INTERLUDE  /  CAMP"))
	assert_true(_has_label(menu.body, "Make camp before"))
	assert_true(_has_label(menu.body, "STARTING CRYSTALS"))
	var panels: Array = []
	_find_meta(menu.body, "camp_option", panels)
	assert_eq(panels.size(), 4)
	assert_true(_has_caption(menu.body, "Rest & remove 2 cards"))
	assert_true(_has_caption(menu.body, "Recruit a bonus card"))
	assert_true(_has_caption(menu.body, "Take crystal boon"))
	assert_true(_has_caption(menu.body, "Forge a card"))
	var crystal := _find_caption(menu.body, "Take crystal boon")
	crystal.pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_eq(int(CampaignSession.run.boons.start_crystals), CampaignSession.CAMP_CRYSTAL_GAIN)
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
	UiFixture.find_card_views(menu.body, views)
	assert_gt(views.size(), 0)
	var rest_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	views[0].pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "remove")
	assert_true(_has_label(menu.body, "Remove one card from your warband"))
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), rest_size - 1)
	views.clear()
	UiFixture.find_card_views(menu.body, views)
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
	UiFixture.find_card_views(menu.body, views)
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
	UiFixture.find_card_views(menu.body, views)
	assert_gt(views.size(), 0)
	var pick_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
	views[0].pressed.emit()
	assert_eq(str(CampaignSession.run.phase), "route")
	assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), pick_size + 1)
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_draft_scout_button_opens_visual_enemy_preview_popup() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.finish_battle(true)
	CampaignSession.choose_draft_faction("war")
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	await get_tree().process_frame
	var preview: Dictionary = CampaignSession.enemy_preview()
	var preview_cards: Array = preview.get("cards", [])
	assert_eq(preview_cards.size(), 3)
	var buttons: Array = []
	_find_meta(menu.body, "enemy_scout", buttons)
	assert_eq(buttons.size(), 1, "draft header offers an enemy scout button")
	var header := _find_label(menu.body, "NEXT ENCOUNTER")
	assert_not_null(header)
	if header != null:
		assert_false(header.text.contains(str(preview_cards[0].get("name", ""))), "draft header keeps enemy names out of the text")
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "draft header scout button keeps the screen inside the window")
	buttons[0].pressed.emit()
	var first_popup = menu._scout_popup
	assert_not_null(first_popup, "scout button opens the visual enemy popup")
	buttons[0].pressed.emit()
	assert_not_null(menu._scout_popup, "pressing the scout button again reopens the popup")
	assert_ne(menu._scout_popup, first_popup)
	await get_tree().process_frame
	assert_false(is_instance_valid(first_popup), "reopening frees the old scout popup")
	var popup_views: Array = []
	UiFixture.find_card_views(menu._scout_popup, popup_views)
	assert_eq(popup_views.size(), 3, "scout popup shows three actual enemy cards")
	for i in range(popup_views.size()):
		assert_eq(str(popup_views[i]._data.get("id", "")), str(preview_cards[i].get("id", "")))
		assert_eq(popup_views[i]._title_label.text, str(preview_cards[i].get("name", "")).strip_edges(), "scout popup card face shows the actual card name")
	assert_true(_has_label(menu._scout_popup, "ENEMY SCOUT"))
	popup_views[0].pressed.emit()
	assert_not_null(menu._detail_popup, "scout popup cards open keyword details")
	menu._show_draft()
	assert_null(menu._scout_popup, "rebuilding the draft dismisses the scout popup")
	await get_tree().process_frame
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_route_screen_fits_every_campaign_node() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	var node_index := 0
	for region in CampaignSession.campaign.get("regions", []):
		for raw_node in region.get("nodes", []):
			CampaignSession.run["node"] = node_index
			CampaignSession.run["phase"] = "route"
			menu._show_route_map()
			await get_tree().process_frame
			var node_id := str(raw_node.get("id", "?"))
			var min_size: Vector2 = menu.body.get_combined_minimum_size()
			assert_lte(min_size.y, 764.0, "%s route screen fits the 1600x900 window" % node_id)
			assert_lte(min_size.x, 1400.0, "%s route screen fits the 1600x900 margins" % node_id)
			var scout_views: Array = []
			UiFixture.find_card_views(menu.body, scout_views)
			assert_eq(scout_views.size(), 3, "%s route scout shows three cards" % node_id)
			node_index += 1
	assert_eq(node_index, 19)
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


# dup-ok: scenario test repeats standard campaign screen setup and assertions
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
	menu._challenge_hydra()
	assert_false(CampaignSession.hydra_battle_active)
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
	assert_eq(str(CampaignSession.run.phase), "route")
	menu._remove_card("bogus")
	assert_eq(str(CampaignSession.run.phase), "route")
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
func test_run_end_hydra_challenge_status_and_profile() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["phase"] = "complete"
	CampaignSession.run["profile_recorded"] = true
	CampaignSession.run["hydra_attempted"] = false
	CampaignSession.profile["clears"] = 1
	CampaignSession.profile["hydra_hp"] = 100
	CampaignSession.profile["hydra_clears"] = 0
	var menu = HydraMenuStub.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_run_end("complete")
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "POST-GAME BOSS  ·  CHROMATIC HYDRA  ·  100 / 100 HP  ·  5 HEADS REMAIN"))
	assert_true(_has_label(menu.body, "Melee 5 · Rally 2 · Immunity"))
	var challenge := _find_caption(menu.body, "Challenge Chromatic Hydra")
	assert_not_null(challenge, "first completed run unlocks the Hydra challenge")
	if challenge != null:
		assert_true(bool(challenge.get_meta("nav_primary", false)), "Hydra challenge is the primary run-end action")
		assert_eq(menu.get_viewport().gui_get_focus_owner(), challenge, "run-end focuses the Hydra challenge")
		var body_min: Vector2 = menu.body.get_combined_minimum_size()
		assert_lte(body_min.x, 1400.0, "Hydra run end fits the width")
		assert_lte(body_min.y, 764.0, "Hydra run end fits 1600x900")
		challenge.pressed.emit()
	assert_eq(menu.scene_opens, 1, "the challenge button opens the battle scene")
	assert_true(CampaignSession.battle_active)
	assert_true(CampaignSession.hydra_battle_active)
	assert_true(CampaignSession.finish_hydra_battle(false, 3, 58))
	CampaignSession.return_to_route = false
	assert_eq(CampaignSession.hydra_hp(), 58)
	assert_true(bool(CampaignSession.run.get("hydra_attempted", false)))
	# The Hydra keeps its damage and blocks a second attempt in the same run.
	menu._show_run_end("complete")
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "POST-GAME BOSS  ·  CHROMATIC HYDRA  ·  58 / 100 HP  ·  3 HEADS REMAIN"))
	assert_true(_has_label(menu.body, "The Hydra keeps its wounds. Clear another campaign to challenge it again."))
	assert_null(_find_caption(menu.body, "Challenge Chromatic Hydra"), "one attempt per completed run")
	var main_button := _find_caption(menu.body, "Main menu")
	assert_not_null(main_button)
	if main_button != null:
		assert_true(bool(main_button.get_meta("nav_primary", false)), "Main menu becomes primary after the attempt")
	# Slain state persists in the run-end and profile screens.
	CampaignSession.profile["hydra_hp"] = 0
	CampaignSession.profile["hydra_clears"] = 1
	menu._show_run_end("complete")
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "POST-GAME BOSS  ·  CHROMATIC HYDRA SLAIN  ·  1 CLEAR"))
	assert_null(_find_caption(menu.body, "Challenge Chromatic Hydra"))
	menu._show_profile()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "POST-GAME  ·  CHROMATIC HYDRA SLAIN  ·  1 CLEAR"))
	# Profile status before the kill shows HP and heads.
	CampaignSession.profile["hydra_hp"] = 58
	CampaignSession.profile["hydra_clears"] = 0
	menu._show_profile()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "POST-GAME  ·  CHROMATIC HYDRA  ·  58 / 100 HP  ·  3 HEADS REMAIN"))
	# Without a recorded clear, run end shows no Hydra block and no challenge.
	CampaignSession.profile["clears"] = 0
	CampaignSession.profile["hydra_hp"] = 100
	CampaignSession.run["hydra_attempted"] = false
	menu._show_run_end("complete")
	await get_tree().process_frame
	assert_false(_has_label(menu.body, "POST-GAME BOSS"))
	assert_null(_find_caption(menu.body, "Challenge Chromatic Hydra"))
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
	assert_true(_has_label(menu.body, "Pick your first faction"))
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
	UiFixture.find_card_views(menu.body, views)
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


# dup-ok: layout tests repeat the standard screen build and width assertions
func test_home_menu_splits_actions_into_two_even_columns() -> void:
	CampaignSession.run = {}
	var menu = CampaignMenu.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	await _settle_frames(4)
	var new_button := _find_caption(menu.body, "New campaign")
	var training := _find_caption(menu.body, "Training battle")
	var profile := _find_caption(menu.body, "Profile")
	var explorer := _find_caption(menu.body, "Card Explorer")
	var dossier := _find_caption(menu.body, "Boss Dossier")
	var settings := _find_caption(menu.body, "Settings")
	assert_not_null(new_button, "home has New campaign")
	assert_not_null(training, "home has Training battle")
	assert_not_null(profile, "home has Profile")
	assert_not_null(explorer, "home has Card Explorer")
	assert_not_null(dossier, "home has Boss Dossier")
	assert_not_null(settings, "home has Settings")
	if new_button != null and training != null and profile != null and explorer != null and dossier != null and settings != null:
		var left := new_button.get_global_rect()
		var right := explorer.get_global_rect()
		assert_almost_eq(training.get_global_rect().position.x, left.position.x, 0.5, "Training battle stays in the left column")
		assert_almost_eq(profile.get_global_rect().position.x, left.position.x, 0.5, "Profile stays in the left column")
		assert_almost_eq(settings.get_global_rect().position.x, right.position.x, 0.5, "Settings stays in the right column")
		assert_almost_eq(dossier.get_global_rect().position.x, right.position.x, 0.5, "Boss Dossier stays in the right column")
		assert_almost_eq(left.size.x, right.size.x, 0.5, "both action columns have the same width")
		assert_gt(right.position.x, left.end.x, "the right column starts after the left column")
		assert_gt(training.get_global_rect().position.y, left.position.y, "Training battle sits below New campaign")
		assert_gt(profile.get_global_rect().position.y, training.get_global_rect().position.y, "Profile sits below Training battle")
		assert_gt(dossier.get_global_rect().position.y, right.position.y, "Boss Dossier sits below Card Explorer")
		assert_gt(settings.get_global_rect().position.y, dossier.get_global_rect().position.y, "Settings sits below Boss Dossier")
		var block_center := (left.position.x + right.end.x) * 0.5
		var menu_rect := menu.get_global_rect()
		assert_almost_eq(block_center, menu_rect.position.x + menu_rect.size.x * 0.5, 1.0, "two-column menu block is centered")
	CampaignSession.new_run()
	CampaignSession.choose_primary_faction("war")
	CampaignSession.choose_secondary_faction("fortune")
	menu._show_home()
	await _settle_frames(4)
	var continue_button := _find_caption(menu.body, "Continue campaign")
	var new_again := _find_caption(menu.body, "New campaign")
	assert_not_null(continue_button, "active run adds Continue campaign")
	assert_not_null(new_again, "active run keeps New campaign")
	if continue_button != null and new_again != null and explorer != null:
		var active_left := continue_button.get_global_rect()
		assert_almost_eq(active_left.position.x, new_again.get_global_rect().position.x, 0.5, "Continue campaign shares the left column")
		assert_almost_eq(active_left.size.x, new_again.get_global_rect().size.x, 0.5, "Continue campaign matches the column width")
		var new_y := new_again.get_global_rect().position.y
		assert_lt(active_left.position.y, new_y, "Continue campaign sits above New campaign")
		CampaignSession.save_error = "Could not save campaign."
		menu._show_home()
		await _settle_frames(3)
		var error_label := _find_label(menu.body, "Could not save campaign.")
		assert_not_null(error_label, "home shows the save error")
		if error_label != null:
			assert_almost_eq(error_label.get_global_rect().position.x, active_left.position.x, 0.5, "save error aligns with the left menu column")
			assert_gt(error_label.get_global_rect().position.y, new_y, "save error sits under the menu actions")
		CampaignSession.save_error = ""
	remove_child(menu)
	menu.free()


func _meta_button(root: Node, key: String, value: String) -> Button:
	var nodes: Array = []
	_find_meta(root, key, nodes)
	for node in nodes:
		if node is Button and str(node.get_meta(key)) == value:
			return node
	return null


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_starter_draft_keeps_offers_enabled_at_deck_cap_and_stores_extra_in_reserve() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	var monster_id := str(CampaignSession.run.deck.monsters[0])
	while CampaignSession.run.deck.monsters.size() < 15:
		CampaignSession.run.deck.monsters.append(monster_id)
	CampaignSession.finish_battle(true, 1)
	CampaignSession.choose_draft_faction("war")
	var owned_before: int = CampaignSession.collection_card_count()
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_draft()
	assert_false(_has_label(menu.body, "Warband full"), "a full battle deck no longer blocks offers")
	assert_true(_has_label(menu.body, "DECK  15/15 creatures"))
	assert_true(_has_label(menu.body, "RESERVE  0 creatures"))
	assert_true(_has_label(menu.body, "Extra recruits go to your reserve"))
	var views: Array = []
	UiFixture.find_card_views(menu.body, views)
	assert_gt(views.size(), 0)
	var monster_view: CardView = null
	for view in views:
		assert_false(view.disabled, "every draft offer stays clickable")
		if monster_view == null and str(view._data.get("type", "")) == "monster":
			monster_view = view
	assert_not_null(monster_view, "draft includes a creature offer")
	if monster_view != null:
		monster_view.pressed.emit()
		assert_eq(CampaignSession.phase(), "route")
		assert_eq(CampaignSession.collection_card_count(), owned_before + 1, "capped recruit still adds to the collection")
		assert_eq(int(CampaignSession.deck_pile_sizes().monsters), 15, "battle deck cap holds")
		assert_eq(int(CampaignSession.reserve_pile_sizes().monsters), 1, "extra creature goes to the reserve")
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_pack_draft_toggle_build_and_deck_editor_flow() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._start_run()
	assert_eq(CampaignSession.phase(), "faction")
	assert_true(_has_label(menu.body, "Every faction starts with 10 creatures and 7 items."))
	var pack_tab := _meta_button(menu.body, "opening_mode", CampaignSession.OPENING_PACK)
	assert_not_null(pack_tab)
	pack_tab.pressed.emit()
	assert_eq(CampaignSession.opening_mode(), CampaignSession.OPENING_PACK)
	assert_false(_has_label(menu.body, "Every faction starts with 10 creatures and 7 items."), "pack mode hides the starter count line")
	assert_true(_has_label(menu.body, "CAMPAIGN  /  CHOOSE YOUR PACK FACTION"))
	assert_true(_has_label(menu.body, "Pick your pack faction"))
	assert_false(_has_label(menu.body, "PICK YOUR FIRST FACTION"), "pack mode is a single pick")
	assert_true(_has_label(menu.body, "Each choice opens 5 faction packs. Build a 10-creature, 10-item deck from the cards."))
	var starter_tab := _meta_button(menu.body, "opening_mode", CampaignSession.OPENING_STARTER)
	assert_not_null(starter_tab)
	starter_tab.pressed.emit()
	assert_eq(CampaignSession.opening_mode(), CampaignSession.OPENING_STARTER)
	assert_true(_has_label(menu.body, "CAMPAIGN  /  PICK YOUR FIRST FACTION"))
	assert_true(_has_label(menu.body, "Pick your first faction"))
	assert_true(_has_label(menu.body, "Every faction starts with 10 creatures and 7 items."))
	_meta_button(menu.body, "opening_mode", CampaignSession.OPENING_PACK).pressed.emit()
	await get_tree().process_frame
	var pick_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(pick_size.y, 764.0, "faction picker with the opening toggle fits 1600x900")
	assert_lte(pick_size.x, 1400.0, "faction picker with the opening toggle fits the margins")
	var war_button := _meta_button(menu.body, "choose_faction", "war")
	assert_not_null(war_button)
	war_button.pressed.emit()
	assert_eq(CampaignSession.phase(), "build")
	assert_true(_has_label(menu.body, "PACK DRAFT  /  BUILD YOUR DECK"))
	assert_true(_has_label(menu.body, "Build your starting deck"))
	assert_true(_has_label(menu.body, "Pick 10 creatures and 10 items from the packs. Extra cards stay in the reserve."))
	assert_true(_has_label(menu.body, "DECK  0/10 creatures  ·  0/10 items   |   RESERVE  16 creatures  ·  16 items"))
	await get_tree().process_frame
	var build_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(build_size.y, 764.0, "pack build screen fits 1600x900")
	assert_lte(build_size.x, 1400.0, "pack build screen fits the margins")
	var back_home := _find_caption(menu.body, "Main menu")
	assert_not_null(back_home)
	back_home.pressed.emit()
	assert_true(_has_caption(menu.body, "Continue campaign"))
	assert_eq(CampaignSession.phase(), "build")
	_find_caption(menu.body, "Continue campaign").pressed.emit()
	assert_eq(CampaignSession.phase(), "build")
	assert_true(_has_label(menu.body, "DECK  0/10 creatures  ·  0/10 items   |   RESERVE  16 creatures  ·  16 items"))
	var views: Array = []
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 32, "the reserve starts with all 32 pack cards")
	var start := _find_caption(menu.body, "Start run")
	assert_not_null(start)
	assert_true(start.disabled, "start is locked until the deck has 10 creatures and 10 items")
	assert_not_null(_find_caption(menu.body, "Auto-build"))
	_meta_button(menu.body, "deck_tab", "deck").pressed.emit()
	assert_true(_has_label(menu.body, "Your deck is empty. Add cards from the reserve."))
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 0)
	_meta_button(menu.body, "deck_tab", "reserve").pressed.emit()
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 32)
	views[0].pressed.emit()
	assert_eq(CampaignSession.deck_card_count(), 1)
	assert_eq(CampaignSession.collection_card_count(), 32)
	_find_caption(menu.body, "Auto-build").pressed.emit()
	assert_eq(int(CampaignSession.deck_pile_sizes().monsters), 10)
	assert_eq(int(CampaignSession.deck_pile_sizes().items), 10)
	assert_true(_has_label(menu.body, "DECK  10/10 creatures  ·  10/10 items   |   RESERVE  6 creatures  ·  6 items"))
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 20, "auto-build opens the deck tab")
	var moved_id := ""
	for view in views:
		if str(view._data.get("type", "")) == "monster":
			moved_id = str(view._data.get("id", ""))
			view.pressed.emit()
			break
	assert_ne(moved_id, "")
	assert_eq(int(CampaignSession.deck_pile_sizes().monsters), 9)
	assert_eq(int(CampaignSession.reserve_pile_sizes().monsters), 7)
	_meta_button(menu.body, "deck_tab", "reserve").pressed.emit()
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 13)
	var returned := false
	for view in views:
		if str(view._data.get("id", "")) == moved_id:
			view.pressed.emit()
			returned = true
			break
	assert_true(returned, "the moved card appears in the reserve")
	assert_eq(int(CampaignSession.deck_pile_sizes().monsters), 10)
	assert_eq(int(CampaignSession.deck_pile_sizes().items), 10)
	start = _find_caption(menu.body, "Start run")
	assert_false(start.disabled, "start unlocks at 10 creatures and 10 items")
	start.pressed.emit()
	assert_eq(CampaignSession.phase(), "route")
	assert_true(_has_label(menu.body, "War warband"))
	assert_true(_has_label(menu.body, "in reserve"))
	await get_tree().process_frame
	var route_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(route_size.y, 764.0, "pack route fits 1600x900")
	assert_lte(route_size.x, 1400.0, "pack route fits the margins")
	var edit_button := _find_caption(menu.body, "Edit deck")
	assert_not_null(edit_button)
	edit_button.pressed.emit()
	assert_eq(CampaignSession.phase(), "deck")
	assert_true(_has_label(menu.body, "WARBAND  /  DECK EDITOR"))
	assert_true(_has_label(menu.body, "Edit your deck"))
	await get_tree().process_frame
	var editor_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(editor_size.y, 764.0, "deck editor fits 1600x900")
	assert_lte(editor_size.x, 1400.0, "deck editor fits the margins")
	assert_true(_has_label(menu.body, "DECK  10/12 creatures  ·  10/12 items   |   RESERVE  6 creatures  ·  6 items"))
	assert_true(_has_label(menu.body, "The deck holds up to 12 creatures and 12 items."))
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 12, "the editor opens on the reserve")
	_meta_button(menu.body, "deck_tab", "deck").pressed.emit()
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 20)
	var editor_moved := ""
	for view in views:
		if str(view._data.get("type", "")) == "monster":
			editor_moved = str(view._data.get("id", ""))
			view.pressed.emit()
			break
	assert_ne(editor_moved, "")
	assert_eq(int(CampaignSession.deck_pile_sizes().monsters), 9)
	_meta_button(menu.body, "deck_tab", "reserve").pressed.emit()
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 13)
	for view in views:
		if str(view._data.get("id", "")) == editor_moved:
			view.pressed.emit()
			break
	assert_eq(int(CampaignSession.deck_pile_sizes().monsters), 10)
	var done := _find_caption(menu.body, "Done")
	assert_not_null(done)
	done.pressed.emit()
	assert_eq(CampaignSession.phase(), "route")
	assert_true(CampaignSession.can_edit_deck())
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_pack_deck_editor_auto_build_grows_to_cap() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	CampaignSession.new_run(CampaignSession.OPENING_PACK)
	CampaignSession.choose_faction("war")
	CampaignSession.auto_build_deck()
	CampaignSession.finish_build()
	menu._show_route()
	await get_tree().process_frame
	var edit_button := _find_caption(menu.body, "Edit deck")
	assert_not_null(edit_button)
	edit_button.pressed.emit()
	assert_eq(CampaignSession.phase(), "deck")
	assert_true(_has_label(menu.body, "DECK  10/12 creatures  ·  10/12 items   |   RESERVE  6 creatures  ·  6 items"))
	var auto := _find_caption(menu.body, "Auto-build")
	assert_not_null(auto, "the deck editor exposes Auto-build")
	auto.pressed.emit()
	assert_eq(int(CampaignSession.deck_pile_sizes().monsters), 12)
	assert_eq(int(CampaignSession.deck_pile_sizes().items), 12)
	assert_eq(CampaignSession.reserve_card_ids().size(), 8)
	assert_true(_has_label(menu.body, "DECK  12/12 creatures  ·  12/12 items   |   RESERVE  4 creatures  ·  4 items"))
	await get_tree().process_frame
	var editor_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(editor_size.y, 764.0, "auto-built deck editor fits 1600x900")
	assert_lte(editor_size.x, 1400.0, "auto-built deck editor fits the margins")
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_starter_route_offers_view_and_edit_deck() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_route()
	await get_tree().process_frame
	var route_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(route_size.y, 764.0, "starter route with deck buttons fits 1600x900")
	assert_lte(route_size.x, 1400.0, "starter route with deck buttons fits the margins")
	assert_not_null(_find_caption(menu.body, "View deck"), "starter route offers View deck")
	var edit_button := _find_caption(menu.body, "Edit deck")
	assert_not_null(edit_button, "starter route offers Edit deck")
	assert_true(CampaignSession.can_edit_deck())
	if edit_button != null:
		edit_button.pressed.emit()
		assert_eq(CampaignSession.phase(), "deck")
		assert_true(_has_label(menu.body, "WARBAND  /  DECK EDITOR"))
		var sizes: Dictionary = CampaignSession.deck_pile_sizes()
		assert_true(_has_label(menu.body, "DECK  %d/%d creatures  ·  %d/%d items   |   RESERVE  0 creatures  ·  0 items" % [
			int(sizes.get("monsters", 0)), CampaignSession.starter_deck_limit("monsters"),
			int(sizes.get("items", 0)), CampaignSession.starter_deck_limit("items"),
		]))
		var views: Array = []
		UiFixture.find_card_views(menu.body, views)
		var deck_count: int = CampaignSession.deck_card_count()
		assert_eq(views.size(), deck_count, "starter deck editor opens on the deck")
		if not views.is_empty():
			var moved_id := str(views[0]._data.get("id", ""))
			views[0].pressed.emit()
			assert_eq(CampaignSession.reserve_card_ids().size(), 1, "clicking a starter deck card moves it to the reserve")
			_meta_button(menu.body, "deck_tab", "reserve").pressed.emit()
			views.clear()
			UiFixture.find_card_views(menu.body, views)
			assert_eq(views.size(), 1)
			if not views.is_empty() and str(views[0]._data.get("id", "")) == moved_id:
				views[0].pressed.emit()
				assert_eq(CampaignSession.reserve_card_ids().size(), 0, "clicking a reserve card moves it back to the deck")
		var done := _find_caption(menu.body, "Done")
		assert_not_null(done)
		if done != null:
			done.pressed.emit()
			assert_eq(CampaignSession.phase(), "route")
			assert_eq(CampaignSession.deck_card_count(), deck_count)
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_deck_popup_empty_state_and_pack_route_view() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["deck"] = {"monsters": [], "items": []}
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_route()
	var view_button := _find_caption(menu.body, "View deck")
	assert_not_null(view_button)
	if view_button != null:
		view_button.pressed.emit()
		var popup = menu._deck_popup
		assert_not_null(popup)
		if popup != null:
			assert_true(_has_label(popup, "Your deck is empty."), "empty deck popup explains the empty deck")
			assert_lt(popup.size.y, 400, "empty deck popup uses the compact height")
			menu._dismiss_deck_popup()
			await get_tree().process_frame
			assert_null(menu._deck_popup)
	# Pack route also offers the read-only deck popup.
	CampaignSession.new_run(CampaignSession.OPENING_PACK)
	CampaignSession.choose_faction("war")
	CampaignSession.auto_build_deck()
	CampaignSession.finish_build()
	menu._show_route()
	await get_tree().process_frame
	var pack_view := _find_caption(menu.body, "View deck")
	assert_not_null(pack_view, "pack route offers View deck")
	if pack_view != null:
		pack_view.pressed.emit()
		var pack_popup = menu._deck_popup
		assert_not_null(pack_popup)
		if pack_popup != null:
			var pack_views: Array = []
			UiFixture.find_card_views(pack_popup, pack_views)
			assert_eq(pack_views.size(), CampaignSession.deck_card_count(), "pack deck popup shows every deck card")
			menu._dismiss_deck_popup()
			await get_tree().process_frame
			assert_null(menu._deck_popup)
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_pack_rest_remove_screen_lists_the_whole_collection() -> void:
	CampaignSession.new_run(CampaignSession.OPENING_PACK)
	CampaignSession.choose_faction("war")
	CampaignSession.auto_build_deck()
	CampaignSession.finish_build()
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	CampaignSession.run["node"] = 5
	CampaignSession.run["phase"] = "camp"
	CampaignSession.choose_camp_option("rest")
	assert_eq(CampaignSession.phase(), "remove")
	menu._navigate_to_phase()
	assert_true(_has_label(menu.body, "CAMP  /  REST"))
	var total := CampaignSession.collection_card_count()
	var deck_before: Array = CampaignSession.deck_card_ids()
	var reserve_only_id := ""
	for raw_id in CampaignSession.reserve_card_ids():
		if str(raw_id) not in deck_before:
			reserve_only_id = str(raw_id)
			break
	assert_ne(reserve_only_id, "")
	var views: Array = []
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), total, "the remove screen shows deck and reserve")
	var target: CardView = null
	for view in views:
		if str(view._data.get("id", "")) == reserve_only_id:
			target = view
			break
	assert_not_null(target)
	target.pressed.emit()
	assert_eq(CampaignSession.phase(), "remove", "camp rest needs a second removal")
	assert_eq(CampaignSession.collection_card_count(), total - 1)
	assert_eq(CampaignSession.deck_card_ids(), deck_before)
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	var target2: CardView = null
	for view in views:
		if str(view._data.get("id", "")) not in deck_before:
			target2 = view
			break
	assert_not_null(target2, "camp rest still lists reserve cards")
	if target2 != null:
		target2.pressed.emit()
		assert_eq(CampaignSession.phase(), "route")
		assert_eq(CampaignSession.collection_card_count(), total - 2)
		assert_eq(CampaignSession.deck_card_ids(), deck_before)
	remove_child(menu)
	menu.free()

# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_difficulty_and_help_controls_change_picker_state_and_route_summary() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._start_run()
	assert_eq(CampaignSession.phase(), "faction")
	var next_tier := _meta_button(menu.body, "tier_step", "1")
	var prev_tier := _meta_button(menu.body, "tier_step", "-1")
	assert_not_null(next_tier)
	assert_not_null(prev_tier)
	assert_true(prev_tier.disabled)
	assert_true(next_tier.disabled, "tier 1 is locked before the first clear")
	assert_true(_has_label(menu.body, "Standard rules: no modifiers."))
	assert_true(_has_label(menu.body, "Clear Standard to unlock Tier 1."))
	var crystal := _meta_button(menu.body, "help_option", CampaignSession.HELP_OPTION_CRYSTAL)
	assert_not_null(crystal)
	crystal.pressed.emit()
	assert_true(CampaignSession.help_option_enabled(CampaignSession.HELP_OPTION_CRYSTAL))
	assert_true(_has_label(menu.body, "Standard rules: no modifiers."))
	await get_tree().process_frame
	var pick_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(pick_size.y, 764.0, "faction picker with difficulty and help controls fits 1600x900")
	assert_lte(pick_size.x, 1400.0, "faction picker with controls fits the margins")
	var rest := _meta_button(menu.body, "help_option", CampaignSession.HELP_OPTION_REST)
	rest.pressed.emit()
	assert_true(CampaignSession.help_option_enabled(CampaignSession.HELP_OPTION_REST))
	CampaignSession.profile["highest_tier_unlocked"] = 5
	menu._show_faction_pick()
	assert_false(_meta_button(menu.body, "tier_step", "1").disabled)
	for _i in range(5):
		_meta_button(menu.body, "tier_step", "1").pressed.emit()
	assert_eq(CampaignSession.selected_tier(), 5)
	assert_true(_has_label(menu.body, "Tier 5: Total Assault"))
	assert_true(_has_label(menu.body, "All enemy deck creatures gain +1 HP"))
	assert_true(_has_label(menu.body, "Timed enemy powers start 1 round earlier"))
	assert_true(_meta_button(menu.body, "tier_step", "1").disabled)
	assert_false(_meta_button(menu.body, "tier_step", "-1").disabled)
	await get_tree().process_frame
	var tier5_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(tier5_size.y, 764.0, "tier 5 faction picker fits 1600x900")
	assert_lte(tier5_size.x, 1400.0, "tier 5 faction picker fits the margins")
	var war := _meta_button(menu.body, "choose_faction", "war")
	war.pressed.emit()
	assert_eq(CampaignSession.phase(), "faction")
	_meta_button(menu.body, "choose_faction", "fortune").pressed.emit()
	assert_eq(CampaignSession.phase(), "route")
	assert_true(_has_label(menu.body, "War + Fortune warband"))
	assert_true(_has_label(menu.body, "Tier 5: Total Assault  ·  Help: Crystal +1, Camp Rest +1"))
	assert_true(_has_label(menu.body, "Mixed deck +1"))
	CampaignSession.run["node"] = 8  # c4 elite, Ember Colossus or Lazydragon
	var c4_notes := {
		"Ember Colossus": "Tier 5: Flame Wave starts 1 round earlier.",
		"Lazydragon": "Tier 5: Plunder starts 1 round earlier.",
	}
	var seen_c4 := {}
	for seed_value in range(1, 256):
		CampaignSession.run["seed"] = seed_value
		var resolved: Dictionary = CampaignSession.current_node()
		var enemy_name := str(resolved.get("enemyName", ""))
		if not c4_notes.has(enemy_name) or seen_c4.has(enemy_name):
			continue
		seen_c4[enemy_name] = true
		menu._show_route()
		assert_true(
			_has_label(menu.body, str(c4_notes[enemy_name])),
			"c4 %s shows its tier shift note" % enemy_name
		)
		if seen_c4.size() == 2:
			break
	assert_eq(seen_c4.size(), 2, "c4 shows both authored route notes")
	await get_tree().process_frame
	var route_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(route_size.y, 764.0, "tier 5 route screen fits 1600x900")
	assert_lte(route_size.x, 1400.0, "tier 5 route screen fits the margins")
	CampaignSession.run["node"] = 17  # s3 elite, passive warding
	menu._show_route()
	assert_false(_has_label(menu.body, "starts 1 round earlier"), "warding never shows a shift note")
	CampaignSession.run["node"] = 9  # c5 boss, Verdant Tyrant overgrowth
	menu._show_route()
	assert_true(_has_label(menu.body, "Tier 5: Overgrowth reaches two Saplings 1 round earlier."))
	CampaignSession.run["tier"] = 0
	CampaignSession.run["help"] = {"crystal": true, "rest": true}
	CampaignSession.run["phase"] = "camp"
	CampaignSession.run["node"] = 5
	menu._show_camp()
	assert_true(_has_caption(menu.body, "Rest & remove 3 cards"))
	assert_true(_has_label(menu.body, "STARTING CRYSTALS  ·  5 each battle"))
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign menu setup and assertions
func test_card_explorer_home_button_greys_undiscovered_cards_and_inspects() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_home()
	var home_button := _find_caption(menu.body, "Card Explorer")
	assert_not_null(home_button, "home menu offers Card Explorer")
	var explorer := CardExplorer.new(CampaignSession.cards, CampaignSession.factions)
	var page_ids: Array = CardExplorer.page_ids(explorer.visible_ids(), 0, 5)
	var discovered_id := str(page_ids[0])
	assert_true(CampaignSession.discover_card(discovered_id))
	home_button.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "CARD EXPLORER"))
	assert_true(_has_label(menu.body, "DISCOVERED  1 / 454"))
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "explorer fits the 1600x900 window")
	assert_lte(menu.body.get_combined_minimum_size().x, 1400.0)
	var views: Array = []
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 5, "explorer pages one visible row of five cards")
	var scrolls: Array = menu.body.find_children("*", "ScrollContainer", true, false)
	assert_eq(scrolls.size(), 1)
	var scroll: ScrollContainer = scrolls[0]
	assert_lte(
		scroll.get_child(0).get_combined_minimum_size().y, scroll.custom_minimum_size.y,
		"the whole page row fits without an inner scroll")
	var saw_discovered := false
	var saw_greyed := false
	var discovered_paper := Color.BLACK
	var greyed_paper := Color.BLACK
	for view in views:
		assert_false(view.disabled, "explorer cards stay clickable")
		assert_almost_eq(view.modulate.v, 1.0, 0.001, "every card keeps full opacity")
		if str(view._data.get("id", "")) == discovered_id:
			assert_false(view.dimmed)
			discovered_paper = (view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
			saw_discovered = true
		else:
			assert_true(view.dimmed)
			greyed_paper = (view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
			assert_ne(view._title_label.get_theme_color("font_color"), Color("#382b22"), "undiscovered ink changes colour but stays dark")
			saw_greyed = true
	assert_true(saw_discovered and saw_greyed)
	assert_ne(discovered_paper, greyed_paper, "undiscovered cards use grey paper, not faded text")
	views[1].pressed.emit()
	assert_not_null(menu._detail_popup, "clicking an explorer card opens its details")
	var back := _find_caption(menu.body, "Main menu")
	assert_not_null(back)
	back.pressed.emit()
	assert_true(_has_caption(menu.body, "Card Explorer"))
	assert_true(_has_caption(menu.body, "New campaign"))
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign menu setup and assertions
func test_card_explorer_sort_filter_and_paging() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_card_explorer()
	await get_tree().process_frame
	var explorer := CardExplorer.new(CampaignSession.cards, CampaignSession.factions)
	var total := explorer.all_ids().size()
	var pages := CardExplorer.page_count(total, 5)
	assert_eq(total, 454)
	assert_true(_has_label(menu.body, "DISCOVERED  0 / 454"))
	var expected: Array = explorer.visible_ids()
	var views: Array = []
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 5)
	for i in range(views.size()):
		assert_eq(str(views[i]._data.get("id", "")), str(expected[i]), "faction sort page order")
	var prev := _meta_button(menu.body, "explorer_page", "prev")
	var next := _meta_button(menu.body, "explorer_page", "next")
	assert_not_null(prev)
	assert_not_null(next)
	assert_true(prev.disabled)
	assert_false(next.disabled)
	assert_true(_has_label(menu.body, "Page 1 / %d" % pages))
	next.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Page 2 / %d" % pages))
	prev = _meta_button(menu.body, "explorer_page", "prev")
	assert_false(prev.disabled)
	prev.pressed.emit()
	assert_true(_has_label(menu.body, "Page 1 / %d" % pages))
	menu._step_explorer_page(-1)
	assert_true(_has_label(menu.body, "Page 1 / %d" % pages), "paging clamps at the first page")
	var crystal := _meta_button(menu.body, "explorer_sort", "crystal")
	assert_not_null(crystal)
	crystal.pressed.emit()
	await get_tree().process_frame
	assert_eq(str(menu.explorer_sort), "crystal")
	explorer.set_sort(CardExplorer.SORT_CRYSTAL)
	expected = explorer.visible_ids()
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 5)
	for i in range(views.size()):
		assert_eq(str(views[i]._data.get("id", "")), str(expected[i]), "crystal sort page order")
	var war := _meta_button(menu.body, "explorer_filter", "war")
	assert_not_null(war)
	war.pressed.emit()
	await get_tree().process_frame
	assert_eq(str(menu.explorer_filter), "war")
	assert_eq(int(menu.explorer_page), 0)
	assert_true(_has_label(menu.body, "SHOWING  75 CARDS"))
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 5)
	for view in views:
		assert_true("war" in view._data.get("kind_list", []))
	var neutral := _meta_button(menu.body, "explorer_filter", "neutral")
	assert_not_null(neutral)
	neutral.pressed.emit()
	await get_tree().process_frame
	assert_eq(str(menu.explorer_filter), "neutral")
	assert_true(_has_label(menu.body, "SHOWING  75 CARDS"))
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	for view in views:
		assert_true("all" in view._data.get("kind_list", []))
	var dual := _meta_button(menu.body, "explorer_filter", "dual")
	assert_not_null(dual)
	dual.pressed.emit()
	await get_tree().process_frame
	assert_eq(str(menu.explorer_filter), "dual")
	assert_true(_has_label(menu.body, "SHOWING  10 CARDS"))
	assert_true(_has_label(menu.body, "Page 1 / 2"))
	assert_true((_meta_button(menu.body, "explorer_page", "prev") as Button).disabled)
	assert_false((_meta_button(menu.body, "explorer_page", "next") as Button).disabled)
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 5)
	for view in views:
		assert_gte((view._data.get("kind_list", []) as Array).size(), 2)
	(_meta_button(menu.body, "explorer_page", "next") as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Page 2 / 2"))
	assert_true((_meta_button(menu.body, "explorer_page", "next") as Button).disabled)
	views.clear()
	UiFixture.find_card_views(menu.body, views)
	assert_eq(views.size(), 5)
	menu._set_explorer_filter("bogus")
	assert_eq(str(menu.explorer_filter), "any")
	menu._set_explorer_sort("bogus")
	assert_eq(str(menu.explorer_sort), "faction")
	remove_child(menu)
	menu.free()


func test_card_view_dimmed_keeps_clicks_and_readable_text() -> void:
	var view = CardView.new()
	add_child(view)
	var sample := {
		"uid": "explorer_dim", "id": "110011", "name": "Dim Test",
		"type": "monster", "kind_list": ["war"], "cost": 2,
	}
	view.configure(sample, -1, false, true)
	assert_false(view.dimmed)
	assert_false(view.disabled)
	assert_almost_eq(view.modulate.v, 1.0, 0.001)
	var enabled_paper: Color = (view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	var enabled_ink: Color = view._title_label.get_theme_color("font_color")
	view.set_dimmed(true)
	assert_true(view.dimmed)
	assert_false(view.disabled)
	assert_almost_eq(view.modulate.v, 1.0, 0.001, "dimmed cards keep full opacity")
	var dimmed_paper: Color = (view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	var dimmed_ink: Color = view._title_label.get_theme_color("font_color")
	assert_ne(dimmed_paper, enabled_paper)
	assert_ne(dimmed_ink, enabled_ink)
	assert_gte(UiFixture.contrast_ratio(dimmed_ink, dimmed_paper), 4.5, "dimmed card title keeps readable contrast")
	assert_gte(UiFixture.contrast_ratio(view._description_label.get_theme_color("font_color"), dimmed_paper), 4.5, "dimmed card rules keep readable contrast")
	view.set_dimmed(false)
	assert_almost_eq(view.modulate.v, 1.0, 0.001)
	assert_eq((view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color, enabled_paper)
	view.configure(sample, -1, false, true, false)
	assert_almost_eq(view.modulate.v, 1.0, 0.001, "unaffordable card text stays full opacity")
	assert_ne((view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color, enabled_paper, "unaffordable card uses darker paper")
	view.configure(sample, -1, false, false, false)
	assert_true(view.disabled, "unplayable offer is disabled")
	assert_almost_eq(view.modulate.v, 1.0, 0.001, "disabled card text stays full opacity")
	var disabled_paper: Color = (view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	assert_gte(UiFixture.contrast_ratio(view._title_label.get_theme_color("font_color"), disabled_paper), 4.5, "disabled card title keeps readable contrast")
	assert_gte(UiFixture.contrast_ratio(view._description_label.get_theme_color("font_color"), disabled_paper), 4.5, "disabled card rules keep readable contrast")
	view.set_dimmed(true)
	assert_true(view.dimmed)
	assert_almost_eq(view.modulate.v, 1.0, 0.001, "undiscovered grey keeps full opacity")
	remove_child(view)
	view.free()


func test_title_action_disabled_palette_keeps_text_readable() -> void:
	assert_gte(UiFixture.contrast_ratio(TitleAction.DISABLED_INK, TitleAction.DISABLED_BASE), 4.5, "disabled title action ink contrasts with its fill")
	var button := TitleAction.new()
	button.caption = "Disabled"
	button.disabled = true
	add_child(button)
	await get_tree().process_frame
	assert_eq(button.modulate, Color.WHITE, "disabled title action does not fade the whole control")
	assert_true(button.flat)
	remove_child(button)
	button.free()


func test_campaign_screens_have_no_horizontal_overflow_at_130_ui_scale() -> void:
	var previous_scale := PlaybackSettings.load_ui_scale()
	var previous_factor := get_window().content_scale_factor
	PlaybackSettings.save_ui_scale(130)
	CampaignSession.run = {}
	var menu = CampaignMenu.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	await _settle_frames(4)
	assert_eq(PlaybackSettings.load_ui_scale(), 130)
	assert_almost_eq(get_window().content_scale_factor, 1.3, 0.001, "campaign menu applies the saved UI scale")
	assert_almost_eq(get_window().get_visible_rect().size.x, 1600.0 / 1.3, 1.0, "130% shrinks the campaign viewport")
	_assert_scale_width(menu, "home")
	var home_height: float = menu.body.get_combined_minimum_size().y
	var available_height: float = get_window().get_visible_rect().size.y - 2.0 * float(CampaignWidgets.page_top_margin(get_window().get_visible_rect().size.y))
	assert_lte(home_height, available_height + 0.5, "home fits the logical height at 130%")
	CampaignSession.new_run()
	CampaignSession.choose_primary_faction("war")
	CampaignSession.choose_secondary_faction("fortune")
	menu._show_home()
	await _settle_frames(3)
	_assert_scale_width(menu, "active-run home")
	var active_home_height: float = menu.body.get_combined_minimum_size().y
	assert_lte(active_home_height, available_height + 0.5, "active-run home fits the logical height at 130%")
	menu._open_boss_dossier()
	await _settle_frames(3)
	_assert_scale_width(menu, "boss dossier")
	menu._show_home()
	await _settle_frames(2)
	menu._show_card_explorer()
	await _settle_frames(3)
	_assert_scale_width(menu, "explorer")
	CampaignSession.new_run()
	menu._show_faction_pick()
	await _settle_frames(3)
	_assert_scale_width(menu, "first faction picker")
	CampaignSession.choose_primary_faction("war")
	menu._show_faction_pick()
	await _settle_frames(3)
	_assert_scale_width(menu, "second faction picker")
	CampaignSession.choose_secondary_faction("fortune")
	menu._show_route()
	await _settle_frames(3)
	_assert_scale_width(menu, "route")
	CampaignSession.run["node"] = 1
	menu._show_route()
	await _settle_frames(3)
	print("FORK130 body=", menu.body.get_combined_minimum_size(), " avail=", get_window().get_visible_rect().size.x - 2.0 * float(CampaignWidgets.page_side_margin(get_window().get_visible_rect().size.x)), " hbar=", menu._screen_scroll.get_h_scroll_bar().visible, " scrollx=", menu._screen_scroll.scroll_horizontal, " header=", menu.body.get_child(0).get_combined_minimum_size(), " bodyactual=", menu.body.size)
	_assert_scale_width(menu, "route with path fork")
	CampaignSession.run["node"] = 0
	menu._show_route()
	await _settle_frames(2)
	menu._open_deck_editor()
	await _settle_frames(3)
	_assert_scale_width(menu, "deck editor")
	CampaignSession.close_deck_editor()
	CampaignSession.run["phase"] = "camp"
	menu._show_camp()
	await _settle_frames(3)
	_assert_scale_width(menu, "camp")
	CampaignSession.run = {}
	CampaignSession.new_run()
	CampaignSession.choose_faction("nature")
	CampaignSession.finish_battle(true)
	menu._show_draft()
	await _settle_frames(3)
	_assert_scale_width(menu, "draft picker")
	menu._choose_draft_faction("chaos")
	await _settle_frames(3)
	_assert_scale_width(menu, "draft cards")
	CampaignSession.run["phase"] = "remove"
	menu._show_remove()
	await _settle_frames(3)
	_assert_scale_width(menu, "remove")
	menu.queue_free()
	await _settle_frames(2)
	CampaignSession.run = {}
	get_window().content_scale_factor = previous_factor
	PlaybackSettings.save_ui_scale(previous_scale)
	await get_tree().process_frame

# dup-ok: scenario test repeats standard campaign menu setup and assertions
func test_profile_home_button_shows_totals_and_run_history() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "home screen with Profile fits 1600x900")
	var profile_button := _find_caption(menu.body, "Profile")
	assert_not_null(profile_button, "home menu offers Profile")
	assert_true(_has_caption(menu.body, "Settings"))
	profile_button.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "PROFILE  /  RUN HISTORY"))
	assert_true(_has_label(menu.body, "WARBAND TITLE  ·  WANDERER"))
	assert_true(_has_label(menu.body, "First Light"))
	assert_true(_has_label(menu.body, "Five Banners"))
	assert_true(_has_label(menu.body, "Hydra Slayer"))
	assert_true(_has_label(menu.body, "0 / 1"))
	assert_true(_has_label(menu.body, "CLEARS  0   ·   DEFEATS  0   ·   ROUNDS  0   ·   CARDS DISCOVERED  0"))
	assert_true(_has_label(menu.body, "No finished runs yet. Finish or lose a battle to record it here."))
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "empty profile screen fits 1600x900")
	var back := _find_caption(menu.body, "Main menu")
	assert_not_null(back)
	back.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_caption(menu.body, "Profile"))
	# Play a lost run, then open Profile again to see the entry.
	CampaignSession.new_run()
	CampaignSession.choose_primary_faction("war")
	CampaignSession.choose_secondary_faction("fortune")
	CampaignSession.finish_battle(false, 6)
	profile_button = _find_caption(menu.body, "Profile")
	assert_not_null(profile_button)
	profile_button.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(
		menu.body,
		"CLEARS  0   ·   DEFEATS  1   ·   ROUNDS  6   ·   CARDS DISCOVERED  %d" % CampaignSession.discovered_card_count()))
	assert_true(_has_label(menu.body, "FAILED"))
	assert_true(_has_label(menu.body, "War + Fortune"))
	assert_true(_has_label(menu.body, "Starter deck"))
	assert_true(_has_label(menu.body, "Standard"))
	assert_true(_has_label(menu.body, "Forest Trail"))
	assert_true(_has_label(menu.body, "0 / 19"))
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "profile screen fits the 1600x900 window")
	assert_lte(menu.body.get_combined_minimum_size().x, 1400.0)
	var scrolls: Array = menu.body.find_children("*", "ScrollContainer", true, false)
	assert_eq(scrolls.size(), 1, "history list scrolls inside the profile screen")
	# Fill the history past the cap and check the scroll still fits.
	for _i in range(CampaignSession.MAX_RUN_HISTORY + 2):
		CampaignSession.new_run()
		CampaignSession.choose_faction("chaos")
		CampaignSession.finish_battle(false, 2)
	menu._show_profile()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "FAILED"))
	assert_true(_has_label(menu.body, "Chaos"))
	assert_eq(CampaignSession.run_history().size(), CampaignSession.MAX_RUN_HISTORY)
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "full history scroll fits 1600x900")
	assert_lte(menu.body.get_combined_minimum_size().x, 1400.0)
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_boss_dossier_home_button_browses_regions_powers_tips_and_cards() -> void:
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "home screen with Boss Dossier fits 1600x900")
	var dossier_button := _find_caption(menu.body, "Boss Dossier")
	assert_not_null(dossier_button, "home menu offers Boss Dossier")
	dossier_button.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "REGION BOSS DOSSIER"))
	assert_true(_has_label(menu.body, "Act I — Whispering Woods"))
	assert_true(_has_label(menu.body, "ENEMY ROSTER  ·  3 OPTIONS"))
	assert_true(_has_label(menu.body, "ELITE  ·  1 OPTION"))
	assert_true(_has_label(menu.body, "BOSS  ·  2 OPTIONS"))
	assert_true(_has_label(menu.body, "ELITE — Boarlord's Vanguard"))
	assert_true(_has_label(menu.body, "POWER  ·  Muster"))
	assert_true(_has_label(menu.body, "TIP  ·  Clear Beast Whelps fast. A full enemy board turns Muster into +1 attack for every enemy creature."))
	assert_true(_has_label(menu.body, "DECK  ·  Fixed deck · 8 creatures + 0 items"))
	var region_tabs: Array = []
	_find_meta(menu.body, "dossier_region", region_tabs)
	assert_eq(region_tabs.size(), 4, "dossier offers all four region tabs")
	var entry_nodes: Array = []
	_find_meta(menu.body, "dossier_entry", entry_nodes)
	assert_eq(entry_nodes.size(), 3, "Act I lists its elite and two boss options")
	var card_views: Array = []
	UiFixture.find_card_views(menu.body, card_views)
	assert_eq(card_views.size(), 3, "selected elite shows three key cards")
	card_views[0].pressed.emit()
	assert_not_null(menu._detail_popup, "clicking a dossier key card opens details")
	var hollow_entry := _meta_button(menu.body, "dossier_entry", "w5:0")
	assert_not_null(hollow_entry, "Act I dossier exposes Hollow King")
	hollow_entry.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "BOSS — His Hunger Unending"))
	assert_true(_has_label(menu.body, "NO SCRIPTED POWER"))
	assert_true(_has_label(menu.body, "RANDOM VARIANT 1 OF 2"))
	assert_true(_has_label(menu.body, "TIP  ·  No scripted power: trade cleanly and bring back-row attackers."))
	assert_true(_has_label(menu.body, "DECK  ·  Fixed deck · 8 creatures + 1 item"))
	card_views.clear()
	UiFixture.find_card_views(menu.body, card_views)
	assert_eq(card_views.size(), 3, "Hollow King shows three key cards")
	var boar_boss_entry := _meta_button(menu.body, "dossier_entry", "w5:1")
	assert_not_null(boar_boss_entry, "Act I dossier exposes Boarlord Gruff")
	boar_boss_entry.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "BOSS — Lord of the War-Camp"))
	assert_true(_has_label(menu.body, "POWER  ·  Muster"))
	assert_true(_has_label(menu.body, "RANDOM VARIANT 2 OF 2"))
	assert_true(_has_label(menu.body, "DECK  ·  Fixed deck · 8 creatures + 1 item"))
	card_views.clear()
	UiFixture.find_card_views(menu.body, card_views)
	assert_eq(card_views.size(), 3, "Boarlord Gruff shows three key cards")
	assert_eq(str(card_views[0]._data.get("id", "")), "140074", "Polar Lizard is Boarlord's first key card")
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "boss dossier fits 1600x900")
	assert_lte(menu.body.get_combined_minimum_size().x, 1400.0, "boss dossier fits the margins")
	var scrolls: Array = menu.body.find_children("*", "ScrollContainer", true, false)
	assert_eq(scrolls.size(), 1, "dossier content scrolls inside the page")
	var act3_tab := _meta_button(menu.body, "dossier_region", "act3")
	assert_not_null(act3_tab, "dossier offers the Act III tab")
	act3_tab.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Act III — Emberpeak"))
	assert_true(_has_label(menu.body, "ELITE  ·  3 OPTIONS"))
	assert_true(_has_label(menu.body, "BOSS  ·  1 OPTION"))
	var act3_entries: Array = []
	_find_meta(menu.body, "dossier_entry", act3_entries)
	assert_eq(act3_entries.size(), 4, "Act III lists three e4 variants and the boss")
	var act3_texts: Array = []
	for raw in act3_entries:
		act3_texts.append((raw as Button).text)
	assert_true("ELITE  ·  Red Dragon" in act3_texts, "Act III lists Red Dragon as an elite")
	assert_eq(act3_texts.size(), 4, "Act III has three Elites then one Boss")
	for elite_index in range(3):
		assert_true(str(act3_texts[elite_index]).begins_with("ELITE"), "Act III Elite entry %d comes first" % elite_index)
	assert_true(str(act3_texts[3]).begins_with("BOSS"), "Act III Boss entry comes after the Elites")
	var red_entry := _meta_button(menu.body, "dossier_entry", "e4:2")
	assert_not_null(red_entry, "dossier exposes Red Dragon")
	red_entry.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "ELITE — The Ashen Sky"))
	assert_true(_has_label(menu.body, "Inferno Roar"))
	assert_true(_has_label(menu.body, "RANDOM VARIANT 3 OF 3"))
	assert_true(_has_label(menu.body, "TIP  ·  End the fight before round 4"))
	card_views.clear()
	UiFixture.find_card_views(menu.body, card_views)
	assert_eq(card_views.size(), 3)
	assert_eq(str(card_views[0]._data.get("id", "")), "110094", "Red Dragon boss card is the first key card")
	var act4_tab := _meta_button(menu.body, "dossier_region", "act4")
	assert_not_null(act4_tab, "dossier offers the Act IV tab")
	act4_tab.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Act IV — Shadowspire"))
	assert_true(_has_label(menu.body, "ELITE  ·  6 OPTIONS"))
	assert_true(_has_label(menu.body, "BOSS  ·  1 OPTION"))
	var act4_entries: Array = []
	_find_meta(menu.body, "dossier_entry", act4_entries)
	assert_eq(act4_entries.size(), 7, "Act IV lists six s3 variants and the final boss")
	var names: Array = []
	for raw in act4_entries:
		names.append((raw as Button).text)
	for boss_name in ["Vault Sentinel", "Frosty", "Murble", "Fishmon", "Blue Dragon", "Archmage", "Fangmaster Vex"]:
		var found := false
		for text in names:
			if str(text).ends_with(boss_name):
				found = true
				break
		assert_true(found, "Act IV dossier names %s" % boss_name)
	var archmage_entry := _meta_button(menu.body, "dossier_entry", "s3:5")
	assert_not_null(archmage_entry, "dossier exposes Archmage")
	archmage_entry.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "ELITE — The Mirror Tower"))
	assert_true(_has_label(menu.body, "Arcane Ward"))
	assert_true(_has_label(menu.body, "RANDOM VARIANT 6 OF 6"))
	assert_true(_has_label(menu.body, "TIP  ·  Use many small attacks"))
	card_views.clear()
	UiFixture.find_card_views(menu.body, card_views)
	assert_eq(str(card_views[0]._data.get("id", "")), "130154", "Archmage boss card is the first key card")
	var back := _find_caption(menu.body, "Main menu")
	assert_not_null(back, "dossier opened from home returns to Main menu")
	back.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_caption(menu.body, "Boss Dossier"))
	remove_child(menu)
	menu.free()


# dup-ok: scenario test repeats standard campaign screen setup and assertions
func test_route_boss_dossier_button_opens_current_region_variant_and_returns() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["seed"] = 42
	CampaignSession.run["node"] = 13
	var resolved: Dictionary = CampaignSession.current_node()
	var enemy_name := str(resolved.get("enemyName", ""))
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_route()
	await get_tree().process_frame
	var route_size: Vector2 = menu.body.get_combined_minimum_size()
	assert_lte(route_size.y, 764.0, "route with dossier header fits 1600x900")
	assert_lte(route_size.x, 1400.0, "route with dossier header fits the margins")
	var open_button := _meta_button(menu.body, "boss_dossier", "open")
	assert_not_null(open_button, "route offers Boss Dossier")
	open_button.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "Act III — Emberpeak"))
	assert_true(_has_label(menu.body, enemy_name), "route dossier opens on the resolved elite")
	assert_true(_has_label(menu.body, "RANDOM VARIANT"))
	var back := _find_caption(menu.body, "Back to route")
	assert_not_null(back, "dossier opened from route returns to route")
	back.pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "CAMPAIGN  /  ROUTE  /  STEP 14 OF 19"))
	remove_child(menu)
	menu.free()


# dup-ok: route tests repeat the standard campaign setup and screen assertions
func test_route_fork_selector_switches_branch_and_updates_the_map() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["node"] = 1
	var menu = CampaignMenu.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	await get_tree().process_frame
	menu._show_route()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "CAMPAIGN  /  ROUTE  /  STEP 2 OF 19"))
	assert_true(_has_label(menu.body, "PATH FORK"))
	var forks: Array = []
	_find_meta(menu.body, "route_option", forks)
	assert_eq(forks.size(), 2, "fork step shows two route options")
	var fork_ids: Array = []
	for fork in forks:
		fork_ids.append(str(fork.get_meta("route_option")))
	assert_true("w2" in fork_ids and "w2b" in fork_ids)
	var alt_button := _meta_button(menu.body, "route_option", "w2b")
	assert_not_null(alt_button)
	alt_button.pressed.emit()
	await get_tree().process_frame
	assert_eq(str(CampaignSession.current_node().id), "w2b")
	assert_eq(str(CampaignSession.chosen_route_node_id(1)), "w2b")
	assert_eq(str(CampaignSession.encounter({}).get("battle_id", "")), "w2b")
	assert_true(_has_label(menu.body, "Briar Hollow"), "route header and map show the branch name")
	var route_map: Control = null
	for node in menu.body.find_children("*", "Control", true, false):
		if node.get_script() == RouteMap:
			route_map = node
			break
	assert_not_null(route_map, "route screen keeps its map")
	if route_map != null:
		assert_eq(str(route_map.current_id), "w2b", "map highlights the chosen branch")
		var map_names: Array = []
		for raw_node in route_map.nodes:
			map_names.append(str(raw_node.get("name", "")))
		assert_true("Briar Hollow" in map_names, "map seal uses the branch name")
		assert_true("Forest Trail" in map_names or "Wolfrun Trail" in map_names or map_names.size() == 4, "map keeps the act trail")
	var rebuilt_forks: Array = []
	_find_meta(menu.body, "route_option", rebuilt_forks)
	assert_eq(rebuilt_forks.size(), 2)
	var main_button := _meta_button(menu.body, "route_option", "w2")
	assert_not_null(main_button)
	main_button.pressed.emit()
	await get_tree().process_frame
	assert_eq(str(CampaignSession.current_node().id), "w2")
	var main_node: Dictionary = CampaignSession.current_node()
	assert_true(str(main_node.get("name", "")) in ["Wolfrun Trail", "Forest Trail"] or not str(main_node.get("name", "")).is_empty())
	await _settle_frames(3)
	_assert_scale_width(menu, "route with path fork")
	remove_child(menu)
	menu.free()


# dup-ok: camp tests repeat the standard reward screen setup and pick assertions
func test_camp_forge_screen_upgrades_a_card_and_fits() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["node"] = 5
	CampaignSession.run["phase"] = "camp"
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_route()
	await get_tree().process_frame
	var forge_button := _find_caption(menu.body, "Forge a card")
	assert_not_null(forge_button, "camp offers Forge")
	forge_button.pressed.emit()
	await get_tree().process_frame
	assert_eq(CampaignSession.phase(), "forge")
	assert_true(_has_label(menu.body, "INTERLUDE  /  FORGE"))
	assert_true(_has_label(menu.body, "Forge a card"))
	var views: Array = []
	UiFixture.find_card_views(menu.body, views)
	assert_gt(views.size(), 0, "forge lists owned cards")
	var target_view: CardView = views[0]
	var target_id := str(target_view._data.get("id", ""))
	var base_hp := int(CampaignSession.cards[target_id].get("hp", 0))
	var base_cost := int(CampaignSession.cards[target_id].get("cost", 0))
	assert_true(CampaignSession.can_upgrade_card(target_id))
	target_view.pressed.emit()
	await get_tree().process_frame
	assert_eq(CampaignSession.phase(), "route")
	assert_eq(CampaignSession.card_upgrade(target_id), 1)
	assert_eq(int(CampaignSession.card_for_display(target_id).get("hp", 0)), base_hp + CampaignSession.FORGED_HP_BONUS)
	assert_eq(int(CampaignSession.card_for_display(target_id).get("cost", 0)), maxi(0, base_cost - CampaignSession.FORGED_COST_DISCOUNT))
	assert_true(CampaignSession.encounter({}).get("player_upgrades", {}).has(target_id))
	# Left-clicking the forged card in View deck opens boosted details.
	var view_deck := _find_caption(menu.body, "View deck")
	assert_not_null(view_deck, "route offers View deck after forge")
	view_deck.pressed.emit()
	await get_tree().process_frame
	assert_not_null(menu._deck_popup, "View deck opens after forge")
	var deck_views: Array = []
	if menu._deck_popup != null:
		UiFixture.find_card_views(menu._deck_popup, deck_views)
	var target_deck_view: CardView = null
	for view in deck_views:
		if str(view._data.get("id", "")) == target_id:
			target_deck_view = view
			break
	assert_not_null(target_deck_view, "forged card appears in View deck")
	if target_deck_view != null:
		target_deck_view.pressed.emit()
		await get_tree().process_frame
		assert_not_null(menu._detail_popup, "clicking a forged card in View deck opens details")
		if menu._detail_popup != null:
			assert_eq(int(menu._detail_popup._preview._data.get("hp", 0)), base_hp + CampaignSession.FORGED_HP_BONUS, "View deck details show forged HP")
			assert_eq(int(menu._detail_popup._preview._data.get("cost", 0)), maxi(0, base_cost - CampaignSession.FORGED_COST_DISCOUNT), "View deck details show forged cost")
	# The next camp shows the forged card on the list and keeps it unselectable.
	CampaignSession.run["node"] = 10
	CampaignSession.run["phase"] = "camp"
	menu._show_route()
	await get_tree().process_frame
	_find_caption(menu.body, "Forge a card").pressed.emit()
	await get_tree().process_frame
	assert_true(_has_label(menu.body, "FORGED  ·  "), "forge screen lists forged cards")
	var second_views: Array = []
	UiFixture.find_card_views(menu.body, second_views)
	for view in second_views:
		assert_ne(str(view._data.get("id", "")), target_id, "forged card is not offered twice")
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "forge screen fits 1600x900")
	assert_lte(menu.body.get_combined_minimum_size().x, 1400.0, "forge screen fits the margins")
	var back := _find_caption(menu.body, "Back to camp")
	assert_not_null(back)
	back.pressed.emit()
	await get_tree().process_frame
	assert_eq(CampaignSession.phase(), "camp")
	menu._show_route()
	await get_tree().process_frame
	var panels: Array = []
	_find_meta(menu.body, "camp_option", panels)
	assert_eq(panels.size(), 4, "camp shows four rewards")
	assert_lte(menu.body.get_combined_minimum_size().y, 764.0, "four camp rewards fit 1600x900")
	assert_lte(menu.body.get_combined_minimum_size().x, 1400.0, "camp rewards fit the margins")
	remove_child(menu)
	menu.free()


# dup-ok: route tests repeat the standard campaign setup and screen assertions
func test_route_map_keeps_earlier_branch_history() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["node"] = 1
	assert_true(CampaignSession.choose_route_node("w2b"))
	CampaignSession.run["node"] = 2
	CampaignSession.run["phase"] = "route"
	var menu = CampaignMenu.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	await get_tree().process_frame
	menu._show_route()
	await get_tree().process_frame
	var route_map: Control = null
	for node in menu.body.find_children("*", "Control", true, false):
		if node.get_script() == RouteMap:
			route_map = node
			break
	assert_not_null(route_map, "route screen keeps its map")
	if route_map != null:
		var map_names: Array = []
		for raw_node in route_map.nodes:
			map_names.append(str(raw_node.get("name", "")))
		assert_true("Briar Hollow" in map_names, "earlier fork keeps its branch seal on the map")
		assert_true("w2b" in route_map.cleared_ids, "cleared trail uses the chosen branch id")
		assert_false("w2" in route_map.cleared_ids, "cleared trail does not mark the main node")
	remove_child(menu)
	menu.free()
