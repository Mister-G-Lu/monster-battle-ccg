extends GutTest

## Campaign run lifecycle: faction starter pick, route progress, save/reload, retry.

const Session = preload("res://scripts/core/campaign_session.gd")
const RunLog = preload("res://scripts/core/campaign_run_log.gd")
const Fixture = preload("res://tests/support/support.gd")
const TEST_SAVE := "user://shadow_road_test.json"
const TEST_LOG := "user://shadow_road_test_log.json"

var session
var loaded: Dictionary


func before_each() -> void:
	loaded = Fixture.load_fixture()
	assert_true(loaded.ok)
	Fixture.delete_user_file(TEST_SAVE)
	Fixture.delete_user_file(TEST_LOG)
	session = Session.new()
	session.save_path = TEST_SAVE
	session.run_log_path = TEST_LOG
	add_child(session)
	assert_false(session.campaign.is_empty())
	assert_false(session.cards.is_empty())
	assert_eq(session.factions.size(), 5)


func after_each() -> void:
	if is_instance_valid(session):
		session.get_parent().remove_child(session)
		session.free()
	Fixture.delete_user_file(TEST_SAVE)
	Fixture.delete_user_file(TEST_LOG)


func _write_test_save(text: String) -> void:
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(text)
	file.close()


## Public-flow helper: win Act I through the normal draft and camp rules.
func _reach_act_two_camp() -> void:
	session.new_run()
	session.choose_faction("war")
	for _i in range(4):
		session.finish_battle(true, 1)
		session.choose_draft_faction("war")
		session.decline_reward()
	session.finish_battle(true, 11)
	assert_eq(int(session.run.node), 5)
	assert_eq(session.phase(), "draft")
	session.choose_draft_faction("war")
	session.choose_recruit(str(session.run.draft[0]))
	assert_eq(session.phase(), "camp")


func test_battle_seed_is_stable_and_shared() -> void:
	assert_eq(Session.battle_seed(1000, 0), 1000)
	assert_eq(Session.battle_seed(1000, 3), 4027)
	assert_eq(Session.BATTLE_SEED_STRIDE, 1009)


func test_run_log_persists_current_run_and_resets_on_new_run() -> void:
	session.new_run()
	assert_true(FileAccess.file_exists(TEST_LOG))
	var first_seed := int(session.run.seed)
	session.choose_faction("war")
	session.finish_battle(false, 6)
	assert_eq(str(session.run.phase), "failed")
	session.retry_current()
	session.finish_battle(true, 9)
	session.choose_draft_faction("war")
	var pick := str(session.run.draft[0])
	session.choose_recruit(pick)
	var log: Dictionary = session.run_log
	assert_eq(int(log.version), 1)
	assert_eq(str(log.faction), "war")
	assert_eq(int(log.run_seed), first_seed)
	assert_eq(log.entries.size(), 3)
	assert_eq(str(log.entries[0].event), "battle")
	assert_eq(str(log.entries[0].node_id), "w1")
	assert_eq(bool(log.entries[0].won), false)
	assert_eq(int(log.entries[0].rounds), 6)
	assert_eq(bool(log.entries[1].won), true)
	assert_eq(int(log.entries[1].rounds), 9)
	assert_eq(str(log.entries[2].event), "recruit")
	assert_eq(str(log.entries[2].card), pick)
	assert_eq(str(log.entries[2].source), "victory")
	assert_eq(int(log.entries[2].node), 0)
	# The active log is capped so a long run cannot grow without bound.
	for index in range(session.MAX_RUN_LOG_ENTRIES + 3):
		session.log_run_event({"event": "test", "index": index})
	assert_eq(session.run_log.entries.size(), session.MAX_RUN_LOG_ENTRIES)
	assert_eq(str(session.run_log.entries[session.MAX_RUN_LOG_ENTRIES - 1].event), "test")
	# A fresh session reloads the persisted log for the current run.
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.run_log_path = TEST_LOG
	add_child(reloaded)
	assert_eq(int(reloaded.run_log.version), 1)
	assert_eq(reloaded.run_log.entries.size(), session.MAX_RUN_LOG_ENTRIES)
	remove_child(reloaded)
	reloaded.free()
	# Starting a new run deletes the old log file and writes a fresh one.
	session.new_run()
	assert_eq(session.run_log.entries.size(), 0)
	assert_eq(int(session.run_log.run_seed), int(session.run.seed))
	assert_eq(str(session.run_log.faction), "")
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(TEST_LOG))
	assert_true(parsed is Dictionary)
	assert_eq(int(parsed.entries.size()), 0)
	# An unwritable log path is ignored without breaking the run.
	session.run_log_path = "res://__missing_test_dir__/log.json"
	session.new_run()
	assert_true(session.run_log.entries.is_empty())


