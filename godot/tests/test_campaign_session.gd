extends GutTest

## Campaign run lifecycle: faction starter pick, route progress, save/reload, retry.

const Session = preload("res://scripts/core/campaign_session.gd")
const Fixture = preload("res://tests/support.gd")
const TEST_SAVE := "user://shadow_road_test.json"

var session
var loaded: Dictionary


func before_each() -> void:
	loaded = Fixture.load_fixture()
	assert_true(loaded.ok)
	_delete_test_save()
	session = Session.new()
	session.save_path = TEST_SAVE
	add_child(session)
	assert_false(session.campaign.is_empty())
	assert_false(session.cards.is_empty())
	assert_eq(session.factions.size(), 5)


func after_each() -> void:
	if is_instance_valid(session):
		session.get_parent().remove_child(session)
		session.free()
	_delete_test_save()


func _delete_test_save() -> void:
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))


func _write_test_save(text: String) -> void:
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(text)
	file.close()


func test_faction_pick_route_progress_and_reload() -> void:
	session.new_run()
	assert_eq(str(session.run.get("phase", "")), "faction")
	assert_eq(str(session.run.get("faction", "")), "")
	assert_true(session.run.deck.monsters.is_empty())
	assert_true(session.run.deck.items.is_empty())
	assert_eq(session.battle_active, false)
	assert_true(FileAccess.file_exists(TEST_SAVE))
	assert_eq(session.save_error, "")
	# Unguessable ids are ignored while choosing a faction.
	session.choose_faction("not_a_faction")
	assert_eq(str(session.run.get("phase", "")), "faction")
	assert_true(session.run.deck.monsters.is_empty())
	assert_eq(str(session.faction_info("war").get("name", "")), "War")
	assert_true(session.faction_info("missing").is_empty())
	# Choosing a faction builds its full starter deck and first battle hand.
	session.choose_faction("war")
	assert_eq(str(session.run.get("phase", "")), "route")
	assert_eq(str(session.run.get("faction", "")), "war")
	assert_eq(session.run.deck.monsters.size(), 10)
	assert_eq(session.run.deck.items.size(), 7)
	assert_eq(session.run.opening_hand.monsters.size(), 2)
	assert_eq(session.run.opening_hand.items.size(), 2)
	for id in session.run.deck.monsters:
		var card: Dictionary = session.cards[str(id)]
		assert_eq(str(card.get("pool", "")), "player")
		assert_true("war" in card.get("kind_list", []))
	for id in session.run.opening_hand.monsters:
		assert_true(str(id) in session.run.deck.monsters)
	for id in session.run.opening_hand.items:
		assert_true(str(id) in session.run.deck.items)
	var chosen_deck: Dictionary = session.run.deck.duplicate(true)
	session.choose_faction("chaos")
	assert_eq(str(session.run.get("faction", "")), "war")
	assert_eq(session.run.deck, chosen_deck)

	# Reload the saved run in a fresh session object.
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	add_child(reloaded)
	assert_eq(int(reloaded.run.get("version", 0)), 1)
	assert_eq(str(reloaded.run.get("phase", "")), "route")
	assert_eq(str(reloaded.run.get("faction", "")), "war")
	assert_eq(reloaded.run.deck.monsters.size(), 10)
	assert_eq(reloaded.run.deck.items.size(), 7)
	assert_eq(reloaded.run.opening_hand.monsters.size(), 2)
	assert_false(reloaded.current_node().is_empty())
	assert_eq(str(reloaded.current_act().get("id", "")), "act1")
	assert_gte(reloaded.nodes().size(), 4)
	# Encounter inherits the saved deck and the node's opening hand.
	var base := {"enemy_deck": {"name": "x", "monsters": [], "items": []}}
	var enc: Dictionary = reloaded.encounter(base)
	var node: Dictionary = reloaded.current_node()
	assert_eq(str(enc.get("battle_id", "")), str(node.get("id", "")))
	assert_eq(str(enc.get("title", "")), str(node.get("name", "")))
	assert_eq(enc.player_deck.monsters.size(), 10)
	assert_true(enc.has("opening_hand"))
	assert_eq(enc.opening_hand.monsters.size(), 2)
	assert_false(enc.enemy_deck.monsters.is_empty())
	remove_child(reloaded)
	reloaded.free()

	# Losing marks the run failed without moving the node; retry returns to route.
	session.finish_battle(false)
	assert_eq(str(session.run.phase), "failed")
	assert_eq(session.battle_active, false)
	assert_eq(session.return_to_route, true)
	assert_eq(int(session.run.node), 0)
	session.retry_current()
	assert_eq(str(session.run.phase), "route")
	assert_eq(session.return_to_route, false)
	assert_eq(int(session.run.node), 0)

	# Winning opens the faction-led recruit draft, with no cards before a faction.
	var deck_size := 17
	session.finish_battle(true)
	assert_eq(int(session.run.node), 1)
	assert_eq(str(session.run.phase), "draft")
	assert_true(session.run.draft.is_empty())
	assert_eq(str(session.run.get("draft_faction", "")), "")
	assert_eq(session.battle_active, false)
	session.choose_draft_faction("not_a_faction")
	assert_true(session.run.draft.is_empty())
	session.choose_draft_faction("fortune")
	_assert_offers(session, "fortune")
	var fortune_offers: Array = session.run.draft.duplicate()
	session.choose_draft_faction("fortune")
	assert_eq(session.run.draft, fortune_offers, "offers are deterministic for the save")
	session.choose_recruit("not_in_draft")
	assert_eq(str(session.run.phase), "draft")
	assert_eq(str(session.run.draft_faction), "fortune")
	# Reloading mid-draft keeps the chosen faction and its three offers.
	var mid_draft = Session.new()
	mid_draft.save_path = TEST_SAVE
	add_child(mid_draft)
	assert_eq(str(mid_draft.run.get("phase", "")), "draft")
	assert_eq(str(mid_draft.run.get("draft_faction", "")), "fortune")
	assert_eq(mid_draft.run.draft, fortune_offers)
	remove_child(mid_draft)
	mid_draft.free()
	# Previewing another faction swaps all three offers to that faction.
	session.choose_draft_faction("chaos")
	_assert_offers(session, "chaos")
	var draft_pick := str(session.run.draft[0])
	session.choose_recruit(draft_pick)
	assert_eq(str(session.run.phase), "route")
	assert_true(session.run.draft.is_empty())
	assert_eq(str(session.run.get("draft_faction", "")), "")
	assert_eq(session.run.deck.monsters.size() + session.run.deck.items.size(), deck_size + 1)
	# Skipping a recruit still advances without adding a card.
	session.finish_battle(true)
	assert_eq(str(session.run.phase), "draft")
	assert_true(session.run.draft.is_empty())
	session.choose_draft_faction("nature")
	_assert_offers(session, "nature")
	var skipped_size: int = session.run.deck.monsters.size() + session.run.deck.items.size()
	session.choose_recruit("")
	assert_eq(str(session.run.phase), "remove")
	assert_true(session.run.draft.is_empty())
	assert_eq(str(session.run.get("draft_faction", "")), "")
	assert_eq(session.run.deck.monsters.size() + session.run.deck.items.size(), skipped_size)
	session.remove_card("not_in_deck")
	assert_eq(str(session.run.phase), "remove")
	var remove_id := str(session.run.deck.monsters[0])
	var monsters_before: int = session.run.deck.monsters.size()
	session.remove_card(remove_id)
	assert_eq(str(session.run.phase), "route")
	assert_eq(session.run.deck.monsters.size(), monsters_before - 1)
	assert_eq(session.run.deck.monsters.size() + session.run.deck.items.size(), skipped_size - 1)
	session.choose_recruit("anything")
	assert_eq(str(session.run.phase), "route")
	# Retrying is a no-op on a healthy route.
	session.retry_current()
	assert_eq(str(session.run.phase), "route")

	# Winning past the last node completes the campaign.
	var last_index: int = session.nodes().size() - 1
	session.run.node = last_index
	session.finish_battle(true)
	assert_eq(str(session.run.phase), "complete")
	assert_eq(int(session.run.node), session.nodes().size())
	assert_true(session.run.draft.is_empty())
	assert_eq(str(session.run.get("draft_faction", "")), "")
	assert_true(session.current_node().is_empty())
	assert_true(session.current_act().is_empty())
	assert_eq(session.encounter({"keep": true}), {"keep": true})


