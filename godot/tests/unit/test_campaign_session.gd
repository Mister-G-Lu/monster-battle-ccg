extends GutTest

## Campaign run lifecycle: faction starter pick, route progress, save/reload, retry.

const Session = preload("res://scripts/core/campaign_session.gd")
const DraftSystem = preload("res://scripts/core/campaign_draft_system.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const RunLog = preload("res://scripts/core/campaign_run_log.gd")
const BattleContent = preload("res://scripts/core/battle_content.gd")
const Fixture = preload("res://tests/support/support.gd")
const TEST_SAVE := "user://shadow_road_test.json"
const TEST_LOG := "user://shadow_road_test_log.json"
const TEST_PROFILE := "user://shadow_road_test_profile.json"

var session
var loaded: Dictionary


func before_each() -> void:
	loaded = Fixture.load_fixture()
	assert_true(loaded.ok)
	_delete_test_files()
	session = Session.new()
	session.save_path = TEST_SAVE
	session.profile_path = TEST_PROFILE
	session.run_log_path = TEST_LOG
	add_child(session)
	assert_false(session.campaign.is_empty())
	assert_false(session.cards.is_empty())
	assert_eq(session.factions.size(), 5)


func after_each() -> void:
	if is_instance_valid(session):
		session.get_parent().remove_child(session)
		session.free()
	_delete_test_files()


func _delete_test_files() -> void:
	Fixture.delete_user_file(TEST_SAVE)
	Fixture.delete_user_file(TEST_LOG)
	Fixture.delete_user_file(RunLog.text_path_for(TEST_LOG))
	Fixture.delete_user_file(TEST_PROFILE)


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


# dup-ok: scenario test repeats standard campaign session setup and assertions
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
	assert_eq(str(log.opening), "starter")
	assert_eq(log.entries.size(), 5)
	assert_eq(str(log.entries[0].event), "faction")
	assert_eq(str(log.entries[0].primary), "war")
	assert_eq(str(log.entries[0].primary_name), "War")
	assert_eq(str(log.entries[1].event), "battle")
	assert_eq(str(log.entries[1].node_id), "w1")
	assert_eq(str(log.entries[1].title), "Forest Trail")
	assert_eq(bool(log.entries[1].won), false)
	assert_eq(int(log.entries[1].rounds), 6)
	assert_eq(str(log.entries[2].event), "retry")
	assert_eq(str(log.entries[2].node_id), "w1")
	assert_eq(str(log.entries[3].event), "battle")
	assert_eq(bool(log.entries[3].won), true)
	assert_eq(int(log.entries[3].rounds), 9)
	assert_eq(str(log.entries[4].event), "recruit")
	assert_eq(str(log.entries[4].card), pick)
	assert_eq(str(log.entries[4].card_name), str(session.cards[pick].name))
	assert_eq(str(log.entries[4].source), "victory")
	assert_eq(int(log.entries[4].node), 0)
	var transcript := FileAccess.get_file_as_string(RunLog.text_path_for(TEST_LOG))
	assert_true(transcript.contains("FACTION | War"))
	assert_true(transcript.contains("LOSS in 6 rounds"))
	assert_true(transcript.contains("RETRY | Forest Trail (w1)"))
	assert_true(transcript.contains("DRAFT | took"))
	# The active log is capped so a long run cannot grow without bound.
	for index in range(session.MAX_RUN_LOG_ENTRIES + 3):
		session.log_run_event({"event": "test", "index": index})
	assert_eq(session.run_log.entries.size(), session.MAX_RUN_LOG_ENTRIES)
	assert_eq(str(session.run_log.entries[session.MAX_RUN_LOG_ENTRIES - 1].event), "test")
	# A fresh session reloads the persisted log for the current run.
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.profile_path = TEST_PROFILE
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


func test_run_log_records_run_decisions_and_deck_edits() -> void:
	session.new_run()
	session.choose_primary_faction("balance")
	session.choose_secondary_faction("fortune")
	var first: Dictionary = session.run_log.entries[0]
	assert_eq(str(first.event), "faction")
	assert_eq(str(first.primary), "balance")
	assert_eq(str(first.secondary), "fortune")
	assert_eq(str(first.secondary_name), "Fortune")
	assert_eq(str(first.opening), "starter")
	assert_true(session.open_deck_editor())
	var moved_id := str(session.run.deck.monsters[0])
	assert_true(session.move_to_reserve(moved_id))
	var moved: Dictionary = session.run_log.entries[session.run_log.entries.size() - 1]
	assert_eq(str(moved.event), "deck")
	assert_eq(str(moved.action), "remove")
	assert_eq(str(moved.card), moved_id)
	assert_eq(str(moved.card_name), str(session.cards[moved_id].name))
	assert_eq(int(moved.monsters), 9)
	assert_true(session.move_to_deck(moved_id))
	var added: Dictionary = session.run_log.entries[session.run_log.entries.size() - 1]
	assert_eq(str(added.action), "add")
	assert_eq(int(added.monsters), 10)
	session.close_deck_editor()
	session.finish_battle(true, 3)
	session.skip_recruit()
	var skipped: Dictionary = session.run_log.entries[session.run_log.entries.size() - 1]
	assert_eq(str(skipped.event), "skip")
	assert_eq(str(skipped.source), "victory")
	var transcript := FileAccess.get_file_as_string(RunLog.text_path_for(TEST_LOG))
	assert_true(transcript.contains("Balance + Fortune"))
	assert_true(transcript.contains("DECK | remove"))
	assert_true(transcript.contains("DECK | add"))
	assert_true(transcript.contains("DRAFT | skipped | victory"))


func test_run_log_records_help_and_migrates_legacy_v1_log() -> void:
	session.new_run()
	assert_true(session.set_help_option("crystal", true))
	var help_entry: Dictionary = session.run_log.entries[session.run_log.entries.size() - 1]
	assert_eq(str(help_entry.event), "help")
	assert_eq(str(help_entry.option), "crystal")
	assert_true(bool(help_entry.enabled))
	assert_true(session.set_help_option("rest", true))
	var transcript := FileAccess.get_file_as_string(RunLog.text_path_for(TEST_LOG))
	assert_true(transcript.contains("HELP | Crystal +1 | on"))
	assert_true(transcript.contains("HELP | Camp Rest +1 | on"))
	session.choose_faction("war")
	var legacy_log := {
		"version": 1,
		"run_seed": int(session.run.seed),
		"faction": "war",
		"started_at": "2026-01-01T00:00:00",
		"entries": [{"event": "recruit", "node": 0, "card": "110011", "source": "victory"}],
	}
	var file := FileAccess.open(TEST_LOG, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(JSON.stringify(legacy_log))
	file.close()
	Fixture.delete_user_file(RunLog.text_path_for(TEST_LOG))
	var migrated = Session.new()
	migrated.save_path = TEST_SAVE
	migrated.profile_path = TEST_PROFILE
	migrated.run_log_path = TEST_LOG
	add_child(migrated)
	assert_eq(int(migrated.run_log.get("tier", -1)), int(session.run.tier))
	assert_eq(str(migrated.run_log.get("opening", "")), "starter")
	var migrated_text := FileAccess.get_file_as_string(RunLog.text_path_for(TEST_LOG))
	assert_true(migrated_text.contains("Starter opening"))
	assert_true(migrated_text.contains("DRAFT | took 110011 | victory | node 0"))
	remove_child(migrated)
	migrated.free()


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
	var declined: Array = session.run_log.entries
	assert_eq(str(declined[declined.size() - 1].event), "skip")
	assert_eq(str(declined[declined.size() - 1].source), "victory")
	assert_eq(str(declined[declined.size() - 2].event), "battle")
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
	assert_eq(str(rest_log.detail), "removed 2 cards")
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
	assert_eq(int(session.run.boons.start_crystals), Session.CAMP_CRYSTAL_GAIN)
	assert_eq(int(session.encounter({}).get("player_crystal_bonus", 0)), Session.CAMP_CRYSTAL_GAIN)
	# A run with missing boon data rebuilds the dictionary before adding the gain.
	_reach_act_two_camp()
	session.run.erase("boons")
	session.choose_camp_option("crystal")
	assert_eq(int(session.run.boons.get("start_crystals", 0)), Session.CAMP_CRYSTAL_GAIN)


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
	reloaded.profile_path = TEST_PROFILE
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
	mid_draft.profile_path = TEST_PROFILE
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
	assert_eq(str(session.run.phase), "route")
	assert_true(session.run.draft.is_empty())
	assert_eq(str(session.run.get("draft_faction", "")), "")
	assert_eq(session.run.deck.monsters.size() + session.run.deck.items.size(), skipped_size)
	# Skipping no longer opens a deck-thinning step.
	session.remove_card("not_in_deck")
	assert_eq(str(session.run.phase), "route")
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


## Dual-faction cards share one draft pool across both parent tabs and one
## two-copy limit; the fixed seeds put each bridge card in both tabs at node 1.
func test_dual_faction_cards_are_offered_in_both_faction_tabs() -> void:
	var cases := [
		{"id": "190103", "seed": 264, "pair": ["balance", "fortune"], "other": ["war", "nature", "chaos"]},
		{"id": "190101", "seed": 127, "pair": ["war", "nature"], "other": ["fortune", "balance", "chaos"]},
		{"id": "190102", "seed": 289, "pair": ["nature", "balance"], "other": ["war", "fortune", "chaos"]},
		{"id": "190105", "seed": 1693, "pair": ["chaos", "war"], "other": ["fortune", "balance", "nature"]},
		{"id": "190104", "seed": 402, "pair": ["fortune", "chaos"], "other": ["war", "balance", "nature"]},
		{"id": "190106", "seed": 393, "pair": ["war", "fortune"], "other": ["balance", "nature", "chaos"]},
		{"id": "190107", "seed": 834, "pair": ["war", "balance"], "other": ["fortune", "nature", "chaos"]},
		{"id": "190108", "seed": 719, "pair": ["nature", "fortune"], "other": ["war", "balance", "chaos"]},
		{"id": "190109", "seed": 167, "pair": ["nature", "chaos"], "other": ["war", "fortune", "balance"]},
		{"id": "190110", "seed": 138, "pair": ["balance", "chaos"], "other": ["war", "fortune", "nature"]},
	]
	for spec in cases:
		session.new_run()
		session.choose_faction("war")
		session.finish_battle(true)
		session.run["seed"] = int(spec["seed"])
		assert_eq(int(session.run.node), 1)
		var cid := str(spec["id"])
		for fid in spec["pair"]:
			assert_true(cid in session.draft_offers_for(str(fid)), "%s offered from %s" % [cid, fid])
		for fid in spec["other"]:
			assert_false(cid in session.draft_offers_for(str(fid)), "%s stays off %s" % [cid, fid])
		session.run.deck.monsters.append(cid)
		session.run.deck.monsters.append(cid)
		for fid in spec["pair"]:
			assert_false(cid in session.draft_offers_for(str(fid)), "two copies block %s in %s" % [cid, fid])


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


func test_enemy_pool_skips_tokens_bosses_elites_and_rulebreakers() -> void:
	session.new_run()
	assert_eq(int(session.cards["21901"].get("flags", 1)), 0, "Vibranium Armor is marked flags=0")
	var seen_pool_nodes := 0
	for node in session.nodes():
		var pool: Dictionary = node.get("pool", {})
		if pool.is_empty():
			continue
		seen_pool_nodes += 1
		var pool_probe: Dictionary = node.duplicate(true)
		pool_probe.erase("bossChoices")
		var rng := RandomNumberGenerator.new()
		for seed_value in range(24):
			rng.seed = 9000 + seed_value * 131
			var deck: Dictionary = session.enemy_deck_for(pool_probe, rng)
			for raw_id in deck.monsters:
				var card: Dictionary = session.cards[str(raw_id)]
				assert_false(bool(card.get("token", false)), "token %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
				assert_false(bool(card.get("bossOnly", false)), "bossOnly %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
				assert_false(bool(card.get("elite", false)), "elite %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
				assert_ne(int(card.get("flags", 1)), 0, "rule-breaker %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
			for raw_id in deck.items:
				var card: Dictionary = session.cards[str(raw_id)]
				assert_ne(int(card.get("flags", 1)), 0, "rule-breaker %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
				assert_false(bool(card.get("elite", false)), "elite item %s in %s pool" % [str(raw_id), str(node.get("id", ""))])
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
		for choice in node.get("bossChoices", []):
			var boss_deck: Dictionary = choice.get("bossDeck", {})
			for raw_id in boss_deck.get("items", []):
				fixed[Session.card_id(raw_id)] = true
			for raw_id in choice.get("deckIds", []):
				var choice_id := Session.card_id(raw_id)
				var choice_card: Dictionary = session.cards.get(choice_id, {})
				if str(choice_card.get("type", "")) in ["equip", "armor"]:
					fixed[choice_id] = true
		if not (node.get("pool", {}) as Dictionary).is_empty():
			pool_nodes.append(node)
	var pool_kinds := {}
	for node in pool_nodes:
		for kind in node["pool"].get("kinds", []):
			pool_kinds[str(kind)] = true
	var unreachable: Array = []
	for raw_id in session.cards:
		var card: Dictionary = session.cards[raw_id]
		if card.get("pool") != "enemy" or not (str(card.get("type", "")) in ["equip", "armor"]):
			continue
		if fixed.has(str(raw_id)):
			continue
		# w5's Hollow King fixed deck holds the only Fortune enemy equipment;
		# no campaign pool offers Fortune enemy equipment.
		if card.get("kind_list", []) == ["fortune"] and not pool_kinds.has("fortune"):
			continue
		var reachable := false
		for node in pool_nodes:
			var pool: Dictionary = node["pool"]
			if int(card.get("level", 1)) <= int(pool.get("itemMaxLevel", 999)) \
					and int(card.get("cost", 0)) <= int(pool.get("itemMaxCost", 999)) \
					and int(card.get("score", 0)) <= int(pool.get("itemMaxScore", 999999)) \
					and Session.item_fits_kinds(card, pool.get("kinds", [])):
				reachable = true
				break
		if not reachable:
			unreachable.append(str(raw_id))
	assert_true(unreachable.is_empty(), "unreachable enemy equipment: %s" % str(unreachable))


func _duo_deck_counts(primary: String, secondary: String) -> Dictionary:
	var counts := {"primary": 0, "partner": 0, "shared": 0}
	var seen := {}
	for raw_id in session.deck_card_ids():
		var id := str(raw_id)
		assert_false(seen.has(id), "duo starter must not repeat card %s" % id)
		seen[id] = true
		var card: Dictionary = session.cards[id]
		assert_eq(str(card.get("pool", "")), "player")
		var kinds: Array = card.get("kind_list", [])
		if "all" in kinds:
			counts.shared += 1
		elif primary in kinds:
			counts.primary += 1
		elif secondary in kinds:
			counts.partner += 1
		else:
			assert_true(false, "duo starter card %s has an unexpected faction" % id)
	return counts


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_duo_starter_two_step_flow_all_pairs_and_reload() -> void:
	session.new_run()
	assert_false(session.awaiting_second_faction())
	assert_eq(session.warband_name(), "Warband")
	session.choose_secondary_faction("fortune")
	assert_eq(session.phase(), "faction")
	session.choose_primary_faction("not_a_faction")
	session.choose_primary_faction("war")
	assert_eq(session.phase(), "faction")
	assert_eq(session.faction_id(), "war")
	assert_eq(session.secondary_faction_id(), "")
	assert_true(session.awaiting_second_faction())
	assert_true(session.run.deck.monsters.is_empty())
	assert_false(session.set_opening_mode(Session.OPENING_PACK), "opening mode locks on the partner step")
	session.choose_primary_faction("chaos")
	assert_eq(session.faction_id(), "war", "the primary choice is stored once")
	session.choose_secondary_faction("war")
	session.choose_secondary_faction("not_a_faction")
	assert_true(session.awaiting_second_faction(), "same or unknown partner keeps the step open")
	# Reloading during the partner step keeps the first faction and empty deck.
	var partner_reload = Session.new()
	partner_reload.save_path = TEST_SAVE
	partner_reload.run_log_path = TEST_LOG
	partner_reload.profile_path = TEST_PROFILE
	add_child(partner_reload)
	assert_eq(partner_reload.phase(), "faction")
	assert_eq(partner_reload.faction_id(), "war")
	assert_eq(partner_reload.secondary_faction_id(), "")
	assert_true(partner_reload.awaiting_second_faction())
	assert_true(partner_reload.run.deck.monsters.is_empty())
	remove_child(partner_reload)
	partner_reload.free()
	# Changing the first faction clears it and the run log faction.
	session.clear_primary_faction()
	assert_eq(session.faction_id(), "")
	assert_eq(str(session.run_log.get("faction", "")), "")
	assert_false(session.awaiting_second_faction())
	session.clear_primary_faction()
	session.choose_primary_faction("war")
	session.choose_secondary_faction("fortune")
	assert_eq(session.phase(), "route")
	assert_eq(session.secondary_faction_id(), "fortune")
	assert_eq(session.deck_pile_sizes(), {"monsters": 10, "items": 7})
	var counts: Dictionary = _duo_deck_counts("war", "fortune")
	assert_eq(int(counts.primary), 10)
	assert_eq(int(counts.partner), 5)
	assert_eq(int(counts.shared), 2)
	assert_eq(session.run.opening_hand.monsters.size(), 2)
	assert_eq(session.run.opening_hand.items.size(), 2)
	for raw_id in session.run.opening_hand.monsters:
		assert_true("war" in session.cards[str(raw_id)].get("kind_list", []))
	for raw_id in session.run.opening_hand.items:
		assert_true("war" in session.cards[str(raw_id)].get("kind_list", []))
	assert_eq(session.mixed_deck_card_count(), 5)
	assert_true(session.has_mixed_deck_bonus())
	assert_eq(session.starting_crystals(), 4)
	assert_true(session.setup_summary().contains("Mixed deck +1"))
	assert_eq(session.warband_name(), "War + Fortune warband")
	assert_eq(int(session.encounter({}).get("player_crystal_bonus", 0)), 1)
	assert_eq(session.discovered_card_count(), 17, "completing a duo starter discovers all 17 cards")
	# Reloading the started duo keeps the partner and mixed bonus.
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.run_log_path = TEST_LOG
	reloaded.profile_path = TEST_PROFILE
	add_child(reloaded)
	assert_eq(reloaded.phase(), "route")
	assert_eq(reloaded.secondary_faction_id(), "fortune")
	assert_eq(reloaded.warband_name(), "War + Fortune warband")
	assert_eq(reloaded.mixed_deck_card_count(), 5)
	assert_eq(reloaded.deck_pile_sizes(), {"monsters": 10, "items": 7})
	remove_child(reloaded)
	reloaded.free()
	# Pick guards do nothing after the run has started.
	session.choose_primary_faction("chaos")
	session.choose_secondary_faction("chaos")
	session.clear_primary_faction()
	assert_eq(session.faction_id(), "war")
	assert_eq(session.secondary_faction_id(), "fortune")
	assert_eq(session.phase(), "route")
	# Every ordered pair of different factions makes a valid 10 + 5 + 2 deck.
	for info in session.factions:
		var primary := str(info.get("id", ""))
		for partner_info in session.factions:
			var partner := str(partner_info.get("id", ""))
			if partner == primary:
				continue
			session.new_run()
			session.choose_primary_faction(primary)
			session.choose_secondary_faction(partner)
			assert_eq(session.phase(), "route", "%s + %s should start" % [primary, partner])
			assert_eq(session.deck_pile_sizes(), {"monsters": 10, "items": 7})
			var pair_counts: Dictionary = _duo_deck_counts(primary, partner)
			assert_eq(int(pair_counts.primary), 10, "%s + %s primary count" % [primary, partner])
			assert_eq(int(pair_counts.partner), 5, "%s + %s partner count" % [primary, partner])
			assert_eq(int(pair_counts.shared), 2, "%s + %s shared count" % [primary, partner])
			var core: Dictionary = session.faction_info(primary).duo.core
			var duo_partner: Dictionary = session.faction_info(partner).duo.partner
			assert_eq(session.run.deck.monsters, (core.monsters as Array) + (duo_partner.monsters as Array), "%s + %s exact creature package" % [primary, partner])
			assert_eq(session.run.deck.items.slice(0, 5), (core.items as Array) + (duo_partner.items as Array), "%s + %s exact item package" % [primary, partner])
			assert_eq(session.duo_partner_cards(partner), duo_partner, "%s partner cards come from explicit data" % partner)


# dup-ok: scenario test repeats standard campaign session setup and assertions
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


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_skip_recruit_declines_reward_without_deck_thinning() -> void:
	session.new_run()
	session.choose_faction("chaos")
	session.finish_battle(true)
	var total_before: int = session.deck_card_count()
	session.skip_recruit()
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_count(), total_before)
	assert_true(session.run.draft.is_empty())
	assert_eq(session.draft_source(), "")
	# Skipping via choose_recruit("") also ends the reward with the deck intact.
	session.finish_battle(true)
	session.choose_draft_faction("war")
	session.choose_recruit("")
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_count(), total_before)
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
	legacy.profile_path = TEST_PROFILE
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
	legacy.profile_path = TEST_PROFILE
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
	route_save.profile_path = TEST_PROFILE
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
	draft_save.profile_path = TEST_PROFILE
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
	session.profile_path = TEST_PROFILE
	session.new_run()
	assert_eq(session.save_error, "")
	assert_true(FileAccess.file_exists(TEST_SAVE))
	session.choose_recruit("x")
	assert_eq(session.save_error, "")


func test_loader_ignores_wrong_version_and_broken_saves() -> void:
	_write_test_save("{\"version\": 99, \"deck\": {\"monsters\": [], \"items\": []}}")
	var wrong = Session.new()
	wrong.save_path = TEST_SAVE
	wrong.profile_path = TEST_PROFILE
	add_child(wrong)
	assert_true(wrong.run.is_empty())
	remove_child(wrong)
	wrong.free()
	# A JSON array is valid JSON but not a saved run dictionary.
	_write_test_save("[1, 2, 3]")
	var broken = Session.new()
	broken.save_path = TEST_SAVE
	broken.profile_path = TEST_PROFILE
	add_child(broken)
	assert_true(broken.run.is_empty())
	assert_false(broken.current_node().is_empty())
	remove_child(broken)
	broken.free()


func test_missing_campaign_file_and_missing_card_ids() -> void:
	var empty = Session.new()
	empty.save_path = TEST_SAVE
	empty.profile_path = TEST_PROFILE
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


func test_fresh_draft_system_matches_session_facade() -> void:
	session.new_run()
	session.choose_faction("war")
	session.finish_battle(true, 1)
	session.choose_draft_faction("war")
	for node_index in range(25):
		assert_eq(
			DraftSystem.neutral_draft_due(node_index),
			session.neutral_draft_due(node_index),
			"neutral cadence parity at node %d" % node_index
		)
	var helper = DraftSystem.new(session)
	assert_eq(helper.draft_offers_for("war"), session.draft_offers_for("war"))
	assert_eq(helper.draft_offers_for("nature"), session.draft_offers_for("nature"))


func test_pack_opening_generates_faction_packs_and_saves() -> void:
	session.new_run("bogus_mode")
	assert_eq(session.opening_mode(), Session.OPENING_STARTER)
	assert_false(session.set_opening_mode("bogus_mode"))
	assert_false(session.open_deck_editor())
	assert_true(session.set_opening_mode(Session.OPENING_PACK))
	assert_eq(session.opening_mode(), Session.OPENING_PACK)
	session.run["seed"] = 4242
	session.choose_faction("war")
	assert_eq(session.phase(), "build")
	assert_eq(session.faction_id(), "war")
	assert_eq(session.deck_card_count(), 0)
	var reserve_sizes: Dictionary = session.reserve_pile_sizes()
	assert_eq(int(reserve_sizes.monsters), 16)
	assert_eq(int(reserve_sizes.items), 16)
	assert_eq(session.collection_card_count(), 32)
	var packs: Array = session.run.get("opening_packs", [])
	assert_eq(packs.size(), 5)
	var used := {}
	var total_monsters := 0
	var total_items := 0
	var chosen_pack: Dictionary = {}
	for raw_pack in packs:
		var pack: Dictionary = raw_pack
		var fid := str(pack.get("faction", ""))
		var cards: Array = pack.get("cards", [])
		assert_eq(cards.size(), 8 if fid == "war" else 6)
		var pack_monsters := 0
		var pack_items := 0
		var pack_equips := 0
		var pack_armors := 0
		var pack_neutral := 0
		var pack_cheap := 0
		var pack_attack := {}
		for raw_id in cards:
			var id := str(raw_id)
			assert_true(session.cards.has(id))
			var card: Dictionary = session.cards[id]
			assert_eq(str(card.get("pool", "")), "player")
			assert_lte(int(card.get("cost", 0)), 4)
			used[id] = int(used.get(id, 0)) + 1
			assert_lte(int(used[id]), 2, "copy limit counts across all packs")
			var kinds: Array = card.get("kind_list", [])
			var card_type := str(card.get("type", ""))
			if card_type == "monster":
				pack_monsters += 1
				assert_true(fid in kinds)
				if int(card.get("cost", 0)) <= 2:
					pack_cheap += 1
			else:
				pack_items += 1
				if "all" in kinds:
					pack_neutral += 1
					assert_true(card_type in ["equip", "armor"])
				else:
					assert_true(fid in kinds)
					if card_type == "equip":
						pack_equips += 1
					if card_type == "armor":
						pack_armors += 1
			for power in card.get("power_list", []):
				if power is Dictionary and str(power.get("name", "")) in ["melee", "ranged", "magic"]:
					pack_attack[str(power.get("name"))] = true
		assert_eq(pack_monsters, 4 if fid == "war" else 3)
		assert_eq(pack_items, 4 if fid == "war" else 3)
		assert_eq(pack_neutral, 1, "every pack has one neutral gear item")
		assert_gte(pack_equips, 1, "every pack has a faction equip")
		assert_gte(pack_armors, 1, "every pack has a faction armor")
		assert_eq(pack_equips + pack_armors, 3 if fid == "war" else 2)
		assert_gte(pack_cheap, 1, "every pack has a cheap monster")
		assert_gte(pack_attack.size(), 2, "every pack offers at least two attack types")
		total_monsters += pack_monsters
		total_items += pack_items
		if fid == "war":
			chosen_pack = pack
	assert_eq(total_monsters, 16)
	assert_eq(total_items, 16)
	assert_false(chosen_pack.is_empty())
	# Same seed and faction produce the same packs.
	var repeat = Session.new()
	repeat.save_path = TEST_SAVE
	repeat.profile_path = TEST_PROFILE
	repeat.run_log_path = TEST_LOG
	add_child(repeat)
	repeat.new_run(Session.OPENING_PACK)
	repeat.run["seed"] = 4242
	repeat.choose_faction("war")
	assert_eq(repeat.run.opening_packs, packs)
	remove_child(repeat)
	repeat.free()
	# Mid-build saves reload the packs, reserve and mode.
	var build_save = Session.new()
	build_save.save_path = TEST_SAVE
	build_save.profile_path = TEST_PROFILE
	build_save.run_log_path = TEST_LOG
	add_child(build_save)
	assert_eq(build_save.phase(), "build")
	assert_eq(build_save.opening_mode(), Session.OPENING_PACK)
	assert_eq(build_save.run.opening_packs, packs)
	assert_eq(build_save.reserve_card_ids(), session.reserve_card_ids())
	remove_child(build_save)
	build_save.free()
	# Manual moves enforce pile caps and return-to-reserve.
	assert_false(session.finish_build(), "an empty deck cannot start")
	assert_false(session.move_to_deck("not_a_card"))
	assert_false(session.move_to_reserve("not_a_card"))
	var first_monster := str(session.run.reserve.monsters[0])
	assert_true(session.move_to_deck(first_monster))
	assert_eq(int(session.deck_pile_sizes().monsters), 1)
	assert_true(session.move_to_reserve(first_monster))
	assert_eq(int(session.deck_pile_sizes().monsters), 0)
	for _i in range(10):
		assert_true(session.move_to_deck(str(session.run.reserve.monsters[0])))
	assert_eq(int(session.deck_pile_sizes().monsters), 10)
	assert_false(session.move_to_deck(str(session.run.reserve.monsters[0])), "monster deck cap")
	for _i in range(10):
		assert_true(session.move_to_deck(str(session.run.reserve.items[0])))
	assert_eq(int(session.deck_pile_sizes().items), 10)
	assert_false(session.move_to_deck(str(session.run.reserve.items[0])), "item deck cap")
	assert_true(session.finish_build())
	assert_eq(session.phase(), "route")
	assert_false(session.finish_build(), "finish only works in build")
	assert_eq(session.run.opening_hand.monsters, session.run.deck.monsters.slice(0, 2))
	assert_eq(session.run.opening_hand.items, session.run.deck.items.slice(0, 2))
	var enc: Dictionary = session.encounter({"enemy_deck": {"name": "x", "monsters": [], "items": []}})
	assert_eq(enc.player_deck.monsters.size(), 10)
	assert_eq(enc.player_deck.items.size(), 10)
	assert_eq(enc.opening_hand.monsters.size(), 2)
	assert_eq(enc.opening_hand.items.size(), 2)
	var route_save = Session.new()
	route_save.save_path = TEST_SAVE
	route_save.profile_path = TEST_PROFILE
	route_save.run_log_path = TEST_LOG
	add_child(route_save)
	assert_eq(route_save.phase(), "route")
	assert_eq(route_save.opening_mode(), Session.OPENING_PACK)
	assert_eq(route_save.deck_card_ids(), session.deck_card_ids())
	assert_eq(route_save.reserve_card_ids(), session.reserve_card_ids())
	assert_eq(route_save.run.opening_packs, packs)
	remove_child(route_save)
	route_save.free()


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_pack_auto_build_editor_rewards_and_collection_removal() -> void:
	assert_eq(Session.BUILD_DECK_MONSTERS, 10)
	assert_eq(Session.MAX_DECK_MONSTERS, 12)
	assert_eq(Session.MAX_DECK_ITEMS, 12)
	session.new_run(Session.OPENING_PACK)
	session.run["seed"] = 777
	session.choose_faction("nature")
	assert_true(session.auto_build_deck())
	assert_eq(int(session.deck_pile_sizes().monsters), 10)
	assert_eq(int(session.deck_pile_sizes().items), 10)
	assert_eq(session.reserve_card_ids().size(), 12)
	assert_eq(session.run.opening_hand.monsters, session.run.deck.monsters.slice(0, 2))
	assert_eq(session.run.opening_hand.items, session.run.deck.items.slice(0, 2))
	for pile in ["monsters", "items"]:
		var previous_score := 999999
		for raw_id in session.run.deck[pile]:
			var picked_card: Dictionary = session.cards[str(raw_id)]
			var score := int(picked_card.get("score", 0))
			assert_lte(score, previous_score, "auto-build sorts by score")
			previous_score = score
		for raw_deck_id in session.run.deck[pile]:
			for raw_reserve_id in session.run.reserve[pile]:
				var kept: Dictionary = session.cards[str(raw_deck_id)]
				var benched: Dictionary = session.cards[str(raw_reserve_id)]
				assert_gte(int(kept.get("score", 0)), int(benched.get("score", 0)))
	assert_false(session.move_to_deck(str(session.run.reserve.monsters[0])), "deck already at cap")
	assert_true(session.finish_build())
	assert_eq(session.phase(), "route")
	assert_true(session.can_edit_deck())
	assert_false(session.auto_build_deck(), "auto-build only in build or deck phase")
	session.close_deck_editor()
	assert_eq(session.phase(), "route")
	assert_true(session.open_deck_editor())
	assert_eq(session.phase(), "deck")
	assert_false(session.finish_build(), "finish only works in build")
	assert_true(session.auto_build_deck())
	var editor_monsters: int = int(session.deck_pile_sizes().monsters)
	assert_eq(editor_monsters, 12, "editor auto-build grows the deck to the 12-card cap")
	assert_eq(int(session.deck_pile_sizes().items), 12)
	assert_eq(session.reserve_card_ids().size(), 8)
	for _i in range(editor_monsters - 1):
		assert_true(session.move_to_reserve(str(session.run.deck.monsters[0])))
	assert_eq(int(session.deck_pile_sizes().monsters), 1)
	assert_false(session.move_to_reserve(str(session.run.deck.monsters[0])), "keep one monster")
	assert_true(session.auto_build_deck())
	assert_eq(int(session.deck_pile_sizes().monsters), editor_monsters)
	session.close_deck_editor()
	assert_eq(session.phase(), "route")
	# Victory recruit goes to the reserve, not the deck.
	session.finish_battle(true, 3)
	session.choose_draft_faction("war")
	var pick := str(session.run.draft[0])
	var deck_before: Array = session.deck_card_ids()
	var reserve_before: int = session.reserve_card_ids().size()
	session.choose_recruit(pick)
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_ids(), deck_before)
	assert_eq(session.reserve_card_ids().size(), reserve_before + 1)
	var picked_pile := "monsters" if str(session.cards[pick].get("type", "")) == "monster" else "items"
	assert_eq(str(session.run.reserve[picked_pile].back()), pick)
	assert_gte(session.owned_copy_count(pick), 1)
	# Editor at a later node does not rebuild the opening hand.
	assert_true(session.open_deck_editor())
	var opening_before: Dictionary = session.run.opening_hand.duplicate(true)
	var reserve_id := str(session.run.deck.monsters[0])
	while reserve_id in session.run.deck.monsters:
		assert_true(session.move_to_reserve(reserve_id))
	assert_eq(session.run.opening_hand, opening_before)
	session.close_deck_editor()
	assert_eq(session.phase(), "route")
	# Skipping a recruit leaves the deck and collection unchanged.
	session.finish_battle(true, 2)
	session.choose_draft_faction("war")
	var deck_skip_before: Array = session.deck_card_ids()
	var collection_skip_before: int = session.collection_card_count()
	session.skip_recruit()
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_ids(), deck_skip_before)
	assert_eq(session.collection_card_count(), collection_skip_before)
	# Rest removes two cards from deck or reserve.
	session.run["node"] = 5
	session.run["phase"] = "camp"
	session.choose_camp_option("rest")
	assert_eq(session.phase(), "remove")
	var rest_before: int = session.collection_card_count()
	session.remove_card(str(session.collection_card_ids()[0]))
	assert_eq(session.phase(), "remove")
	session.remove_card(str(session.collection_card_ids()[0]))
	assert_eq(session.phase(), "route")
	assert_eq(session.collection_card_count(), rest_before - 2)
	# Camp recruit also goes to the reserve.
	session.run["node"] = 5
	session.run["phase"] = "camp"
	session.choose_camp_option("recruit")
	assert_eq(session.phase(), "draft")
	assert_eq(session.draft_source(), "camp")
	session.choose_draft_faction("nature")
	var camp_pick := str(session.run.draft[0])
	var camp_reserve_before: int = session.reserve_card_ids().size()
	var camp_deck_before: int = session.deck_card_ids().size()
	session.choose_recruit(camp_pick)
	assert_eq(session.phase(), "route")
	assert_eq(session.reserve_card_ids().size(), camp_reserve_before + 1)
	assert_eq(session.deck_card_ids().size(), camp_deck_before)


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_pack_upgrade_normalizes_old_save_fields() -> void:
	_write_test_save(JSON.stringify({
		"version": 1,
		"seed": 9,
		"node": 1,
		"phase": "route",
		"deck": {"monsters": ["110011"], "items": []},
		"opening": "mystery",
		"reserve": {"monsters": "broken"},
	}))
	var legacy = Session.new()
	legacy.save_path = TEST_SAVE
	legacy.profile_path = TEST_PROFILE
	legacy.run_log_path = TEST_LOG
	add_child(legacy)
	assert_eq(legacy.opening_mode(), Session.OPENING_STARTER)
	var sizes: Dictionary = legacy.reserve_pile_sizes()
	assert_eq(int(sizes.monsters), 0)
	assert_eq(int(sizes.items), 0)
	assert_true(legacy.run.opening_packs is Array)
	assert_eq(legacy.run.opening_packs.size(), 0)
	remove_child(legacy)
	legacy.free()


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_starter_route_deck_editor_moves_cards_and_restores_opening_hand() -> void:
	session.new_run()
	session.choose_faction("war")
	assert_true(session.can_edit_deck(), "starter route exposes the deck editor")
	var deck_before: int = session.deck_card_count()
	var opening_before: Dictionary = session.run.opening_hand.duplicate(true)
	assert_true(session.open_deck_editor())
	assert_eq(session.phase(), "deck")
	var removed_id := str(session.run.deck.monsters[0])
	assert_true(session.move_to_reserve(removed_id))
	assert_eq(session.deck_card_count(), deck_before - 1)
	assert_eq(session.reserve_card_ids().size(), 1)
	assert_ne(session.run.opening_hand, opening_before, "starter opening hand refreshes after deck edits")
	assert_false(session.finish_build())
	assert_true(session.auto_build_deck())
	assert_eq(session.deck_card_count(), deck_before, "starter auto-build restores every owned card")
	assert_eq(session.reserve_card_ids().size(), 0)
	assert_true(session.move_to_reserve(str(session.run.deck.monsters[0])))
	assert_true(session.move_to_deck(str(session.run.reserve.monsters[0])))
	assert_eq(session.deck_card_count(), deck_before)
	session.close_deck_editor()
	assert_eq(session.phase(), "route")
	assert_eq(session.deck_card_count(), deck_before)


func test_pack_remove_card_keeps_last_deck_monster() -> void:
	session.new_run(Session.OPENING_PACK)
	session.run["seed"] = 555
	session.choose_faction("chaos")
	assert_true(session.auto_build_deck())
	assert_true(session.finish_build())
	assert_true(session.open_deck_editor())
	var editor_monsters: int = int(session.deck_pile_sizes().monsters)
	for _i in range(editor_monsters - 1):
		assert_true(session.move_to_reserve(str(session.run.deck.monsters[0])))
	assert_eq(int(session.deck_pile_sizes().monsters), 1)
	var last_id := str(session.run.deck.monsters[0])
	session.close_deck_editor()
	assert_eq(session.phase(), "route")
	# Camp rest removal keeps at least one monster in the deck.
	session.run["node"] = 5
	session.run["phase"] = "camp"
	session.choose_camp_option("rest")
	assert_eq(session.phase(), "remove")
	var deck_before: Array = session.deck_card_ids()
	var count_before: int = session.collection_card_count()
	session.remove_card(last_id)
	assert_eq(session.phase(), "remove", "removing the last deck monster is blocked")
	assert_eq(session.deck_card_ids(), deck_before)
	assert_eq(session.collection_card_count(), count_before)
	# A matching reserve copy can still be removed while the deck keeps its monster.
	session.run.reserve.monsters.append(last_id)
	var with_copy: int = session.collection_card_count()
	session.remove_card(last_id)
	assert_eq(session.phase(), "remove")
	assert_eq(int(session.deck_pile_sizes().monsters), 1)
	assert_eq(session.collection_card_count(), with_copy - 1)
	var second := ""
	for raw_id in session.reserve_card_ids():
		if str(raw_id) != last_id:
			second = str(raw_id)
			break
	assert_ne(second, "")
	session.remove_card(second)
	assert_eq(session.phase(), "route")
	assert_eq(session.collection_card_count(), with_copy - 2)


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_starter_deck_caps_at_15_plus_15_and_extra_recruits_go_to_reserve() -> void:
	session.new_run()
	session.choose_faction("war")
	assert_eq(session.opening_mode(), Session.OPENING_STARTER)
	assert_eq(session.starter_deck_limit("monsters"), 15)
	assert_eq(session.starter_deck_limit("items"), 15)
	var monster_id := str(session.run.deck.monsters[0])
	var item_id := str(session.run.deck.items[0])
	while session.run.deck.monsters.size() < 15:
		session.run.deck.monsters.append(monster_id)
	while session.run.deck.items.size() < 15:
		session.run.deck.items.append(item_id)
	session.finish_battle(true, 1)
	session.run.draft = [monster_id, item_id]
	session.run.draft_faction = "war"
	session.run.phase = "draft"
	assert_true(session.can_add_recruit(monster_id), "stored cards never block a recruit")
	assert_true(session.can_add_recruit(item_id), "a full deck never blocks a recruit")
	session.choose_recruit(monster_id)
	assert_eq(session.phase(), "route")
	assert_eq(int(session.deck_pile_sizes().monsters), 15, "deck creature cap holds")
	assert_eq(int(session.deck_pile_sizes().items), 15, "deck item cap holds")
	assert_eq(int(session.reserve_pile_sizes().monsters), 1, "extra creature waits in reserve")
	assert_eq(session.collection_card_count(), 31, "owned collection keeps the new copy")
	# A full item deck also sends the recruit to the reserve.
	session.finish_battle(true, 2)
	session.run.draft = [item_id]
	session.run.draft_faction = "war"
	session.run.phase = "draft"
	session.choose_recruit(item_id)
	assert_eq(session.phase(), "route")
	assert_eq(int(session.deck_pile_sizes().monsters), 15)
	assert_eq(int(session.deck_pile_sizes().items), 15)
	assert_eq(int(session.reserve_pile_sizes().items), 1, "extra item waits in reserve")
	assert_eq(session.collection_card_count(), 32)
	assert_false(session.can_add_recruit("not_a_card"))
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.profile_path = TEST_PROFILE
	reloaded.run_log_path = TEST_LOG
	add_child(reloaded)
	assert_eq(int(reloaded.deck_pile_sizes().monsters), 15)
	assert_eq(int(reloaded.deck_pile_sizes().items), 15)
	assert_eq(int(reloaded.reserve_pile_sizes().monsters), 1)
	assert_eq(int(reloaded.reserve_pile_sizes().items), 1)
	assert_true(reloaded.run.route_path is Dictionary)
	assert_true(reloaded.run.card_upgrades is Dictionary)
	remove_child(reloaded)
	reloaded.free()


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_starter_reserve_is_swappable_and_remove_clears_stored_copies() -> void:
	session.new_run()
	session.choose_faction("war")
	var monster_id := str(session.run.deck.monsters[0])
	while session.run.deck.monsters.size() < 15:
		session.run.deck.monsters.append(monster_id)
	session.finish_battle(true, 1)
	session.skip_recruit()
	assert_eq(session.phase(), "route")
	assert_true(session.open_deck_editor())
	assert_true(session.move_to_reserve(monster_id))
	assert_eq(int(session.deck_pile_sizes().monsters), 14)
	assert_eq(int(session.reserve_pile_sizes().monsters), 1)
	assert_true(session.move_to_deck(monster_id), "a stored card can return to an open deck")
	assert_eq(int(session.deck_pile_sizes().monsters), 15)
	assert_eq(int(session.reserve_pile_sizes().monsters), 0)
	# A full deck rejects the stored card until another card moves out.
	assert_true(session.move_to_reserve(monster_id))
	session.run.deck.monsters.append(monster_id)
	assert_eq(int(session.deck_pile_sizes().monsters), 15)
	assert_false(session.move_to_deck(monster_id), "the deck limit still caps the battle deck")
	assert_true(session.move_to_reserve(monster_id))
	assert_eq(int(session.deck_pile_sizes().monsters), 14)
	assert_true(session.move_to_deck(monster_id))
	assert_eq(int(session.deck_pile_sizes().monsters), 15)
	assert_eq(int(session.reserve_pile_sizes().monsters), 1)
	session.close_deck_editor()
	assert_eq(session.phase(), "route")
	assert_eq(session.reserve_card_ids().size(), 1)
	# Recruiting with a full deck and a non-empty reserve still adds a copy.
	session.finish_battle(true, 2)
	session.run.draft = [monster_id]
	session.run.draft_faction = "war"
	session.run.phase = "draft"
	session.choose_recruit(monster_id)
	assert_eq(session.phase(), "route")
	assert_eq(int(session.deck_pile_sizes().monsters), 15)
	assert_eq(int(session.reserve_pile_sizes().monsters), 2)
	# Thinning can remove a card that exists only in the reserve.
	var stored_only := ""
	var owned: Array = session.collection_card_ids()
	for raw_id in session.cards:
		var id := str(raw_id)
		if id in owned:
			continue
		var card: Dictionary = session.cards[id]
		if str(card.get("pool", "")) == "player" and str(card.get("type", "")) == "monster":
			stored_only = id
			break
	assert_ne(stored_only, "")
	session.run.reserve.monsters.append(stored_only)
	var owned_before: int = session.collection_card_count()
	session.run.reward_node = 1
	session.run.remove_source = ""
	session.run.node = 2
	session.run.phase = "remove"
	session.remove_card(stored_only)
	assert_eq(session.phase(), "route")
	assert_false(stored_only in session.reserve_card_ids(), "reserve copy is removed")
	assert_eq(session.collection_card_count(), owned_before - 1)


func test_pack_draft_copy_limit_counts_reserve_cards() -> void:
	session.new_run(Session.OPENING_PACK)
	session.run["seed"] = 888
	session.choose_faction("war")
	assert_true(session.auto_build_deck())
	assert_true(session.finish_build())
	var blocked_id := ""
	for raw_id in session.cards:
		var card: Dictionary = session.cards[str(raw_id)]
		if str(card.get("pool", "")) == "player" and str(card.get("type", "")) == "monster" and "war" in card.get("kind_list", []):
			blocked_id = str(raw_id)
			break
	assert_ne(blocked_id, "")
	for store in [session.run.deck, session.run.reserve]:
		for pile in ["monsters", "items"]:
			var filtered: Array = []
			for raw_id in store[pile]:
				if str(raw_id) != blocked_id:
					filtered.append(raw_id)
			store[pile] = filtered
	session.run.reserve.monsters.append(blocked_id)
	session.run.reserve.monsters.append(blocked_id)
	assert_eq(session.owned_copy_count(blocked_id), 2)
	session.finish_battle(true, 1)
	assert_eq(session.phase(), "draft")
	for fid in ["war", "fortune", "balance", "nature", "chaos"]:
		var offers: Array = session.draft_offers_for(fid)
		assert_false(blocked_id in offers, "two reserve copies block a third copy")

func _write_test_profile(text: String) -> void:
	var file := FileAccess.open(TEST_PROFILE, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(text)
	file.close()


func _complete_campaign() -> void:
	var guard := 0
	while session.phase() != "complete" and guard < 120:
		guard += 1
		match session.phase():
			"route":
				session.finish_battle(true, 1)
			"draft":
				session.choose_draft_faction("war")
				if session.run.draft.is_empty():
					session.decline_reward()
				else:
					session.choose_recruit(str(session.run.draft[0]))
			"camp":
				session.choose_camp_option(Session.CAMP_OPTION_RECRUIT)
			_:
				break
	assert_eq(session.phase(), "complete")


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_difficulty_tiers_unlock_with_profile_and_persist() -> void:
	assert_eq(session.tier_count(), 5)
	assert_eq(session.unlocked_tier(), 0)
	assert_eq(session.selected_tier(), 0)
	assert_eq(session.tier_title(0), "Standard")
	assert_eq(session.tier_description(0), "Standard rules: no modifiers.")
	assert_true(session.tier_modifiers(0).is_empty())
	assert_eq(int(session.tier_modifiers(1).get("elite_hp", 0)), 1)
	assert_eq(session.profile_progress_text(), "No campaign cleared yet.")
	session.new_run()
	assert_false(session.set_tier(1), "tier 1 is locked before the first clear")
	assert_false(session.set_tier(-1))
	assert_true(session.set_tier(0))
	session.choose_faction("war")
	assert_false(session.set_tier(1), "tier is locked once the run starts")
	_complete_campaign()
	assert_eq(session.profile_clears(), 1)
	assert_eq(session.best_tier_cleared(), 0)
	assert_eq(session.unlocked_tier(), 1)
	assert_true(FileAccess.file_exists(TEST_PROFILE))
	assert_true(session.profile_progress_text().contains("Best clear: Standard"))
	assert_true(session.profile_progress_text().contains("Next tier unlocked: Tier 1: Hardened Elite"))
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.run_log_path = TEST_LOG
	reloaded.profile_path = TEST_PROFILE
	add_child(reloaded)
	assert_eq(reloaded.phase(), "complete")
	assert_eq(reloaded.profile_clears(), 1, "reloading a completed run does not count it again")
	assert_eq(reloaded.unlocked_tier(), 1)
	remove_child(reloaded)
	reloaded.free()
	session.new_run()
	assert_eq(session.selected_tier(), 0, "new runs start on Standard")
	assert_true(session.set_tier(1))
	assert_eq(session.tier_title(1), "Tier 1: Hardened Elite")
	assert_eq(session.tier_description(1), "Elite creatures gain +1 HP.")
	assert_eq(int(session.tier_modifiers().get("elite_hp", 0)), 1)
	session.choose_faction("war")
	var tier_save = Session.new()
	tier_save.save_path = TEST_SAVE
	tier_save.run_log_path = TEST_LOG
	tier_save.profile_path = TEST_PROFILE
	add_child(tier_save)
	assert_eq(tier_save.selected_tier(), 1)
	remove_child(tier_save)
	tier_save.free()
	session.new_run()
	session.profile["highest_tier_unlocked"] = 5
	session.profile["best_tier_cleared"] = 5
	assert_true(session.profile_progress_text().contains("All difficulty tiers cleared"))
	assert_true(session.set_tier(5))
	assert_false(session.set_tier(6))
	assert_eq(session.tier_title(5), "Tier 5: Total Assault")
	assert_eq(session.tier_description(5), "All enemy deck creatures gain +1 HP. Timed enemy powers start 1 round earlier. Start each battle with 1 less crystal.")
	assert_eq(session.starting_crystal_penalty(), 1)
	assert_eq(session.camp_rest_removals(), 2)
	assert_eq(int(session.tier_modifiers().get("power_shift", 0)), 1)
	assert_eq(int(session.tier_modifiers().get("skirmish_hp", 0)), 1)
	session.profile_path = "user://missing_shadow_road_dir/profile.json"
	session.save_error = ""
	assert_false(session._save_profile())
	assert_ne(session.save_error, "", "a profile write failure is reported")


func test_profile_loader_ignores_broken_or_wrong_version() -> void:
	_write_test_profile("not json")
	var broken = Session.new()
	broken.profile_path = TEST_PROFILE
	add_child(broken)
	assert_eq(broken.unlocked_tier(), 0)
	assert_eq(broken.profile_clears(), 0)
	remove_child(broken)
	broken.free()
	_write_test_profile(JSON.stringify({"version": 99, "clears": 9, "highest_tier_unlocked": 5}))
	var wrong = Session.new()
	wrong.profile_path = TEST_PROFILE
	add_child(wrong)
	assert_eq(wrong.unlocked_tier(), 0)
	remove_child(wrong)
	wrong.free()
	_write_test_profile(JSON.stringify({
		"version": Session.PROFILE_VERSION, "clears": -2,
		"best_tier_cleared": 99, "highest_tier_unlocked": 99,
	}))
	var clamped = Session.new()
	clamped.profile_path = TEST_PROFILE
	add_child(clamped)
	assert_eq(clamped.profile_clears(), 0)
	assert_eq(clamped.best_tier_cleared(), 5)
	assert_eq(clamped.unlocked_tier(), 5)
	remove_child(clamped)
	clamped.free()


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_help_options_change_crystals_and_camp_rest_without_stats() -> void:
	var default_profile: Dictionary = session.profile.duplicate(true)
	session.new_run()
	assert_eq(session.starting_crystals(), 3)
	assert_false(session.help_option_enabled("unknown"))
	assert_false(session.set_help_option("unknown", true))
	assert_true(session.set_help_option(Session.HELP_OPTION_CRYSTAL, true))
	assert_true(session.help_option_enabled(Session.HELP_OPTION_CRYSTAL))
	assert_eq(session.starting_crystal_bonus(), 1)
	assert_eq(session.starting_crystal_penalty(), 0)
	assert_eq(session.starting_crystals(), 4)
	assert_eq(session.profile, default_profile, "help never changes the permanent profile")
	var enc: Dictionary = session.encounter({})
	assert_eq(int(enc.get("player_crystal_bonus", 0)), 1)
	assert_eq(int(enc.get("player_crystal_penalty", 0)), 0)
	assert_true(session.set_help_option(Session.HELP_OPTION_REST, true))
	assert_eq(session.camp_rest_removals(), 3)
	assert_eq(session.setup_summary(), "Standard  ·  Help: Crystal +1, Camp Rest +1")
	session.profile["highest_tier_unlocked"] = 5
	assert_true(session.set_tier(3))
	assert_eq(session.starting_crystals(), 4)
	assert_eq(session.camp_rest_removals(), 3)
	assert_eq(int(session.tier_modifiers().get("power_shift", 0)), 1)
	assert_true(session.set_tier(4))
	assert_eq(session.starting_crystal_penalty(), 1)
	assert_eq(session.starting_crystals(), 3)
	enc = session.encounter({})
	assert_eq(int(enc.get("player_crystal_bonus", 0)), 1)
	assert_eq(int(enc.get("player_crystal_penalty", 0)), 1)
	assert_true(session.set_help_option(Session.HELP_OPTION_CRYSTAL, false))
	assert_eq(session.starting_crystals(), 2)
	assert_true(session.set_help_option(Session.HELP_OPTION_CRYSTAL, true))
	assert_eq(session.setup_summary(), "Tier 4: Scarce Start  ·  Help: Crystal +1, Camp Rest +1")
	session._save_profile()
	session.choose_faction("war")
	assert_false(session.set_help_option(Session.HELP_OPTION_CRYSTAL, false), "help is locked once the run starts")
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.run_log_path = TEST_LOG
	reloaded.profile_path = TEST_PROFILE
	add_child(reloaded)
	assert_eq(reloaded.selected_tier(), 4)
	assert_true(reloaded.help_option_enabled(Session.HELP_OPTION_CRYSTAL))
	assert_true(reloaded.help_option_enabled(Session.HELP_OPTION_REST))
	assert_eq(reloaded.setup_summary(), "Tier 4: Scarce Start  ·  Help: Crystal +1, Camp Rest +1")
	remove_child(reloaded)
	reloaded.free()
	session.set_help_option(Session.HELP_OPTION_CRYSTAL, true)
	session.run["phase"] = "camp"
	session.choose_camp_option(Session.CAMP_OPTION_REST)
	assert_eq(session.phase(), "remove")
	assert_eq(int(session.run.camp_rest_left), 3, "camp Rest uses the help removal count")

func test_mixed_deck_bonus_grants_one_starting_crystal() -> void:
	session.new_run()
	session.choose_faction("war")
	assert_eq(session.mixed_deck_card_count(), 0)
	assert_false(session.has_mixed_deck_bonus())
	assert_eq(session.mixed_deck_crystal_bonus(), 0)
	assert_eq(session.starting_crystal_bonus(), 0)
	assert_eq(session.starting_crystals(), 3)
	# Reserve cards do not count toward the battle deck bonus.
	session.run.reserve.items.append("120041")
	assert_eq(session.mixed_deck_card_count(), 0)
	session.run.reserve.items.clear()
	# Three second-faction cards are not enough.
	for id in ["120021", "120031", "120041"]:
		session.run.deck.monsters.append(id)
	assert_eq(session.mixed_deck_card_count(), 3)
	assert_false(session.has_mixed_deck_bonus())
	assert_eq(session.starting_crystal_bonus(), 0)
	# A dual-faction card counts once and adds the fourth.
	session.run.deck.monsters.append("190101")
	assert_eq(session.mixed_deck_card_count(), 4)
	assert_true(session.has_mixed_deck_bonus())
	assert_eq(session.mixed_deck_crystal_bonus(), 1)
	assert_eq(session.starting_crystal_bonus(), 1)
	assert_eq(session.starting_crystals(), 4)
	assert_eq(session.setup_summary(), "Standard  ·  No help  ·  Mixed deck +1")
	var enc: Dictionary = session.encounter({})
	assert_eq(int(enc.get("player_crystal_bonus", 0)), 1)
	# Moving the fourth card out of the deck turns the bonus off.
	session.run.deck.monsters.erase("190101")
	session.run.reserve.monsters.append("190101")
	assert_eq(session.mixed_deck_card_count(), 3)
	assert_false(session.has_mixed_deck_bonus())
	assert_eq(session.starting_crystal_bonus(), 0)
	assert_eq(session.starting_crystals(), 3)
	# Camp boons, the Crystal help option and the Tier 4 penalty stack with the mixed bonus.
	session.new_run()
	session.set_help_option(Session.HELP_OPTION_CRYSTAL, true)
	session.run["boons"]["start_crystals"] = 1
	session.profile["highest_tier_unlocked"] = 5
	assert_true(session.set_tier(4))
	session.choose_faction("nature")
	for id in ["120021", "120031", "120041", "120101"]:
		session.run.deck.monsters.append(id)
	assert_eq(session.starting_crystal_bonus(), 3)
	assert_eq(session.starting_crystal_penalty(), 1)
	assert_eq(session.starting_crystals(), 5)
	enc = session.encounter({})
	assert_eq(int(enc.get("player_crystal_bonus", 0)), 3)
	assert_eq(int(enc.get("player_crystal_penalty", 0)), 1)


func test_fortune_enemy_equipment_has_no_campaign_pool_after_c5_fix() -> void:
	session.new_run()
	for node in session.nodes():
		var pool = node.get("pool", {})
		if pool is Dictionary:
			assert_false("fortune" in pool.get("kinds", []), "%s must not offer a Fortune pool" % str(node.get("id", "")))
			for kind in pool.get("kinds", []):
				assert_true(str(kind) in ["nature", "chaos", "war", "balance"])
	session.free()


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_completed_save_without_profile_flag_records_clear_on_load() -> void:
	_write_test_save(JSON.stringify({
		"version": 1, "phase": "complete", "faction": "war", "node": 19,
		"seed": 123, "deck": {"monsters": [], "items": []},
	}))
	var legacy = Session.new()
	legacy.save_path = TEST_SAVE
	legacy.run_log_path = TEST_LOG
	legacy.profile_path = TEST_PROFILE
	add_child(legacy)
	assert_eq(legacy.phase(), "complete")
	assert_eq(legacy.profile_clears(), 1, "old completed saves earn their clear on load")
	assert_eq(legacy.unlocked_tier(), 1)
	assert_true(bool(legacy.run.get("profile_recorded", false)))
	assert_true(FileAccess.file_exists(TEST_PROFILE))
	var history: Array = legacy.run_history()
	assert_eq(history.size(), 1, "old completed saves also write one history entry")
	assert_eq(str(history[0].get("result", "")), Session.RUN_RESULT_WON)
	assert_eq(int(history[0].get("cleared_nodes", 0)), 19)
	assert_eq(int(history[0].get("total_nodes", 0)), 19)
	assert_eq(str(history[0].get("faction", "")), "war")
	remove_child(legacy)
	legacy.free()
	var again = Session.new()
	again.save_path = TEST_SAVE
	again.run_log_path = TEST_LOG
	again.profile_path = TEST_PROFILE
	add_child(again)
	assert_eq(again.profile_clears(), 1, "a migrated completed save is counted once")
	assert_eq(again.run_history().size(), 1, "the history entry is not duplicated on reload")
	remove_child(again)
	again.free()


func test_profile_write_failure_keeps_clear_for_retry() -> void:
	session.new_run()
	session.choose_faction("war")
	session.run["node"] = session.nodes().size() - 1
	session.profile_path = "user://missing_shadow_road_dir/profile.json"
	session.save_error = ""
	session.finish_battle(true, 1)
	assert_eq(session.phase(), "complete")
	assert_eq(session.profile_clears(), 0)
	assert_false(bool(session.run.get("profile_recorded", false)))
	assert_ne(session.save_error, "", "the failed profile write is reported")
	var retry = Session.new()
	retry.save_path = TEST_SAVE
	retry.run_log_path = TEST_LOG
	retry.profile_path = TEST_PROFILE
	add_child(retry)
	assert_eq(retry.phase(), "complete")
	assert_eq(retry.profile_clears(), 1, "reloading retries the unrecorded clear")
	assert_eq(retry.unlocked_tier(), 1)
	assert_true(bool(retry.run.get("profile_recorded", false)))
	assert_eq(retry.save_error, "", "the successful retry clears the save error")
	assert_eq(retry.total_run_rounds(), 1, "the retried clear keeps the final battle rounds")
	assert_eq(int(retry.run_history()[0].get("rounds", 0)), 1)
	assert_eq(int(retry.run.get("rounds_recorded", 0)), 1)
	remove_child(retry)
	retry.free()


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_pending_rounds_survive_profile_failure_and_finish_is_guarded() -> void:
	session.new_run()
	session.choose_faction("war")
	session.profile_path = "user://missing_shadow_road_dir/profile.json"
	session.save_error = ""
	session.finish_battle(true, 3)
	assert_eq(session.phase(), "draft")
	assert_eq(int(session.run.get("rounds", 0)), 3)
	assert_eq(int(session.run.get("rounds_recorded", -1)), 0)
	assert_ne(session.save_error, "", "a failed round profile write stays reported")
	assert_eq(session.total_run_rounds(), 0)
	session.profile_path = TEST_PROFILE
	session.choose_draft_faction("war")
	if session.run.draft.is_empty():
		session.decline_reward()
	else:
		session.choose_recruit(str(session.run.draft[0]))
	session.finish_battle(false, 2)
	assert_eq(session.phase(), "failed")
	assert_eq(session.save_error, "", "a later successful profile write clears the error")
	assert_eq(session.total_run_rounds(), 5, "pending rounds from the failed write are kept")
	assert_eq(session.profile_defeats(), 1)
	var history: Array = session.run_history()
	assert_eq(history.size(), 1)
	assert_eq(int(history[0].get("rounds", 0)), 5)
	assert_eq(int(session.run.get("rounds_recorded", 0)), 5)
	# A second finish call on a finished run must not double-count anything.
	session.finish_battle(false, 7)
	assert_eq(session.profile_defeats(), 1)
	assert_eq(session.total_run_rounds(), 5)
	assert_eq(int(session.run.get("rounds", 0)), 5)
	assert_eq(session.run_history().size(), 1)


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_discovery_profile_migration_sanitize_and_save_failure() -> void:
	assert_eq(Session.PROFILE_VERSION, 5)
	assert_eq(session.discovered_card_count(), 0)
	assert_false(session.is_card_discovered("110011"))
	assert_false(session.discover_card("not_a_card"))
	var enemy_id := ""
	for raw_id in session.cards:
		if str(session.cards[raw_id].get("pool", "")) != "player":
			enemy_id = str(raw_id)
			break
	assert_ne(enemy_id, "")
	assert_eq(session.discover_cards(["110011", "110011", enemy_id, "missing"]), 1)
	assert_true(session.is_card_discovered("110011"))
	assert_false(session.is_card_discovered(enemy_id))
	assert_eq(session.discovered_card_ids(), ["110011"])
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.run_log_path = TEST_LOG
	reloaded.profile_path = TEST_PROFILE
	add_child(reloaded)
	assert_true(reloaded.is_card_discovered("110011"))
	remove_child(reloaded)
	reloaded.free()
	_write_test_profile(JSON.stringify({
		"version": 1, "clears": 2, "best_tier_cleared": 1,
		"highest_tier_unlocked": 2, "discovered_cards": ["110011"],
	}))
	var legacy = Session.new()
	legacy.save_path = TEST_SAVE
	legacy.run_log_path = TEST_LOG
	legacy.profile_path = TEST_PROFILE
	add_child(legacy)
	assert_eq(legacy.profile_clears(), 2)
	assert_eq(legacy.best_tier_cleared(), 1)
	assert_eq(legacy.unlocked_tier(), 2)
	assert_eq(legacy.discovered_card_count(), 0, "legacy profiles start with no discoveries")
	assert_eq(legacy.discover_cards([110011, "120021", "120021", enemy_id, "missing"]), 2)
	remove_child(legacy)
	legacy.free()
	var migrated = Session.new()
	migrated.save_path = TEST_SAVE
	migrated.run_log_path = TEST_LOG
	migrated.profile_path = TEST_PROFILE
	add_child(migrated)
	assert_eq(migrated.profile_clears(), 2)
	assert_eq(migrated.unlocked_tier(), 2)
	assert_eq(migrated.discovered_card_ids(), ["110011", "120021"])
	remove_child(migrated)
	migrated.free()
	_write_test_profile(JSON.stringify({"version": 2, "discovered_cards": "bad"}))
	var sanitized = Session.new()
	sanitized.save_path = TEST_SAVE
	sanitized.run_log_path = TEST_LOG
	sanitized.profile_path = TEST_PROFILE
	add_child(sanitized)
	assert_eq(sanitized.discovered_card_count(), 0)
	assert_true(sanitized.run_history().is_empty(), "v2 profiles load with an empty history")
	remove_child(sanitized)
	sanitized.free()
	session.profile = session._default_profile()
	session.save_error = ""
	session.profile_path = "user://missing_shadow_road_dir/profile.json"
	assert_eq(session.discover_cards(["110011"]), 0)
	assert_eq(session.discovered_card_count(), 0, "a failed profile write reverts discovery")
	assert_ne(session.save_error, "")
	session.profile_path = TEST_PROFILE
	assert_true(session.discover_card("110011"))
	assert_eq(session.discovered_card_count(), 1)
	assert_eq(session.save_error, "", "a later successful profile write clears its error")


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_starter_pack_recruit_and_training_discover_cards() -> void:
	session.new_run()
	session.choose_faction("war")
	var starter_ids: Array = session.deck_card_ids()
	var unique := {}
	for raw_id in starter_ids:
		unique[str(raw_id)] = true
	assert_eq(session.discovered_card_count(), unique.size())
	for raw_id in unique:
		assert_true(session.is_card_discovered(str(raw_id)))
	assert_true(FileAccess.file_exists(TEST_PROFILE))
	session.finish_battle(true, 1)
	session.choose_draft_faction("fortune")
	var pick := ""
	for raw_id in session.run.draft:
		if not session.is_card_discovered(str(raw_id)):
			pick = str(raw_id)
			break
	assert_ne(pick, "")
	var before_count: int = session.discovered_card_count()
	session.choose_recruit(pick)
	assert_true(session.is_card_discovered(pick), "recruited cards are discovered")
	assert_eq(session.discovered_card_count(), before_count + 1)
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.run_log_path = TEST_LOG
	reloaded.profile_path = TEST_PROFILE
	add_child(reloaded)
	assert_true(reloaded.is_card_discovered(pick))
	assert_eq(reloaded.discovered_card_count(), session.discovered_card_count())
	remove_child(reloaded)
	reloaded.free()
	Fixture.delete_user_file(TEST_PROFILE)
	session.profile = session._default_profile()
	session.new_run(Session.OPENING_PACK)
	session.choose_faction("nature")
	var collection := {}
	for raw_id in session.collection_card_ids():
		collection[str(raw_id)] = true
	assert_gt(collection.size(), 0)
	assert_eq(session.discovered_card_count(), collection.size(), "opening packs discover every collected card")
	for raw_id in collection:
		assert_true(session.is_card_discovered(str(raw_id)))
	Fixture.delete_user_file(TEST_PROFILE)
	session.profile = session._default_profile()
	var training: Array = session.training_card_ids()
	var expected := {}
	for raw_id in training:
		var id := Session.card_id(raw_id)
		if session._is_player_card(id):
			expected[id] = true
	assert_gt(expected.size(), 0)
	session.battle_active = true
	session.start_training()
	assert_false(session.battle_active, "starting training leaves campaign battle mode")
	assert_eq(session.discovered_card_count(), expected.size())
	assert_eq(session.discover_training_cards(), 0, "a second training visit adds nothing")
	for raw_id in expected:
		assert_true(session.is_card_discovered(str(raw_id)))


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_legacy_profile_with_active_run_discovers_owned_cards() -> void:
	session.new_run()
	session.choose_faction("war")
	var owned := {}
	for raw_id in session.deck_card_ids():
		owned[str(raw_id)] = true
	_write_test_profile(JSON.stringify({
		"version": 1, "clears": 2, "best_tier_cleared": 1, "highest_tier_unlocked": 2,
	}))
	var upgraded = Session.new()
	upgraded.save_path = TEST_SAVE
	upgraded.run_log_path = TEST_LOG
	upgraded.profile_path = TEST_PROFILE
	add_child(upgraded)
	assert_eq(upgraded.phase(), "route")
	assert_eq(upgraded.profile_clears(), 2)
	assert_eq(upgraded.unlocked_tier(), 2)
	assert_eq(upgraded.discovered_card_ids().size(), owned.size())
	for raw_id in owned:
		assert_true(upgraded.is_card_discovered(str(raw_id)), "owned cards from a v1 save load as discovered")
	remove_child(upgraded)
	upgraded.free()


func test_profile_clear_keeps_discovered_cards() -> void:
	session.new_run()
	session.choose_faction("war")
	var discovered_before: Array = session.discovered_card_ids()
	assert_gt(discovered_before.size(), 0)
	_complete_campaign()
	assert_eq(session.profile_clears(), 1)
	assert_eq(int(session.profile.get("version", 0)), Session.PROFILE_VERSION)
	for raw_id in discovered_before:
		assert_true(session.is_card_discovered(str(raw_id)), "profile clear keeps discoveries")
	assert_gte(session.discovered_card_count(), discovered_before.size())
	var history: Array = session.run_history()
	assert_eq(history.size(), 1)
	assert_eq(str(history[0].get("result", "")), Session.RUN_RESULT_WON)
	assert_eq(int(history[0].get("cleared_nodes", 0)), 19)
	assert_eq(int(history[0].get("total_nodes", 0)), 19)
	assert_eq(int(history[0].get("rounds", 0)), 19)


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_duo_starter_rejects_bad_starters_and_pack_needs_one_pick() -> void:
	session.faction_by_id["broken"] = {
		"id": "broken", "name": "Broken", "starter": {"monsters": ["missing"], "items": []},
	}
	session.new_run()
	session.choose_primary_faction("broken")
	assert_eq(session.phase(), "faction")
	assert_eq(session.faction_id(), "")
	var partial: Dictionary = session.faction_by_id["war"].duplicate(true)
	partial["id"] = "partial"
	partial["starter"]["monsters"] = partial["starter"]["monsters"].slice(0, 9)
	session.faction_by_id["partial"] = partial
	session.choose_primary_faction("partial")
	assert_eq(session.faction_id(), "")
	var neutral_only: Dictionary = session.faction_by_id["fortune"].duplicate(true)
	neutral_only["id"] = "neutral_only"
	var neutral_items: Array = []
	for _i in range(7):
		neutral_items.append("40003")
	neutral_only["starter"]["items"] = neutral_items
	session.faction_by_id["neutral_only"] = neutral_only
	session.choose_primary_faction("war")
	assert_true(session.awaiting_second_faction())
	session.choose_secondary_faction("partial")
	session.choose_secondary_faction("broken")
	session.choose_secondary_faction("neutral_only")
	assert_true(session.awaiting_second_faction())
	assert_true(session.run.deck.monsters.is_empty())
	# Pack draft opens all five faction packs, so one faction pick starts it.
	session.new_run(Session.OPENING_PACK)
	assert_false(session.awaiting_second_faction())
	session.choose_primary_faction("war")
	assert_eq(session.phase(), "build")
	assert_eq(session.faction_id(), "war")
	assert_eq(session.secondary_faction_id(), "")
	assert_false(session.awaiting_second_faction())
	session.choose_secondary_faction("fortune")
	assert_eq(session.secondary_faction_id(), "")
	assert_true(session.auto_build_deck())
	assert_true(session.finish_build())
	assert_eq(session.phase(), "route")
	assert_eq(session.warband_name(), "War warband")


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_duo_reward_draft_keeps_war_open_and_legacy_saves_load() -> void:
	session.new_run()
	session.choose_primary_faction("fortune")
	session.choose_secondary_faction("nature")
	assert_eq(session.phase(), "route")
	session.finish_battle(true)
	assert_eq(session.phase(), "draft")
	for fid in ["war", "fortune", "balance", "nature", "chaos"]:
		assert_gt(session.draft_offers_for(fid).size(), 0, "duo run still drafts from %s" % fid)
	session.choose_draft_faction("war")
	var pick := str(session.run.draft[0])
	assert_true("war" in session.cards[pick].get("kind_list", []))
	session.choose_recruit(pick)
	assert_eq(session.phase(), "route")
	assert_true(pick in session.deck_card_ids(), "a War reward joins a Fortune + Nature deck")
	assert_true(session.has_mixed_deck_bonus())
	# A legacy save without a partner loads as a solo warband.
	session.new_run()
	session.choose_faction("war")
	var legacy_run: Dictionary = session.run.duplicate(true)
	legacy_run.erase("secondary_faction")
	_write_test_save(JSON.stringify(legacy_run))
	var legacy = Session.new()
	legacy.save_path = TEST_SAVE
	legacy.run_log_path = TEST_LOG
	legacy.profile_path = TEST_PROFILE
	add_child(legacy)
	assert_eq(legacy.phase(), "route")
	assert_eq(legacy.secondary_faction_id(), "")
	assert_eq(legacy.warband_name(), "War warband")
	assert_eq(legacy.mixed_deck_card_count(), 0)
	remove_child(legacy)
	legacy.free()
	# A partner without a valid primary, equal to the primary, or unknown is cleared on load.
	var orphan_run: Dictionary = session.run.duplicate(true)
	orphan_run["faction"] = ""
	orphan_run["secondary_faction"] = "fortune"
	_write_test_save(JSON.stringify(orphan_run))
	var orphan = Session.new()
	orphan.save_path = TEST_SAVE
	orphan.run_log_path = TEST_LOG
	orphan.profile_path = TEST_PROFILE
	add_child(orphan)
	assert_eq(orphan.secondary_faction_id(), "", "a partner with no primary is cleared")
	assert_eq(orphan.warband_name(), "Warband")
	remove_child(orphan)
	orphan.free()
	var bad_primary_run: Dictionary = session.run.duplicate(true)
	bad_primary_run["faction"] = "bogus"
	bad_primary_run["secondary_faction"] = "fortune"
	_write_test_save(JSON.stringify(bad_primary_run))
	var bad_primary = Session.new()
	bad_primary.save_path = TEST_SAVE
	bad_primary.run_log_path = TEST_LOG
	bad_primary.profile_path = TEST_PROFILE
	add_child(bad_primary)
	assert_eq(bad_primary.faction_id(), "", "an unknown primary faction is cleared on load")
	assert_eq(bad_primary.secondary_faction_id(), "", "a partner with an unknown primary is cleared")
	assert_false(bad_primary.awaiting_second_faction())
	remove_child(bad_primary)
	bad_primary.free()
	var corrupt_run: Dictionary = session.run.duplicate(true)
	corrupt_run["secondary_faction"] = "war"
	_write_test_save(JSON.stringify(corrupt_run))
	var corrupt = Session.new()
	corrupt.save_path = TEST_SAVE
	corrupt.run_log_path = TEST_LOG
	corrupt.profile_path = TEST_PROFILE
	add_child(corrupt)
	assert_eq(corrupt.secondary_faction_id(), "")
	remove_child(corrupt)
	corrupt.free()
	var unknown_run: Dictionary = session.run.duplicate(true)
	unknown_run["secondary_faction"] = "bogus"
	_write_test_save(JSON.stringify(unknown_run))
	var unknown = Session.new()
	unknown.save_path = TEST_SAVE
	unknown.run_log_path = TEST_LOG
	unknown.profile_path = TEST_PROFILE
	add_child(unknown)
	assert_eq(unknown.secondary_faction_id(), "")
	remove_child(unknown)
	unknown.free()
	# A partner saved during the first-pick phase is cleared so step 2 opens.
	var faction_run: Dictionary = session.run.duplicate(true)
	faction_run["phase"] = "faction"
	faction_run["faction"] = "war"
	faction_run["secondary_faction"] = "fortune"
	_write_test_save(JSON.stringify(faction_run))
	var faction_reload = Session.new()
	faction_reload.save_path = TEST_SAVE
	faction_reload.run_log_path = TEST_LOG
	faction_reload.profile_path = TEST_PROFILE
	add_child(faction_reload)
	assert_eq(faction_reload.phase(), "faction")
	assert_eq(faction_reload.faction_id(), "war")
	assert_eq(faction_reload.secondary_faction_id(), "")
	assert_true(faction_reload.awaiting_second_faction())
	remove_child(faction_reload)
	faction_reload.free()
	# Old opening saves restart at the first faction pick with no partner.
	var opening_run: Dictionary = session.run.duplicate(true)
	opening_run["phase"] = "opening"
	opening_run["secondary_faction"] = "fortune"
	_write_test_save(JSON.stringify(opening_run))
	var upgraded = Session.new()
	upgraded.save_path = TEST_SAVE
	upgraded.run_log_path = TEST_LOG
	upgraded.profile_path = TEST_PROFILE
	add_child(upgraded)
	assert_eq(upgraded.phase(), "faction")
	assert_eq(upgraded.faction_id(), "")
	assert_eq(upgraded.secondary_faction_id(), "")
	remove_child(upgraded)
	upgraded.free()


func test_duo_starter_rejects_missing_or_invalid_duo_split_data() -> void:
	session.new_run()
	assert_eq(session.duo_partner_cards("war").get("monsters", []).size(), 3)
	assert_eq(session.duo_partner_cards("war").get("items", []).size(), 2)
	assert_true(session.duo_partner_cards("bogus").is_empty())
	var no_duo: Dictionary = session.faction_by_id["war"].duplicate(true)
	no_duo["id"] = "no_duo"
	no_duo.erase("duo")
	session.faction_by_id["no_duo"] = no_duo
	var bad_partner: Dictionary = session.faction_by_id["fortune"].duplicate(true)
	bad_partner["id"] = "bad_partner"
	bad_partner["duo"]["partner"]["monsters"][0] = "110011"
	session.faction_by_id["bad_partner"] = bad_partner
	var bad_core: Dictionary = session.faction_by_id["fortune"].duplicate(true)
	bad_core["id"] = "bad_core"
	bad_core["duo"]["core"]["items"] = (bad_core["duo"]["core"]["items"] as Array).slice(0, 2)
	session.faction_by_id["bad_core"] = bad_core
	var dup_partner: Dictionary = session.faction_by_id["nature"].duplicate(true)
	dup_partner["id"] = "dup_partner"
	dup_partner["duo"]["partner"]["items"][1] = dup_partner["duo"]["partner"]["items"][0]
	session.faction_by_id["dup_partner"] = dup_partner
	var extra_partner: Dictionary = session.faction_by_id["war"].duplicate(true)
	extra_partner["id"] = "extra_partner"
	(extra_partner["duo"]["partner"]["monsters"] as Array).append("bogus")
	session.faction_by_id["extra_partner"] = extra_partner
	for bad in ["no_duo", "bad_partner", "bad_core", "dup_partner", "extra_partner"]:
		assert_true(session.duo_partner_cards(bad).is_empty(), "%s should not give partner cards" % bad)
		session.choose_primary_faction("war")
		session.choose_secondary_faction(bad)
		assert_true(session.awaiting_second_faction(), "%s is rejected as a partner" % bad)
		assert_true(session.run.deck.monsters.is_empty())
		session.clear_primary_faction()
	# A primary with invalid duo data is rejected at step 1, with no stuck step 2.
	session.choose_primary_faction("bad_core")
	assert_eq(session.faction_id(), "")
	assert_false(session.awaiting_second_faction())
	session.choose_secondary_faction("fortune")
	assert_eq(session.secondary_faction_id(), "")
	assert_true(session.run.deck.monsters.is_empty())

# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_run_history_tracks_defeats_retries_wins_and_cap() -> void:
	assert_eq(Session.PROFILE_VERSION, 5)
	assert_eq(Session.MAX_RUN_HISTORY, 20)
	assert_true(session.run_history().is_empty())
	assert_eq(session.profile_defeats(), 0)
	assert_eq(session.total_run_rounds(), 0)
	session.profile["highest_tier_unlocked"] = 2
	session.new_run()
	assert_eq(int(session.run.get("rounds", -1)), 0)
	assert_true(session.set_tier(1))
	session.choose_primary_faction("war")
	session.choose_secondary_faction("fortune")
	var run_seed: int = session.run_seed()
	session.finish_battle(false, 6)
	assert_eq(session.phase(), "failed")
	assert_eq(int(session.run.get("rounds", 0)), 6)
	assert_eq(session.run_history().size(), 1)
	var failed: Dictionary = session.run_history()[0]
	assert_eq(str(failed.get("result", "")), Session.RUN_RESULT_FAILED)
	assert_eq(str(failed.get("faction", "")), "war")
	assert_eq(str(failed.get("secondary_faction", "")), "fortune")
	assert_eq(str(failed.get("opening", "")), Session.OPENING_STARTER)
	assert_eq(int(failed.get("tier", 0)), 1)
	assert_eq(int(failed.get("run_seed", 0)), run_seed)
	assert_eq(int(failed.get("cleared_nodes", 0)), 0)
	assert_eq(int(failed.get("total_nodes", 0)), 19)
	assert_eq(str(failed.get("last_node", "")), "w1")
	assert_eq(str(failed.get("last_node_name", "")), "Forest Trail")
	assert_eq(int(failed.get("rounds", 0)), 6)
	assert_false(str(failed.get("ended_at", "")).is_empty())
	assert_eq(session.profile_defeats(), 1)
	assert_eq(session.total_run_rounds(), 6)
	var saved = Session.new()
	saved.save_path = TEST_SAVE
	saved.run_log_path = TEST_LOG
	saved.profile_path = TEST_PROFILE
	add_child(saved)
	assert_eq(saved.run_history().size(), 1, "history persists across reloads")
	assert_eq(int(saved.run_history()[0].get("rounds", 0)), 6)
	assert_eq(saved.profile_defeats(), 1)
	assert_eq(saved.total_run_rounds(), 6)
	remove_child(saved)
	saved.free()
	# Retry, win one node and fail on the next: one entry updates in place.
	session.retry_current()
	session.finish_battle(true, 4)
	assert_eq(session.phase(), "draft")
	session.choose_draft_faction("war")
	if session.run.draft.is_empty():
		session.decline_reward()
	else:
		session.choose_recruit(str(session.run.draft[0]))
	session.finish_battle(false, 5)
	var updated: Array = session.run_history()
	assert_eq(updated.size(), 1, "a retried run keeps one history entry")
	assert_eq(str(updated[0].get("result", "")), Session.RUN_RESULT_FAILED)
	assert_eq(int(updated[0].get("cleared_nodes", 0)), 1)
	assert_eq(str(updated[0].get("last_node", "")), "w2")
	assert_eq(str(updated[0].get("last_node_name", "")), "Wolf Den")
	assert_eq(int(updated[0].get("rounds", 0)), 15)
	assert_eq(session.profile_defeats(), 2)
	assert_eq(session.total_run_rounds(), 15)
	# Finishing the run turns the same entry into a win without a duplicate.
	session.retry_current()
	_complete_campaign()
	assert_eq(session.profile_clears(), 1)
	assert_eq(session.best_tier_cleared(), 1)
	var finished: Array = session.run_history()
	assert_eq(finished.size(), 1)
	var won: Dictionary = finished[0]
	var all_nodes: Array = session.nodes()
	var final_node: Dictionary = all_nodes[all_nodes.size() - 1]
	assert_eq(str(won.get("result", "")), Session.RUN_RESULT_WON)
	assert_eq(int(won.get("cleared_nodes", 0)), 19)
	assert_eq(int(won.get("total_nodes", 0)), 19)
	assert_eq(str(won.get("last_node", "")), str(final_node.get("id", "")))
	assert_eq(str(won.get("last_node_name", "")), str(final_node.get("name", "")))
	assert_eq(int(won.get("rounds", 0)), 33)
	assert_eq(session.profile_defeats(), 2)
	assert_eq(session.total_run_rounds(), 33)
	# A second finish call on a completed run must not add clears or rounds.
	session.finish_battle(true, 9)
	assert_eq(session.profile_clears(), 1)
	assert_eq(session.total_run_rounds(), 33)
	assert_eq(int(session.run.get("rounds", 0)), 33)
	assert_eq(int(session.run_history()[0].get("rounds", 0)), 33)
	# A second run adds a newest-first entry and keeps the first run.
	session.new_run()
	session.choose_faction("chaos")
	var second_seed: int = session.run_seed()
	session.finish_battle(false, 3)
	var history: Array = session.run_history()
	assert_eq(history.size(), 2)
	assert_eq(int(history[0].get("run_seed", 0)), second_seed)
	assert_eq(str(history[0].get("faction", "")), "chaos")
	assert_eq(str(history[0].get("secondary_faction", "")), "")
	assert_eq(str(history[0].get("result", "")), Session.RUN_RESULT_FAILED)
	assert_eq(int(history[1].get("run_seed", 0)), run_seed)
	assert_eq(str(history[1].get("result", "")), Session.RUN_RESULT_WON)
	assert_eq(session.profile_defeats(), 3)
	assert_eq(session.total_run_rounds(), 36)
	# The history keeps only the newest 20 runs while lifetime totals keep counting.
	var seeds: Array = []
	for _i in range(Session.MAX_RUN_HISTORY + 2):
		session.new_run()
		session.choose_faction("war")
		seeds.append(session.run_seed())
		session.finish_battle(false, 1)
	history = session.run_history()
	assert_eq(history.size(), Session.MAX_RUN_HISTORY)
	assert_eq(int(history[0].get("run_seed", 0)), int(seeds[seeds.size() - 1]))
	assert_eq(int(history[history.size() - 1].get("run_seed", 0)), int(seeds[seeds.size() - Session.MAX_RUN_HISTORY]))
	assert_eq(session.profile_clears(), 1)
	assert_eq(session.profile_defeats(), 3 + Session.MAX_RUN_HISTORY + 2)
	assert_eq(session.total_run_rounds(), 36 + Session.MAX_RUN_HISTORY + 2)

# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_run_history_loader_sanitizes_and_caps() -> void:
	_write_test_profile(JSON.stringify({
		"version": 3, "clears": 2, "defeats": -5, "total_rounds": 77,
		"highest_tier_unlocked": 2, "discovered_cards": ["110011"],
		"run_history": [
			"junk",
			{"faction": "unknown"},
			{
				"faction": "war", "secondary_faction": "war", "opening": "bogus",
				"tier": 99, "result": "bogus", "cleared_nodes": 99, "total_nodes": 999,
				"last_node": "w2", "last_node_name": "", "rounds": -4,
				"run_seed": -9, "ended_at": 5,
			},
			{
				"faction": "fortune", "secondary_faction": "nature", "opening": "pack",
				"tier": -2, "result": "won", "cleared_nodes": 3, "total_nodes": 19,
				"last_node": "w4", "last_node_name": "Boarlord's Camp", "rounds": 7,
				"run_seed": 42, "ended_at": "2026-01-01T00:00:00",
			},
		],
	}))
	var cleaned = Session.new()
	cleaned.save_path = TEST_SAVE
	cleaned.run_log_path = TEST_LOG
	cleaned.profile_path = TEST_PROFILE
	add_child(cleaned)
	assert_eq(cleaned.profile_clears(), 2)
	assert_eq(cleaned.profile_defeats(), 0)
	assert_eq(cleaned.total_run_rounds(), 77)
	assert_eq(cleaned.unlocked_tier(), 2)
	assert_true(cleaned.is_card_discovered("110011"))
	var history: Array = cleaned.run_history()
	assert_eq(history.size(), 2)
	var war_entry: Dictionary = history[0]
	assert_eq(str(war_entry.get("secondary_faction", "")), "")
	assert_eq(str(war_entry.get("opening", "")), Session.OPENING_STARTER)
	assert_eq(int(war_entry.get("tier", -1)), cleaned.tier_count())
	assert_eq(str(war_entry.get("result", "")), Session.RUN_RESULT_FAILED)
	assert_eq(int(war_entry.get("total_nodes", 0)), 19)
	assert_eq(int(war_entry.get("cleared_nodes", 0)), 19)
	assert_eq(str(war_entry.get("last_node", "")), "w2")
	assert_eq(str(war_entry.get("last_node_name", "")), "Wolf Den")
	assert_eq(int(war_entry.get("rounds", -1)), 0)
	assert_eq(int(war_entry.get("run_seed", -1)), 0)
	var pack_entry: Dictionary = history[1]
	assert_eq(str(pack_entry.get("secondary_faction", "")), "nature")
	assert_eq(str(pack_entry.get("opening", "")), Session.OPENING_PACK)
	assert_eq(int(pack_entry.get("tier", -1)), 0)
	assert_eq(str(pack_entry.get("result", "")), Session.RUN_RESULT_WON)
	assert_eq(int(pack_entry.get("cleared_nodes", 0)), 3)
	assert_eq(str(pack_entry.get("last_node_name", "")), "Boarlord's Camp")
	assert_eq(int(pack_entry.get("rounds", 0)), 7)
	assert_eq(int(pack_entry.get("run_seed", 0)), 42)
	assert_eq(str(pack_entry.get("ended_at", "")), "2026-01-01T00:00:00")
	remove_child(cleaned)
	cleaned.free()
	var many: Array = []
	for i in range(Session.MAX_RUN_HISTORY + 5):
		many.append({
			"faction": "nature", "opening": "pack", "tier": 0, "result": "won",
			"total_nodes": 19, "cleared_nodes": 19, "last_node": "w1",
			"last_node_name": "Forest Trail", "rounds": 2, "run_seed": i + 1,
		})
	_write_test_profile(JSON.stringify({"version": 3, "run_history": many}))
	var capped = Session.new()
	capped.save_path = TEST_SAVE
	capped.run_log_path = TEST_LOG
	capped.profile_path = TEST_PROFILE
	add_child(capped)
	var capped_history: Array = capped.run_history()
	assert_eq(capped_history.size(), Session.MAX_RUN_HISTORY)
	assert_eq(int(capped_history[0].get("run_seed", 0)), 1)
	assert_eq(int(capped_history[capped_history.size() - 1].get("run_seed", 0)), Session.MAX_RUN_HISTORY)
	remove_child(capped)
	capped.free()
	_write_test_profile(JSON.stringify({"version": 3, "run_history": "bad"}))
	var bad_history = Session.new()
	bad_history.save_path = TEST_SAVE
	bad_history.run_log_path = TEST_LOG
	bad_history.profile_path = TEST_PROFILE
	add_child(bad_history)
	assert_true(bad_history.run_history().is_empty())
	remove_child(bad_history)
	bad_history.free()


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_hydra_unlock_encounter_persistent_damage_and_slay() -> void:
	var base: Dictionary = loaded.get("setup", {}).duplicate(true)
	assert_false(base.is_empty())
	session.new_run()
	session.choose_faction("war")
	assert_false(session.hydra_unlocked(), "Hydra is locked before the first clear")
	assert_false(session.hydra_available())
	assert_false(session.begin_hydra_battle())
	assert_false(session.battle_active)
	assert_eq(session.hydra_hp(), 100)
	assert_eq(session.hydra_heads(), 5)
	assert_eq(session.hydra_status_text(), "Chromatic Hydra  ·  100 / 100 HP  ·  5 heads remain")
	assert_false(session.finish_hydra_battle(false, 1, 50), "no Hydra result before a clear")
	_complete_campaign()
	assert_eq(session.profile_clears(), 1)
	assert_true(session.hydra_unlocked())
	assert_true(session.hydra_available())
	var enc: Dictionary = session.hydra_encounter(base)
	assert_eq(str(enc.get("battle_id", "")), "hydra")
	assert_eq(str(enc.get("title", "")), "The Chromatic Hydra")
	assert_eq(str(enc.get("enemy_name", "")), "Chromatic Hydra")
	assert_eq(enc.get("enemy_deck", {}).get("monsters", []), ["990001"])
	assert_eq(enc.get("enemy_deck", {}).get("items", []), [])
	assert_eq(enc.get("player_deck", {}), session.run.get("deck", {}))
	assert_false(enc.has("opening_hand"), "post-game fight draws a fresh opening hand")
	assert_true(bool(enc.get("hydra_fight", false)))
	assert_eq(int(enc.get("enemy_power", {}).get("start_hp", -1)), 100)
	assert_eq(int(enc.get("enemy_power", {}).get("max_hp", -1)), 100)
	assert_eq(str(enc.get("enemy_power", {}).get("id", "")), "hydra")
	assert_eq(int(enc.get("player_crystal_bonus", -1)), session.starting_crystal_bonus())
	assert_eq(int(enc.get("player_crystal_penalty", -1)), session.starting_crystal_penalty())
	assert_eq(BattleContent.validate_content(session.cards, enc).size(), 0)
	assert_true(session.begin_hydra_battle())
	assert_true(session.battle_active)
	assert_true(session.hydra_battle_active)
	var rounds_before: int = session.total_run_rounds()
	assert_true(session.finish_hydra_battle(false, 6, 58))
	assert_false(session.battle_active)
	assert_false(session.hydra_battle_active)
	assert_true(session.return_to_route)
	assert_eq(session.hydra_hp(), 58, "damage persists on the profile")
	assert_eq(session.hydra_heads(), 3)
	assert_eq(session.hydra_status_text(), "Chromatic Hydra  ·  58 / 100 HP  ·  3 heads remain")
	assert_eq(session.total_run_rounds(), rounds_before + 6)
	assert_eq(session.phase(), "complete", "the Hydra result never advances the campaign node")
	assert_true(bool(session.run.get("hydra_attempted", false)))
	assert_false(session.hydra_available(), "one attempt per completed run")
	assert_false(session.begin_hydra_battle())
	assert_false(session.finish_hydra_battle(false, 2, 20), "a finished attempt cannot be resubmitted")
	assert_eq(session.hydra_hp(), 58)
	var entries: Array = session.run_log.get("entries", [])
	var hydra_entry: Dictionary = entries[entries.size() - 1]
	assert_eq(str(hydra_entry.get("event", "")), "hydra")
	assert_eq(int(hydra_entry.get("damage", 0)), 42)
	assert_false(bool(hydra_entry.get("won", true)))
	var formatted: String = RunLog.new().format_entry(hydra_entry, {})
	assert_eq(formatted, "HYDRA | SURVIVED | 42 damage | hp 100 -> 58 | 6 rounds")
	var saved_rounds: int = session.total_run_rounds()
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.run_log_path = TEST_LOG
	reloaded.profile_path = TEST_PROFILE
	add_child(reloaded)
	assert_eq(reloaded.phase(), "complete")
	assert_eq(reloaded.hydra_hp(), 58, "Hydra HP survives reload")
	assert_eq(reloaded.hydra_heads(), 3)
	assert_eq(reloaded.total_run_rounds(), saved_rounds)
	assert_true(bool(reloaded.run.get("hydra_attempted", false)))
	assert_false(reloaded.hydra_available())
	assert_false(reloaded.finish_hydra_battle(false, 1, 50))
	remove_child(reloaded)
	reloaded.free()
	# A second completed run gets one more attempt at the wounded Hydra.
	session.new_run()
	session.choose_faction("war")
	assert_false(session.hydra_available())
	_complete_campaign()
	assert_true(session.hydra_available())
	var enc2: Dictionary = session.hydra_encounter(base)
	assert_eq(int(enc2.get("enemy_power", {}).get("start_hp", -1)), 58)
	assert_true(session.begin_hydra_battle())
	var before_kill: int = session.total_run_rounds()
	assert_true(session.finish_hydra_battle(true, 5, 0))
	assert_eq(session.hydra_hp(), 0, "a kill resets current HP to zero")
	assert_eq(session.hydra_heads(), 0)
	assert_eq(session.hydra_clears(), 1)
	assert_eq(session.hydra_status_text(), "Chromatic Hydra slain  ·  1 clear")
	assert_eq(session.total_run_rounds(), before_kill + 5)
	assert_false(session.hydra_available())
	var slain_enc: Dictionary = session.hydra_encounter(base)
	assert_false(slain_enc.has("hydra_fight"), "a slain Hydra returns the base setup")
	var last_entry: Dictionary = session.run_log.entries[session.run_log.entries.size() - 1]
	assert_eq(RunLog.new().format_entry(last_entry, {}), "HYDRA | SLAIN | 58 damage | hp 58 -> 0 | 5 rounds")
	# Later completed runs cannot challenge a slain Hydra.
	session.new_run()
	session.choose_faction("war")
	_complete_campaign()
	assert_true(session.hydra_unlocked())
	assert_false(session.hydra_available())
	assert_false(session.finish_hydra_battle(true, 1, 0), "a slain Hydra cannot be cleared again")
	assert_eq(session.hydra_clears(), 1)
	var final = Session.new()
	final.save_path = TEST_SAVE
	final.run_log_path = TEST_LOG
	final.profile_path = TEST_PROFILE
	add_child(final)
	assert_eq(final.hydra_hp(), 0)
	assert_eq(final.hydra_clears(), 1)
	assert_eq(final.hydra_status_text(), "Chromatic Hydra slain  ·  1 clear")
	remove_child(final)
	final.free()


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_hydra_profile_migration_cleaning_and_save_failure() -> void:
	var legacy = Session.new()
	legacy.save_path = TEST_SAVE
	legacy.run_log_path = TEST_LOG
	legacy.profile_path = TEST_PROFILE
	_write_test_profile(JSON.stringify({"version": 3, "clears": 2, "run_history": []}))
	add_child(legacy)
	assert_eq(int(legacy.profile.get("version", 0)), Session.PROFILE_VERSION)
	assert_eq(legacy.hydra_hp(), 100, "v3 profiles start with a full Hydra")
	assert_eq(legacy.hydra_clears(), 0)
	assert_eq(legacy.hydra_heads(), 5)
	remove_child(legacy)
	legacy.free()
	_write_test_profile(JSON.stringify({"version": 4, "clears": 1, "hydra_hp": -40, "hydra_clears": "bad"}))
	var clamped = Session.new()
	clamped.save_path = TEST_SAVE
	clamped.run_log_path = TEST_LOG
	clamped.profile_path = TEST_PROFILE
	add_child(clamped)
	assert_eq(clamped.hydra_hp(), 0, "Hydra HP clamps at 0")
	assert_eq(clamped.hydra_clears(), 0)
	assert_eq(clamped.hydra_heads(), 0)
	remove_child(clamped)
	clamped.free()
	_write_test_profile(JSON.stringify({"version": 4, "clears": 1, "hydra_hp": "77", "hydra_clears": 3}))
	var parsed = Session.new()
	parsed.save_path = TEST_SAVE
	parsed.run_log_path = TEST_LOG
	parsed.profile_path = TEST_PROFILE
	add_child(parsed)
	assert_eq(parsed.hydra_hp(), 77)
	assert_eq(parsed.hydra_clears(), 3)
	assert_eq(parsed.hydra_heads(), 4)
	remove_child(parsed)
	parsed.free()
	_write_test_profile(JSON.stringify({"version": 4, "clears": 1, "hydra_hp": 15, "hydra_clears": 0}))
	var one_head = Session.new()
	one_head.save_path = TEST_SAVE
	one_head.run_log_path = TEST_LOG
	one_head.profile_path = TEST_PROFILE
	add_child(one_head)
	assert_eq(one_head.hydra_heads(), 1)
	assert_eq(one_head.hydra_status_text(), "Chromatic Hydra  ·  15 / 100 HP  ·  1 head remains")
	remove_child(one_head)
	one_head.free()
	_write_test_profile(JSON.stringify({"version": 4, "clears": 1, "hydra_hp": "bad", "hydra_clears": -2}))
	var cleaned = Session.new()
	cleaned.save_path = TEST_SAVE
	cleaned.run_log_path = TEST_LOG
	cleaned.profile_path = TEST_PROFILE
	add_child(cleaned)
	assert_eq(cleaned.hydra_hp(), 100, "bad HP falls back to full")
	assert_eq(cleaned.hydra_clears(), 0)
	remove_child(cleaned)
	cleaned.free()
	_write_test_profile(JSON.stringify({"version": 99, "clears": 5, "hydra_hp": 5}))
	var rejected = Session.new()
	rejected.save_path = TEST_SAVE
	rejected.run_log_path = TEST_LOG
	rejected.profile_path = TEST_PROFILE
	add_child(rejected)
	assert_eq(rejected.hydra_hp(), 100, "unknown profile versions are ignored")
	assert_eq(rejected.profile_clears(), 0)
	remove_child(rejected)
	rejected.free()
	# Save failure leaves the Hydra undamaged and the attempt unused.
	Fixture.delete_user_file(TEST_SAVE)
	Fixture.delete_user_file(TEST_LOG)
	Fixture.delete_user_file(RunLog.text_path_for(TEST_LOG))
	session.profile = session._default_profile()
	session.run = {}
	session.profile_path = TEST_PROFILE
	session.new_run()
	session.choose_faction("war")
	_complete_campaign()
	assert_true(session.hydra_available())
	var rounds_before: int = session.total_run_rounds()
	session.profile_path = "user://missing_shadow_road_dir/profile.json"
	session.save_error = ""
	assert_false(session.finish_hydra_battle(false, 4, 80))
	assert_eq(session.hydra_hp(), 100, "a failed profile write leaves the Hydra undamaged")
	assert_false(bool(session.run.get("hydra_attempted", false)))
	assert_true(session.hydra_available(), "an unsaved attempt is not consumed")
	assert_eq(session.total_run_rounds(), rounds_before)
	assert_ne(session.save_error, "")
	session.profile_path = TEST_PROFILE
	assert_true(session.finish_hydra_battle(false, 4, 80))
	assert_eq(session.hydra_hp(), 80)
	assert_eq(session.total_run_rounds(), rounds_before + 4)
	assert_eq(session.save_error, "")
	assert_true(bool(session.run.get("hydra_attempted", false)))


# dup-ok: scenario test repeats standard campaign session setup and assertions
func test_hydra_run_save_failure_leaves_profile_and_attempt_unchanged() -> void:
	session.new_run()
	session.choose_faction("war")
	_complete_campaign()
	assert_true(session.hydra_available())
	var rounds_before: int = session.total_run_rounds()
	session.save_path = "user://missing_shadow_road_dir/run.json"
	session.profile_path = TEST_PROFILE
	session.save_error = ""
	assert_false(session.finish_hydra_battle(false, 3, 70))
	assert_eq(session.hydra_hp(), 100, "a failed run write leaves the Hydra undamaged")
	assert_false(bool(session.run.get("hydra_attempted", false)))
	assert_true(session.hydra_available(), "an unsaved attempt is not consumed")
	assert_eq(session.total_run_rounds(), rounds_before)
	assert_ne(session.save_error, "")
	session.save_path = TEST_SAVE
	assert_true(session.finish_hydra_battle(false, 3, 70))
	assert_eq(session.hydra_hp(), 70)
	assert_eq(session.total_run_rounds(), rounds_before + 3)
	assert_eq(session.save_error, "")
	assert_true(bool(session.run.get("hydra_attempted", false)))


# dup-ok: campaign run tests share the standard save reload fixture block
func test_route_branches_add_options_resolve_and_persist() -> void:
	session.new_run()
	session.choose_faction("war")
	assert_eq(session.nodes().size(), 19, "main route keeps 19 steps")
	assert_eq(session.all_nodes().size(), 26, "seven branch alternatives are authored")
	var branch_ids := {}
	for node in session.nodes():
		if not node.has("branch"):
			continue
		var branches: Array = node.branch
		assert_eq(branches.size(), 1)
		var alt: Dictionary = branches[0]
		var alt_id := str(alt.get("id", ""))
		assert_false(branch_ids.has(alt_id))
		branch_ids[alt_id] = true
		assert_false(str(alt.get("name", "")).is_empty())
		assert_ne(str(alt.get("enemyName", "")), str(node.get("enemyName", "")))
		assert_false(str(alt.get("desc", "")).is_empty())
		assert_true(alt.get("pool") is Dictionary, "branches use a tuned enemy pool")
		assert_eq(int(alt.get("hp", -1)), int(node.get("hp", -2)))
		assert_eq(int(alt.get("exp", -1)), int(node.get("exp", -2)))
	assert_eq(branch_ids.size(), 7)
	assert_eq(session.node_options().size(), 1, "step 0 has only the main node")
	assert_false(session.choose_route_node("w2b"), "a branch cannot be picked early")
	session.run["node"] = 1
	var options: Array = session.node_options()
	assert_eq(options.size(), 2)
	assert_eq(str((options[0] as Dictionary).id), "w2")
	assert_eq(str((options[1] as Dictionary).id), "w2b")
	assert_eq(str(session.current_node().id), "w2", "main path stays the default")
	assert_false(session.choose_route_node("not_a_node"))
	assert_true(session.choose_route_node("w2b"))
	assert_eq(str(session.current_node().id), "w2b")
	assert_eq(str(session.current_node().name), "Briar Hollow")
	assert_eq(str(session.chosen_route_node_id(1)), "w2b")
	assert_eq(str(session.chosen_route_node_id(0)), "")
	assert_eq(str(session.run.route_path.get("1", "")), "w2b")
	assert_eq(session.nodes().size(), 19, "branch choice never adds steps")
	assert_eq(str(session.current_act().id), "act1")
	var base := {"enemy_deck": {"name": "x", "monsters": [], "items": []}}
	var enc: Dictionary = session.encounter(base)
	assert_eq(str(enc.get("battle_id", "")), "w2b")
	assert_eq(str(enc.get("title", "")), "Briar Hollow")
	assert_eq(enc.get("player_upgrades", null), {})
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.profile_path = TEST_PROFILE
	reloaded.run_log_path = TEST_LOG
	add_child(reloaded)
	assert_eq(str(reloaded.current_node().id), "w2b", "route choice survives save load")
	assert_eq(str(reloaded.chosen_route_node_id(1)), "w2b")
	assert_eq(str(reloaded.encounter(base).get("battle_id", "")), "w2b")
	remove_child(reloaded)
	reloaded.free()
	# Every later fork step offers exactly two nodes and can resolve its branch.
	var expected := {2: "w3b", 6: "c2b", 7: "c3b", 11: "e2b", 12: "e3b", 16: "s2b"}
	for step in expected:
		session.run["node"] = int(step)
		assert_eq(session.node_options().size(), 2, "step %d offers a fork" % int(step))
		var alt_id := str(expected[step])
		assert_eq(str((session.node_options()[1] as Dictionary).id), alt_id)
		assert_eq(str(session.current_node().id), str((session.node_options()[0] as Dictionary).id))
		assert_true(session.choose_route_node(alt_id), "step %d accepts its branch" % int(step))
		assert_eq(str(session.current_node().id), alt_id)
		assert_eq(str(session.encounter(base).get("battle_id", "")), alt_id)
	# A legacy save without route fields loads with empty defaults.
	_write_test_save(JSON.stringify({
		"version": 1, "seed": 7, "node": 1, "phase": "route",
		"faction": "war", "deck": {"monsters": ["110011"], "items": []},
	}))
	var legacy = Session.new()
	legacy.save_path = TEST_SAVE
	legacy.profile_path = TEST_PROFILE
	legacy.run_log_path = TEST_LOG
	add_child(legacy)
	assert_eq(legacy.run.route_path, {})
	assert_eq(legacy.run.card_upgrades, {})
	assert_eq(str(legacy.run.camp_forged), "")
	assert_eq(str(legacy.current_node().id), "w2")
	remove_child(legacy)
	legacy.free()


# dup-ok: campaign run tests share the standard save reload fixture block
func test_forge_camp_upgrades_cards_and_persists() -> void:
	session.new_run()
	session.choose_faction("war")
	_reach_act_two_camp()
	session.choose_camp_option("forge")
	assert_eq(session.phase(), "forge")
	var eligible: Array = session.forge_card_ids()
	assert_gt(eligible.size(), 0, "owned battle cards can be forged")
	var deck_ids: Array = session.deck_card_ids()
	var target := ""
	for raw_id in eligible:
		if str(raw_id) in deck_ids:
			target = str(raw_id)
			break
	assert_ne(target, "", "a deck card is eligible for the forge test")
	assert_true(session.can_upgrade_card(target))
	assert_false(session.can_upgrade_card("not_owned"))
	assert_false(session.upgrade_card("not_owned"))
	assert_eq(session.phase(), "forge")
	session.cancel_forge()
	assert_eq(session.phase(), "camp")
	assert_eq(session.card_upgrade(target), 0, "cancel leaves the card unforged")
	session.choose_camp_option("forge")
	assert_true(session.upgrade_card(target))
	assert_eq(session.phase(), "route")
	assert_eq(session.card_upgrade(target), 1)
	assert_eq(int(session.run.card_upgrades.get(target, 0)), 1)
	assert_eq(str(session.run.camp_forged), "")
	assert_true(target in session.upgraded_card_ids())
	var base_card: Dictionary = session.cards[target]
	assert_eq(int(session.card_for_display(target).hp), int(base_card.hp) + Session.FORGED_HP_BONUS)
	assert_eq(int(session.card_for_display(target).cost), maxi(0, int(base_card.cost) - Session.FORGED_COST_DISCOUNT))
	assert_eq(session.encounter({}).get("player_upgrades", {}).get(target, 0), 1)
	# A second camp cannot forge the same card again and keeps both upgrades.
	session.run["node"] = 10
	session.run["phase"] = "camp"
	session.choose_camp_option("forge")
	var second := ""
	for raw_id in session.forge_card_ids():
		if str(raw_id) != target:
			second = str(raw_id)
			break
	assert_false(target in session.forge_card_ids(), "one forge per card per run")
	assert_ne(second, "")
	assert_true(session.upgrade_card(second))
	assert_eq(session.phase(), "route")
	assert_eq(session.card_upgrade(second), 1)
	assert_eq(session.upgraded_card_ids().size(), 2)
	# The battle engine adds +2 HP and -1 cost to every player copy of a forged card.
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(loaded.ok)
	if str(base_card.type) == "monster":
		session.run.deck.monsters.append(target)
	var enc: Dictionary = session.encounter(loaded.setup)
	var engine = BattleEngine.new(loaded.cards, enc, 1234)
	engine.start()
	var forged_seen := 0
	for pile in [engine.own.monster_card, engine.own.item_card, engine.own.hand_card]:
		for raw_instance in pile:
			if raw_instance is Dictionary and str(raw_instance.get("id", "")) == target:
				assert_eq(int(raw_instance.get("hp", -1)), int(base_card.hp) + Session.FORGED_HP_BONUS)
				assert_eq(int(raw_instance.get("cost", -1)), maxi(0, int(base_card.cost) - Session.FORGED_COST_DISCOUNT))
				forged_seen += 1
	assert_gt(forged_seen, 0, "forged card reaches the battle player deck")
	var unupgraded := ""
	for raw_id in session.deck_card_ids():
		if str(raw_id) != target and str(raw_id) != second and not (str(raw_id) in session.upgraded_card_ids()):
			if session.cards[str(raw_id)].has("hp"):
				unupgraded = str(raw_id)
				break
	assert_ne(unupgraded, "")
	for pile in [engine.own.monster_card, engine.own.item_card, engine.own.hand_card]:
		for raw_instance in pile:
			if raw_instance is Dictionary and str(raw_instance.get("id", "")) == unupgraded:
				assert_eq(int(raw_instance.get("hp", -1)), int(session.cards[unupgraded].hp))
				assert_eq(int(raw_instance.get("cost", -1)), int(session.cards[unupgraded].cost))
	# Forge upgrades persist through save/load.
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.profile_path = TEST_PROFILE
	reloaded.run_log_path = TEST_LOG
	add_child(reloaded)
	assert_eq(reloaded.card_upgrade(target), 1)
	assert_eq(reloaded.card_upgrade(second), 1)
	var reloaded_enc: Dictionary = reloaded.encounter({})
	assert_eq(int(reloaded_enc.get("player_upgrades", {}).get(target, 0)), 1)
	remove_child(reloaded)
	reloaded.free()


# dup-ok: campaign run tests share the standard save reload fixture block
func test_permanent_goals_titles_and_profile_migration() -> void:
	assert_eq(Session.PROFILE_VERSION, 5)
	assert_eq(session.profile_title(), "Wanderer")
	assert_eq(session.completed_goal_count(), 0)
	var goals: Array = session.permanent_goals()
	assert_eq(goals.size(), 6)
	var by_id := {}
	for raw_goal in goals:
		var goal: Dictionary = raw_goal
		assert_false(bool(goal.done))
		assert_false(str(goal.name).is_empty())
		assert_false(str(goal.desc).is_empty())
		assert_false(str(goal.title).is_empty())
		assert_gte(int(goal.target), 1)
		by_id[str(goal.id)] = goal
	assert_true(by_id.has("first_clear") and by_id.has("road_regular") and by_id.has("tier_climber"))
	assert_true(by_id.has("five_banners") and by_id.has("collector") and by_id.has("hydra_slayer"))
	assert_eq(session.profile.faction_clears, {})
	# First campaign clear records its primary faction and earns Road Walker.
	session.new_run()
	session.choose_faction("war")
	session.run["node"] = session.nodes().size() - 1
	session.finish_battle(true, 4)
	assert_eq(session.phase(), "complete")
	assert_eq(int(session.profile.version), Session.PROFILE_VERSION)
	assert_eq(session.profile_clears(), 1)
	assert_eq(session.faction_clear_count("war"), 1)
	assert_eq(session.faction_clear_count("nature"), 0)
	assert_eq(session.profile_title(), "Road Walker")
	assert_eq(session.completed_goal_count(), 1)
	for raw_goal in session.permanent_goals():
		var goal: Dictionary = raw_goal
		if str(goal.id) == "first_clear":
			assert_true(bool(goal.done))
		elif str(goal.id) == "road_regular":
			assert_eq(int(goal.progress), 1)
			assert_eq(int(goal.target), 3)
			assert_false(bool(goal.done))
	var reloaded = Session.new()
	reloaded.save_path = TEST_SAVE
	reloaded.profile_path = TEST_PROFILE
	reloaded.run_log_path = TEST_LOG
	add_child(reloaded)
	assert_eq(reloaded.faction_clear_count("war"), 1)
	assert_eq(reloaded.profile_title(), "Road Walker")
	remove_child(reloaded)
	reloaded.free()
	# Build a profile holding five banners, tier 1 and the slain Hydra.
	session.profile["clears"] = 3
	session.profile["best_tier_cleared"] = 1
	session.profile["faction_clears"] = {"war": 1, "fortune": 1, "balance": 1, "nature": 1, "chaos": 1}
	session.profile["hydra_hp"] = 0
	assert_eq(session.completed_goal_count(), 5, "collector is the only missing goal")
	assert_eq(session.profile_title(), "Hydra Slayer")
	session.profile["hydra_clears"] = 0
	session.profile["hydra_hp"] = 100
	assert_eq(session.profile_title(), "Five-Banner Champion")
	session.profile["faction_clears"] = {"war": 1, "fortune": 1, "balance": 1, "nature": 1}
	assert_eq(session.profile_title(), "Tier Climber")
	session.profile["best_tier_cleared"] = -1
	session.profile["clears"] = 1
	assert_eq(session.profile_title(), "Road Walker")
	session.profile["clears"] = 0
	assert_eq(session.profile_title(), "Wanderer")
	var discovered: Array = []
	for raw_id in session.cards:
		if str(session.cards[raw_id].get("pool", "")) == "player":
			discovered.append(str(raw_id))
		if discovered.size() >= Session.GOAL_COLLECT_COUNT:
			break
	assert_eq(discovered.size(), Session.GOAL_COLLECT_COUNT)
	session.profile["discovered_cards"] = discovered
	assert_eq(session.profile_title(), "Collector")
	assert_eq(session.completed_goal_count(), 1)
	session.profile["faction_clears"] = {"war": 1, "fortune": 1, "balance": 1, "nature": 1, "chaos": 1}
	session.profile["clears"] = 3
	session.profile["best_tier_cleared"] = 1
	session.profile["hydra_hp"] = -10
	assert_eq(session.completed_goal_count(), 6)
	assert_eq(session.profile_title(), "Legend of the Shadow Road")
	# v4 profiles migrate to v5 with no banner clears; bad v5 values sanitize.
	_write_test_profile(JSON.stringify({
		"version": 4, "clears": 2, "hydra_hp": 40, "hydra_clears": 1,
	}))
	var migrated = Session.new()
	migrated.save_path = TEST_SAVE
	migrated.profile_path = TEST_PROFILE
	migrated.run_log_path = TEST_LOG
	add_child(migrated)
	assert_eq(int(migrated.profile.version), 5)
	assert_eq(migrated.profile.faction_clears, {})
	assert_eq(migrated.hydra_hp(), 40)
	assert_eq(migrated.hydra_clears(), 1)
	assert_eq(migrated.profile_title(), "Hydra Slayer")
	remove_child(migrated)
	migrated.free()
	_write_test_profile(JSON.stringify({
		"version": 5, "clears": 1,
		"faction_clears": {"war": "2", "nature": -1, "chaos": "bad", "bogus": 9},
	}))
	var cleaned = Session.new()
	cleaned.save_path = TEST_SAVE
	cleaned.profile_path = TEST_PROFILE
	cleaned.run_log_path = TEST_LOG
	add_child(cleaned)
	assert_eq(cleaned.faction_clear_count("war"), 2)
	assert_eq(cleaned.faction_clear_count("nature"), 0)
	assert_eq(cleaned.faction_clear_count("chaos"), 0)
	assert_false(cleaned.profile.faction_clears.has("bogus"))
	remove_child(cleaned)
	cleaned.free()


func test_forge_camp_without_eligible_cards_falls_back_to_crystal() -> void:
	session.new_run()
	session.choose_faction("war")
	_reach_act_two_camp()
	session.run["deck"] = {"monsters": [], "items": []}
	if session.run.get("reserve") is Dictionary:
		session.run["reserve"] = {"monsters": [], "items": []}
	session.run["phase"] = "camp"
	var before := int(session.run.boons.get("start_crystals", 0))
	session.choose_camp_option("forge")
	assert_eq(session.phase(), "route", "empty forge falls back to the Crystal camp reward")
	assert_eq(int(session.run.boons.get("start_crystals", 0)), before + Session.CAMP_CRYSTAL_GAIN)
	assert_eq(str(session.run.camp_forged), "")