func test_run_log_helper_filters_bad_files_and_bounds_entries() -> void:
	var store = RunLog.new()
	store.path = TEST_LOG
	assert_true(store.load_log().is_empty(), "missing file loads as empty")
	var file := FileAccess.open(TEST_LOG, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("{broken")
	file.close()
	assert_true(store.load_log().is_empty(), "broken JSON is ignored")
	file = FileAccess.open(TEST_LOG, FileAccess.WRITE)
	# dup-ok: repeated invalid-log fixture write
	file.store_string("[]")
	file.close()
	assert_true(store.load_log().is_empty(), "non-dictionary log is ignored")
	file = FileAccess.open(TEST_LOG, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 99, "entries": []}))
	file.close()
	assert_true(store.load_log().is_empty(), "wrong version is ignored")
	var log := {}
	var run := {"seed": 77, "faction": "chaos"}
	store.reset_log(log, run)
	assert_true(FileAccess.file_exists(TEST_LOG), "reset creates the log file")
	assert_eq(int(log.version), RunLog.VERSION)
	assert_eq(int(log.run_seed), 77)
	assert_eq(str(log.faction), "chaos")
	assert_true(log.started_at is String and not str(log.started_at).is_empty())
	assert_true(log.entries.is_empty())
	assert_eq(store.load_log().entries.size(), 0, "saved log reloads")
	for index in range(RunLog.MAX_ENTRIES + 2):
		store.append_event(log, {"event": "probe", "index": index}, run)
	assert_eq(log.entries.size(), RunLog.MAX_ENTRIES, "cap drops the oldest entries")
	assert_eq(int(log.entries[0].index), 2)
	store.ensure_log(log, run)
	assert_eq(log.entries.size(), RunLog.MAX_ENTRIES, "valid log is kept")
	store.set_faction(log, run, "war")
	assert_eq(str(store.load_log().faction), "war")
	var reset_target := {"version": 1, "entries": [{"event": "old"}], "faction": "nature"}
	store.reset_log(reset_target, run)
	assert_eq(str(reset_target.faction), "chaos", "reset replaces old contents in place")
	assert_true(reset_target.entries.is_empty())
	# An invalid log is rebuilt in place before appending.
	var rebuilt := {"version": 0}
	store.ensure_log(rebuilt, run)
	assert_eq(int(rebuilt.version), RunLog.VERSION)
	assert_true(rebuilt.entries.is_empty())
	store.path = "res://__missing_test_dir__/log.json"
	assert_false(store.write_log(log), "unwritable path reports failure")
	store.reset_log(log, run)
	assert_true(log.entries.is_empty(), "reset still replaces in-memory log")