func _assert_offers(target, faction: String) -> void:
	assert_eq(str(target.run.get("draft_faction", "")), faction)
	var offers: Array = target.run.get("draft", [])
	assert_eq(offers.size(), 3)
	var seen := {}
	var has_monster := false
	var has_item := false
	for raw_id in offers:
		var id := str(raw_id)
		assert_false(seen.has(id), "offers must be distinct")
		seen[id] = true
		assert_true(target.cards.has(id))
		var card: Dictionary = target.cards[id]
		assert_eq(str(card.get("pool", "")), "player")
		assert_true(faction in card.get("kind_list", []), "%s must be a %s card" % [id, faction])
		if str(card.get("type", "")) == "monster":
			has_monster = true
		else:
			has_item = true
	assert_true(has_monster, "offers should include a creature")
	assert_true(has_item, "offers should include an item")


func test_draft_offers_follow_faction_mix_and_copy_limit() -> void:
	session.new_run()
	session.choose_faction("nature")
	session.finish_battle(true)
	session.choose_draft_faction("nature")
	_assert_offers(session, "nature")
	var first_offers: Array = session.run.draft.duplicate()
	session.choose_draft_faction("nature")
	assert_eq(session.run.draft, first_offers)
	session.choose_draft_faction("war")
	_assert_offers(session, "war")
	# A deck already holding two copies of every War card gets no offers.
	session.run.deck = {"monsters": [], "items": []}
	for raw_id in session.cards:
		var card: Dictionary = session.cards[raw_id]
		if card.get("pool") == "player" and "war" in card.get("kind_list", []):
			var pile := "monsters" if card.get("type") == "monster" else "items"
			session.run.deck[pile].append(str(raw_id))
			session.run.deck[pile].append(str(raw_id))
	session.choose_draft_faction("war")
	assert_eq(str(session.run.get("draft_faction", "")), "war")
	assert_true(session.run.draft.is_empty(), "never offer a third copy")
	session.choose_recruit("110011")
	assert_eq(str(session.run.phase), "draft")


