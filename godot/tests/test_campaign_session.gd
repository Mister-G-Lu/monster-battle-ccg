extends GutTest

## Campaign run lifecycle: opening draft, route progress, save/reload, retry.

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


func _starter_from_campaign() -> Dictionary:
	var monsters: Array = []
	var items: Array = []
	for raw in session.campaign.get("starterCollection", []):
		var id := str(int(raw))
		if not session.cards.has(id):
			continue
		if str(session.cards[id].get("type", "")) == "monster":
			monsters.append(id)
		else:
			items.append(id)
	return {"monsters": monsters, "items": items}


func test_opening_draft_route_progress_and_reload() -> void:
	var starter := _starter_from_campaign()
	assert_gte(starter.monsters.size(), 4)
	assert_gte(starter.items.size(), 4)
	session.new_run(starter)
	assert_eq(str(session.run.get("phase", "")), "opening")
	assert_eq(session.opening_step(), 0)
	assert_eq(session.run.opening_offers.size(), 3)
	assert_eq(session.run.deck.monsters.size(), starter.monsters.size() - Session.OPENING_MONSTERS)
	assert_eq(session.run.deck.items.size(), starter.items.size() - Session.OPENING_ITEMS)
	assert_eq(session.battle_active, false)
	assert_true(FileAccess.file_exists(TEST_SAVE))
	assert_eq(session.save_error, "")
	# Unguessable ids and repeated phases are ignored.
	session.choose_opening("not_a_card")
	assert_eq(session.opening_step(), 0)
	# Four picks finish the opening draft: two creatures, then two items.
	for step in range(4):
		var offer := str(session.run.opening_offers[0])
		var monsters_before: int = session.run.deck.monsters.size()
		var items_before: int = session.run.deck.items.size()
		var expected_monster: bool = step < Session.OPENING_MONSTERS
		session.choose_opening(offer)
		assert_eq(session.opening_step(), step + 1)
		if expected_monster:
			assert_eq(session.run.deck.monsters.size(), monsters_before + 1)
			assert_true(offer in session.run.deck.monsters)
			assert_true(offer in session.run.opening_hand.monsters)
		else:
			assert_eq(session.run.deck.items.size(), items_before + 1)
			assert_true(offer in session.run.deck.items)
			assert_true(offer in session.run.opening_hand.items)
	assert_eq(str(session.run.phase), "route")
	assert_true(session.run.opening_offers.is_empty())
	var deck_size: int = session.run.deck.monsters.size() + session.run.deck.items.size()
	session.choose_opening("anything")
	assert_eq(session.opening_step(), 4)

	# Reload the saved run in a fresh session object.
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	add_child(reloaded)
	assert_eq(int(reloaded.run.get("version", 0)), 1)
	assert_eq(str(reloaded.run.get("phase", "")), "route")
	assert_eq(reloaded.run.deck.monsters.size(), session.run.deck.monsters.size())
	assert_eq(reloaded.run.deck.items.size(), session.run.deck.items.size())
	assert_false(reloaded.current_node().is_empty())
	assert_eq(str(reloaded.current_act().get("id", "")), "act1")
	assert_gte(reloaded.nodes().size(), 4)
	# Encounter inherits the saved deck and the node's opening hand.
	var base := {"enemy_deck": {"name": "x", "monsters": [], "items": []}}
	var enc: Dictionary = reloaded.encounter(base)
	var node: Dictionary = reloaded.current_node()
	assert_eq(str(enc.get("battle_id", "")), str(node.get("id", "")))
	assert_eq(str(enc.get("title", "")), str(node.get("name", "")))
	assert_eq(enc.player_deck.monsters.size(), reloaded.run.deck.monsters.size())
	assert_true(enc.has("opening_hand"))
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

	# Winning drafts a recruit; a bad pick is ignored, a real pick joins the deck.
	session.finish_battle(true)
	assert_eq(int(session.run.node), 1)
	assert_eq(str(session.run.phase), "draft")
	assert_eq(session.run.draft.size(), 3)
	assert_eq(session.battle_active, false)
	var draft_pick := str(session.run.draft[0])
	session.choose_recruit("not_in_draft")
	assert_eq(str(session.run.phase), "draft")
	session.choose_recruit(draft_pick)
	assert_eq(str(session.run.phase), "route")
	assert_true(session.run.draft.is_empty())
	assert_eq(session.run.deck.monsters.size() + session.run.deck.items.size(), deck_size + 1)
	# Skipping a recruit still advances without adding a card.
	session.finish_battle(true)
	assert_eq(str(session.run.phase), "draft")
	var skipped_size: int = session.run.deck.monsters.size() + session.run.deck.items.size()
	session.choose_recruit("")
	assert_eq(str(session.run.phase), "route")
	assert_eq(session.run.deck.monsters.size() + session.run.deck.items.size(), skipped_size)
	# Retrying is a no-op on a healthy route.
	session.retry_current()
	assert_eq(str(session.run.phase), "route")

	# Winning past the last node completes the campaign.
	var last_index: int = session.nodes().size() - 1
	session.run.node = last_index
	session.finish_battle(true)
	assert_eq(str(session.run.phase), "complete")
	assert_eq(int(session.run.node), session.nodes().size())
	assert_true(session.current_node().is_empty())
	assert_true(session.current_act().is_empty())
	assert_eq(session.encounter({"keep": true}), {"keep": true})


func test_save_failure_is_reported_and_cleared() -> void:
	var starter := _starter_from_campaign()
	session.save_path = "res://__missing_test_dir__/save.json"
	session.new_run(starter)
	assert_ne(session.save_error, "")
	session.save_path = TEST_SAVE
	session.new_run(starter)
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