func test_decline_reward_and_open_bonus_draft_public_helpers() -> void:
	session.new_run()
	assert_eq(session.phase(), "faction")
	session.decline_reward()
	assert_eq(session.phase(), "faction", "decline ignores non-draft phases")
	assert_false(session.open_bonus_draft(), "bonus draft needs route or camp")
	session.choose_faction("war")
	assert_eq(session.phase(), "route")
	session.decline_reward()
	assert_eq(session.phase(), "route", "nothing to decline on the route")
	assert_true(session.open_bonus_draft())
	assert_eq(session.phase(), "draft")
	assert_true(session.run.draft.is_empty())
	assert_false(session.open_bonus_draft(), "bonus draft cannot replace an open draft")
	session.decline_reward()
	assert_eq(session.phase(), "route")
	# A victory draft can be declined without adding a card.
	session.finish_battle(true, 4)
	var deck_before: int = session.deck_card_count()
	session.decline_reward()
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_count(), deck_before)
	assert_eq(str(session.run_log.entries[session.run_log.entries.size() - 1].event), "battle")
	# Extra picks reopen the draft and return to the route.
	session.finish_battle(true, 5)
	session.choose_draft_faction("war")
	session.choose_recruit(str(session.run.draft[0]))
	var after_pick: int = session.deck_card_count()
	assert_true(session.open_bonus_draft())
	session.choose_draft_faction("balance")
	session.choose_recruit(str(session.run.draft[0]))
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_count(), after_pick + 1)
	# Backing out of an empty bonus draft also closes the draft cleanly.
	assert_true(session.open_bonus_draft())
	assert_true(session.run.draft.is_empty())
	session.decline_reward()
	assert_eq(session.phase(), "route")


func test_camp_boundaries_offer_rest_recruit_and_crystal_boons() -> void:
	session.new_run()
	session.choose_faction("war")
	assert_false(session.camp_due_after_reward())
	for index in [5, 10, 15]:
		assert_true(session.camp_after_node(index))
	assert_false(session.camp_after_node(4))
	assert_false(session.camp_after_node(99))
	# Winning the Act I boss reaches the first node of Act II after the recruit.
	_reach_act_two_camp()
	assert_eq(session.current_act().get("id", ""), "act2")
	assert_eq(int(session.run.node), 5)
	assert_eq(int(session.encounter({}).get("player_crystal_bonus", -1)), 0)
	session.choose_camp_option("bogus")
	assert_eq(session.phase(), "camp")
	# Rest: cancelling goes back to camp; two removals finish the camp.
	session.choose_camp_option("rest")
	assert_eq(session.phase(), "remove")
	assert_eq(str(session.run.remove_source), "camp")
	assert_eq(session.camp_rest_remaining(), 2)
	session.cancel_remove()
	assert_eq(session.phase(), "camp")
	assert_eq(session.camp_rest_remaining(), 0)
	session.choose_camp_option("rest")
	var rest_size: int = session.deck_card_count()
	session.remove_card(str(session.run.deck.monsters[0]))
	assert_eq(session.phase(), "remove")
	assert_eq(session.camp_rest_remaining(), 1)
	assert_eq(session.deck_card_count(), rest_size - 1)
	session.remove_card(str(session.run.deck.monsters[0]))
	assert_eq(session.phase(), "route")
	assert_eq(int(session.run.node), 5)
	assert_eq(session.camp_rest_remaining(), 0)
	assert_eq(session.deck_card_count(), rest_size - 2)
	var rest_log: Dictionary = session.run_log.entries[session.run_log.entries.size() - 1]
	assert_eq(str(rest_log.event), "camp")
	assert_eq(str(rest_log.option), "rest")
	assert_eq(int(rest_log.node), 4)
	# Recruit camp draft: backing out returns to camp; a pick adds one card.
	_reach_act_two_camp()
	session.choose_camp_option("recruit")
	assert_eq(session.phase(), "draft")
	assert_eq(str(session.run.draft_source), "camp")
	session.choose_draft_faction("nature")
	session.choose_recruit("")
	assert_eq(session.phase(), "camp")
	assert_eq(str(session.run.draft_source), "")
	session.choose_camp_option("recruit")
	session.choose_draft_faction("nature")
	var camp_pick := str(session.run.draft[0])
	var recruit_size: int = session.deck_card_count()
	session.choose_recruit(camp_pick)
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_count(), recruit_size + 1)
	# Crystal boon persists in run state and reaches the encounter setup.
	_reach_act_two_camp()
	session.choose_camp_option("crystal")
	assert_eq(session.phase(), "route")
	assert_eq(int(session.run.boons.start_crystals), 1)
	assert_eq(int(session.encounter({}).get("player_crystal_bonus", 0)), 1)
	# A run with missing boon data rebuilds the dictionary before adding one.
	_reach_act_two_camp()
	session.run.erase("boons")
	session.choose_camp_option("crystal")
	assert_eq(int(session.run.boons.get("start_crystals", 0)), 1)