func test_choose_faction_rejects_incomplete_starter() -> void:
	session.faction_by_id["broken"] = {
		"id": "broken", "name": "Broken", "starter": {"monsters": ["missing"], "items": []},
	}
	session.new_run()
	session.choose_faction("broken")
	assert_eq(str(session.run.get("phase", "")), "faction")
	assert_true(session.run.deck.monsters.is_empty())
	assert_true(session.run.deck.items.is_empty())
	# A truncated but otherwise valid starter is rejected too.
	var partial: Dictionary = session.faction_by_id["war"].duplicate(true)
	partial["id"] = "partial"
	partial["starter"]["monsters"] = partial["starter"]["monsters"].slice(0, 9)
	session.faction_by_id["partial"] = partial
	session.choose_faction("partial")
	assert_eq(str(session.run.get("phase", "")), "faction")
	assert_true(session.run.deck.monsters.is_empty())


func test_skip_recruit_deck_thinning_removes_items_and_can_be_cancelled() -> void:
	session.new_run()
	session.choose_faction("chaos")
	session.finish_battle(true)
	session.skip_recruit()
	assert_eq(str(session.run.phase), "remove")
	var items_before: int = session.run.deck.items.size()
	var item_id := str(session.run.deck.items[0])
	session.remove_card(item_id)
	assert_eq(str(session.run.phase), "route")
	assert_eq(session.run.deck.items.size(), items_before - 1)
	# Skipping via choose_recruit("") also opens thinning; cancelling keeps the deck.
	session.finish_battle(true)
	session.choose_draft_faction("war")
	var total_before: int = session.run.deck.monsters.size() + session.run.deck.items.size()
	session.choose_recruit("")
	assert_eq(str(session.run.phase), "remove")
	session.cancel_remove()
	assert_eq(str(session.run.phase), "route")
	assert_eq(session.run.deck.monsters.size() + session.run.deck.items.size(), total_before)
	# Phase guards ignore thinning calls outside the remove step.
	session.skip_recruit()
	assert_eq(str(session.run.phase), "route")
	session.remove_card("110011")
	assert_eq(str(session.run.phase), "route")
	session.cancel_remove()
	assert_eq(str(session.run.phase), "route")