func test_rest_backing_out_after_removal_commits_the_camp_reward() -> void:
	session.new_run()
	session.choose_faction("war")
	_reach_act_two_camp()
	session.choose_camp_option("rest")
	var before: int = session.deck_card_count()
	session.remove_card(str(session.deck_card_ids()[0]))
	assert_true(session.camp_rest_touched())
	session.cancel_remove()
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_count(), before - 1)
	assert_eq(session.camp_rest_remaining(), 0)
	assert_eq(session.starting_crystal_bonus(), 0)
	session.choose_camp_option("crystal")
	assert_eq(session.starting_crystal_bonus(), 0, "a finished camp cannot grant a second boon")
	var last: Dictionary = session.run_log.entries[session.run_log.entries.size() - 1]
	assert_eq(str(last.get("event", "")), "camp")
	assert_eq(str(last.get("option", "")), "rest")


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
		var kinds: Array = card.get("kind_list", [])
		assert_true(faction in kinds or "all" in kinds, "%s must be a %s or neutral card" % [id, faction])
		if "all" in kinds:
			assert_true(str(card.get("type", "")) in ["armor", "equip"], "neutral offers are gear")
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


func test_neutral_items_appear_as_shared_third_offer_and_can_be_recruited() -> void:
	session.new_run()
	session.choose_faction("war")
	session.finish_battle(true, 1)
	assert_eq(int(session.run.node), 1)
	assert_false(session.neutral_draft_due(1), "first draft is pure faction offers")
	assert_false(session.neutral_draft_due(2))
	assert_true(session.neutral_draft_due(3), "third draft offers neutral gear")
	assert_false(session.neutral_draft_due(4))
	assert_true(session.neutral_draft_due(8))
	assert_true(session.neutral_draft_due(13))
	assert_true(session.neutral_draft_due(18))
	assert_false(session.neutral_draft_due(22), "only every fifth node is a neutral beat")
	var off_cadence_has_neutral := false
	for raw_id in session.draft_offers_for("war"):
		if "all" in session.cards[str(raw_id)].get("kind_list", []):
			off_cadence_has_neutral = true
	assert_false(off_cadence_has_neutral, "no neutral gear on a non-cadence node")
	session.decline_reward()
	assert_eq(session.phase(), "route")
	session.finish_battle(true, 1)
	session.decline_reward()
	assert_eq(int(session.run.node), 2)
	session.finish_battle(true, 1)
	assert_eq(int(session.run.node), 3)
	assert_eq(session.phase(), "draft")
	var neutral_id := ""
	for raw_id in session.draft_offers_for("war"):
		if "all" in session.cards[str(raw_id)].get("kind_list", []):
			neutral_id = str(raw_id)
			break
	assert_false(neutral_id.is_empty(), "cadence node offers shared neutral gear")
	# A third copy of a neutral gear card is never offered.
	session.run.deck.items.append(neutral_id)
	session.run.deck.items.append(neutral_id)
	assert_false(neutral_id in session.draft_offers_for("war"), "neutral copy limit applies")
	session.run.deck.items.resize(session.run.deck.items.size() - 2)
	for faction_id in ["war", "fortune", "balance", "nature", "chaos"]:
		var offers: Array = session.draft_offers_for(str(faction_id))
		assert_eq(offers.size(), 3)
		assert_true(neutral_id in offers, "%s preview shares the neutral card" % str(faction_id))
	assert_true(session.run.draft.is_empty())
	session.choose_draft_faction("war")
	assert_true(neutral_id in session.run.draft)
	var items_before: int = session.run.deck.items.size()
	session.choose_recruit(neutral_id)
	assert_eq(session.run.deck.items.size(), items_before + 1)
	assert_eq(str(session.run.phase), "route")
	assert_eq(str(session.run.get("draft_faction", "")), "")


func test_enemy_pool_skips_tokens_bosses_and_rulebreakers() -> void:
	session.new_run()
	assert_eq(int(session.cards["21901"].get("flags", 1)), 0, "Vibranium Armor is marked flags=0")
	var seen_pool_nodes := 0
	for node in session.nodes():
		var pool: Dictionary = node.get("pool", {})
		if pool.is_empty():
			continue
		seen_pool_nodes += 1
		var rng := RandomNumberGenerator.new()
		for seed_value in range(24):
			rng.seed = 9000 + seed_value * 131
			var deck: Dictionary = session.enemy_deck_for(node, rng)
			for raw_id in deck.monsters:
				var card: Dictionary = session.cards[str(raw_id)]
				assert_false(bool(card.get("token", false)), "token %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
				assert_ne(int(card.get("flags", 1)), 0, "boss card %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
			for raw_id in deck.items:
				var card: Dictionary = session.cards[str(raw_id)]
				assert_ne(int(card.get("flags", 1)), 0, "rule-breaker %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
				assert_true(str(raw_id) != "21901", "Vibranium Armor must stay out of pools")
				assert_true(str(card.get("type", "")) in ["equip", "armor", "consume"])
	assert_gt(seen_pool_nodes, 0)


func test_every_enemy_equipment_card_is_reachable() -> void:
	session.new_run()
	var fixed := {}
	var pool_nodes: Array = []
	for node in session.nodes():
		for raw_id in node.get("deckIds", []):
			var id := str(int(raw_id)) if raw_id is float or raw_id is int else str(raw_id)
			fixed[id] = true
		if not (node.get("pool", {}) as Dictionary).is_empty():
			pool_nodes.append(node)
	var unreachable: Array = []
	for raw_id in session.cards:
		var card: Dictionary = session.cards[raw_id]
		if card.get("pool") != "enemy" or not (str(card.get("type", "")) in ["equip", "armor"]):
			continue
		if fixed.has(str(raw_id)):
			continue
		var reachable := false
		for node in pool_nodes:
			var pool: Dictionary = node["pool"]
			if int(card.get("level", 1)) <= int(pool.get("itemMaxLevel", 999)) 				and int(card.get("cost", 0)) <= int(pool.get("itemMaxCost", 999)) 				and Session.item_fits_kinds(card, pool.get("kinds", [])):
				reachable = true
				break
		if not reachable:
			unreachable.append(str(raw_id))
	assert_true(unreachable.is_empty(), "unreachable enemy equipment: %s" % str(unreachable))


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
	# An old save in a remove step without a recorded source logs as a victory reward.
	_write_test_save(JSON.stringify({
		"version": 1, "seed": 5, "node": 2, "phase": "remove",
		"faction": "chaos", "deck": session.run.get("deck", {}).duplicate(true),
		"remove_source": "",
	}))
	var legacy = Session.new()
	legacy.save_path = TEST_SAVE
	legacy.run_log_path = TEST_LOG
	add_child(legacy)
	var fallback_id := str(legacy.run.get("deck", {}).get("monsters", [])[0])
	var log_before: int = legacy.run_log.entries.size()
	legacy.remove_card(fallback_id)
	assert_eq(legacy.phase(), "route")
	assert_eq(legacy.run_log.entries.size(), log_before + 1)
	assert_eq(str(legacy.run_log.entries[log_before].event), "remove")
	assert_eq(str(legacy.run_log.entries[log_before].source), "victory")
	assert_eq(int(legacy.run_log.entries[log_before].node), 1)
	remove_child(legacy)
	legacy.free()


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
	var deck: Dictionary = empty.enemy_deck_for(node, rng)
	assert_true(deck.monsters.is_empty())
	# Without a matching kind pool no monsters are picked, but item fallback still fills.
	assert_eq(deck.items.size(), 2)
	remove_child(empty)
	empty.free()