func test_legacy_opening_save_restarts_at_faction_choice() -> void:
	_write_test_save(JSON.stringify({
		"version": 1, "seed": 42, "node": 0, "phase": "opening",
		"deck": {"monsters": ["110011"], "items": []},
		"draft": ["110011"],
		"opening_hand": {"monsters": ["110011"], "items": []},
		"opening_offers": ["110011"],
	}))
	var legacy = Session.new()
	legacy.save_path = TEST_SAVE
	add_child(legacy)
	assert_eq(str(legacy.run.get("phase", "")), "faction")
	assert_eq(str(legacy.run.get("faction", "")), "")
	assert_eq(int(legacy.run.get("seed", 0)), 42)
	assert_true(legacy.run.deck.monsters.is_empty())
	assert_true(legacy.run.deck.items.is_empty())
	assert_true(legacy.run.draft.is_empty())
	assert_false(legacy.run.has("opening_hand"))
	assert_false(legacy.run.has("opening_offers"))
	remove_child(legacy)
	legacy.free()

	# Older route saves keep their deck and gain the missing faction field.
	_write_test_save(JSON.stringify({
		"version": 1, "seed": 7, "node": 1, "phase": "route",
		"deck": {"monsters": ["110011"], "items": ["31001"]}, "draft": [],
	}))
	var route_save = Session.new()
	route_save.save_path = TEST_SAVE
	add_child(route_save)
	assert_eq(str(route_save.run.get("phase", "")), "route")
	assert_eq(str(route_save.run.get("faction", "")), "")
	assert_eq(str(route_save.run.get("draft_faction", "")), "")
	assert_eq(route_save.run.deck.monsters.size(), 1)
	remove_child(route_save)
	route_save.free()

	# Old all-faction draft saves reopen the faction picker with no stale cards.
	_write_test_save(JSON.stringify({
		"version": 1, "seed": 9, "node": 1, "phase": "draft",
		"deck": {"monsters": ["110011"], "items": []},
		"draft": ["110011", "120021", "130031"],
	}))
	var draft_save = Session.new()
	draft_save.save_path = TEST_SAVE
	add_child(draft_save)
	assert_eq(str(draft_save.run.get("phase", "")), "draft")
	assert_eq(str(draft_save.run.get("draft_faction", "")), "")
	assert_true(draft_save.run.draft.is_empty())
	draft_save.choose_draft_faction("fortune")
	_assert_offers(draft_save, "fortune")
	remove_child(draft_save)
	draft_save.free()


func test_save_failure_is_reported_and_cleared() -> void:
	session.save_path = "res://__missing_test_dir__/save.json"
	session.new_run()
	assert_ne(session.save_error, "")
	session.save_path = TEST_SAVE
	session.new_run()
	assert_eq(session.save_error, "")
	assert_true(FileAccess.file_exists(TEST_SAVE))
	session.choose_recruit("x")
	assert_eq(session.save_error, "")


func test_loader_ignores_wrong_version_and_broken_saves() -> void:
	_write_test_save("{\"version\": 99, \"deck\": {\"monsters\": [], \"items\": []}}")
	var wrong = Session.new()
	wrong.save_path = TEST_SAVE
	add_child(wrong)
	assert_true(wrong.run.is_empty())
	remove_child(wrong)
	wrong.free()
	# A JSON array is valid JSON but not a saved run dictionary.
	_write_test_save("[1, 2, 3]")
	var broken = Session.new()
	broken.save_path = TEST_SAVE
	add_child(broken)
	assert_true(broken.run.is_empty())
	assert_false(broken.current_node().is_empty())
	remove_child(broken)
	broken.free()


func test_missing_campaign_file_and_missing_card_ids() -> void:
	var empty = Session.new()
	empty.save_path = TEST_SAVE
	add_child(empty)
	assert_false(empty.campaign.is_empty())
	assert_eq(empty._read("res://data/__no_such_file__.json"), {})
	# Encounter falls back to the base setup when a node names unknown cards.
	empty.run = {"seed": 11, "node": 0, "deck": {"monsters": [], "items": []}}
	var node := {"pool": {"lvMin": 1, "lvMax": 3, "kinds": [], "size": 4, "itemCount": 2}}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var deck: Dictionary = empty._enemy_deck(node, rng)
	assert_true(deck.monsters.is_empty())
	# Without a matching kind pool no monsters are picked, but item fallback still fills.
	assert_eq(deck.items.size(), 2)
	remove_child(empty)
	empty.free()
