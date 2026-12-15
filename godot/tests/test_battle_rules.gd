extends GutTest

const BattleRules = preload("res://scripts/core/battle_rules.gd")
const Fixture = preload("res://tests/support.gd")
const AttackStyles = preload("res://scripts/core/attack_styles.gd")

var rules = BattleRules.new()
var cards: Dictionary
var setup: Dictionary


func before_each() -> void:
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(loaded.ok, "starter content should load")
	cards = loaded.cards
	setup = loaded.setup
	rules = BattleRules.new()


func test_battle_creation_is_seeded_and_deals_hand() -> void:
	var first: Dictionary = rules.create_battle(cards, setup, 4242)
	var second: Dictionary = rules.create_battle(cards, setup, 4242)
	assert_true(first.ok and second.ok)
	assert_eq(JSON.stringify(first.state), JSON.stringify(second.state))
	assert_eq(first.state.player_hp, 20)
	assert_eq(first.state.enemy_hp, 20)
	assert_eq(first.state.player_hand.size(), 3)
	assert_eq(first.state.enemy_hand.size(), 3)
	assert_eq(first.state.player_board.size(), 3)
	assert_eq(first.state.phase, "player")


func test_instance_copies_card_data_and_uses_safe_defaults() -> void:
	var instance: Dictionary = rules.make_card_instance(cards.thorn_guard, "unit_1")
	assert_eq(instance.uid, "unit_1")
	assert_eq(instance.id, "thorn_guard")
	assert_eq(instance.health, instance.max_health)
	assert_false(instance.can_attack)
	var minimal: Dictionary = rules.make_card_instance({}, "minimal")
	assert_eq(minimal.style, "melee")
	assert_eq(minimal.health, 1)
	assert_eq(minimal.max_health, 1)


func test_battle_creation_rejects_invalid_content() -> void:
	var result: Dictionary = rules.create_battle({}, setup, 1)
	assert_false(result.ok)
	assert_true(str(result.error).contains("card"))


func test_invalid_player_actions_do_not_mutate_the_source_state() -> void:
	var state: Dictionary = _new_state(1)
	var invalid_hand: Dictionary = rules.apply_player_action(
		state, {"type": "deploy", "hand_index": 99, "lane": 0}
	)
	assert_false(invalid_hand.ok)
	assert_eq(invalid_hand.error, "invalid_hand_index")
	var invalid_lane: Dictionary = rules.apply_player_action(
		state, {"type": "deploy", "hand_index": 0, "lane": 9}
	)
	assert_false(invalid_lane.ok)
	assert_eq(invalid_lane.error, "invalid_lane")
	assert_true(state.player_board[0] == null)
	assert_eq(state.player_hand.size(), 3)
	var unknown: Dictionary = rules.apply_player_action(state, {"type": "wish"})
	assert_false(unknown.ok)
	assert_eq(unknown.error, "unknown_action")


func test_deploy_rejects_occupied_lane_and_second_card_in_turn() -> void:
	var state: Dictionary = _new_state(2)
	state.player_board[0] = _unit("thorn_guard", "already_there")
	var occupied: Dictionary = rules.apply_player_action(
		state, {"type": "deploy", "hand_index": 0, "lane": 0}
	)
	assert_eq(occupied.error, "lane_occupied")
	var deployed: Dictionary = rules.apply_player_action(
		state, {"type": "deploy", "hand_index": 0, "lane": 1}
	)
	assert_true(deployed.ok)
	assert_eq(deployed.state.player_hand.size(), 2)
	assert_true(deployed.state.player_board[1] != null)
	var second_play: Dictionary = rules.apply_player_action(
		deployed.state, {"type": "deploy", "hand_index": 0, "lane": 2}
	)
	assert_false(second_play.ok)
	assert_eq(second_play.error, "one_card_per_turn")


func test_actions_are_rejected_after_battle_over_or_outside_player_phase() -> void:
	var state: Dictionary = _new_state(3)
	state.battle_over = true
	assert_eq(rules.apply_player_action(state, {"type": "end_turn"}).error, "battle_over")
	state.battle_over = false
	state.phase = "resolving"
	assert_eq(rules.apply_player_action(state, {"type": "end_turn"}).error, "not_player_phase")


func test_attack_styles_choose_expected_targets() -> void:
	var defenders: Array = [_unit("thorn_guard", "left"), null, _unit("reed_duelist", "right")]
	var melee: Dictionary = AttackStyles.build_intent(_unit("thorn_guard", "m"), 0, defenders)
	assert_eq(melee.target, "unit")
	assert_eq(melee.lane, 0)
	var open_melee: Dictionary = AttackStyles.build_intent(_unit("thorn_guard", "m2"), 1, defenders)
	assert_eq(open_melee.target, "commander")
	var ranged: Dictionary = AttackStyles.build_intent(_unit("sky_slinger", "r"), 0, defenders)
	assert_eq(ranged.target, "commander")
	var magic: Dictionary = AttackStyles.build_intent(_unit("spark_mage", "x"), 1, defenders)
	assert_eq(magic.target, "unit")
	assert_eq(magic.lane, 2)
	var open_magic: Dictionary = AttackStyles.build_intent(
		_unit("spark_mage", "x2"), 0, [null, null, null]
	)
	assert_eq(open_magic.target, "commander")
	var fallback: Dictionary = AttackStyles.build_intent(
		{"style": "unknown", "attack": 1}, 0, defenders
	)
	assert_eq(fallback.target, "unit")


func test_melee_and_ranged_combat_resolve_from_snapshot() -> void:
	var state: Dictionary = _empty_state()
	var melee := _unit("thorn_guard", "melee")
	var blocker := _unit("thorn_guard", "blocker")
	melee.can_attack = true
	state.player_board[0] = melee
	state.enemy_board[0] = blocker
	var melee_result: Dictionary = rules.resolve_combat(state)
	assert_eq(melee_result.state.enemy_hp, 20)
	assert_eq(melee_result.state.enemy_board[0].health, 2)

	state = _empty_state()
	var ranged := _unit("sky_slinger", "ranged")
	blocker = _unit("thorn_guard", "blocker_2")
	ranged.can_attack = true
	state.player_board[0] = ranged
	state.enemy_board[0] = blocker
	var ranged_result: Dictionary = rules.resolve_combat(state)
	assert_eq(ranged_result.state.enemy_hp, 18)
	assert_eq(ranged_result.state.enemy_board[0].health, 4)


func test_magic_hits_weakest_unit_across_lanes_and_commander_when_clear() -> void:
	var state: Dictionary = _empty_state()
	var mage := _unit("spark_mage", "mage")
	var sturdy := _unit("thorn_guard", "sturdy")
	var weak := _unit("reed_duelist", "weak")
	mage.can_attack = true
	sturdy.health = 4
	weak.health = 1
	state.player_board[1] = mage
	state.enemy_board[0] = sturdy
	state.enemy_board[2] = weak
	var result: Dictionary = rules.resolve_combat(state)
	assert_eq(result.state.enemy_board[2], null)
	assert_eq(result.state.enemy_board[0].health, 4)
	state = _empty_state()
	mage = _unit("spark_mage", "mage_clear")
	mage.can_attack = true
	state.player_board[0] = mage
	assert_eq(rules.resolve_combat(state).state.enemy_hp, 18)


func test_simultaneous_exchange_keeps_attacks_from_defeated_units() -> void:
	var state: Dictionary = _empty_state()
	var own := _unit("thorn_guard", "own")
	var foe := _unit("thorn_guard", "foe")
	own.can_attack = true
	foe.can_attack = true
	own.health = 2
	foe.health = 2
	own.attack = 3
	foe.attack = 3
	state.player_board[0] = own
	state.enemy_board[0] = foe
	var result: Dictionary = rules.resolve_combat(state)
	assert_eq(result.state.player_board[0], null)
	assert_eq(result.state.enemy_board[0], null)
	assert_eq(_events_of_type(result.events, "attack").size(), 2)


func test_not_ready_units_do_not_attack_and_survivors_ready_after_exchange() -> void:
	var state: Dictionary = _empty_state()
	var unit := _unit("sky_slinger", "not_ready")
	unit.can_attack = false
	state.player_board[0] = unit
	var result: Dictionary = rules.resolve_combat(state)
	assert_eq(_events_of_type(result.events, "attack").size(), 0)
	assert_true(result.state.player_board[0].can_attack)


func test_battle_ends_on_commander_damage_and_supports_draw() -> void:
	var state: Dictionary = _empty_state()
	var ranged := _unit("sky_slinger", "lethal")
	ranged.attack = 5
	ranged.can_attack = true
	state.player_board[0] = ranged
	state.enemy_hp = 3
	var win: Dictionary = rules.resolve_combat(state).state
	assert_true(win.battle_over)
	assert_eq(win.winner, "player")
	state = _empty_state()
	state.player_hp = 0
	state.enemy_hp = 0
	var draw: Dictionary = rules.resolve_combat(state).state
	assert_eq(draw.winner, "draw")
	state = _empty_state()
	var enemy_ranged := _unit("sky_slinger", "enemy_lethal")
	enemy_ranged.attack = 4
	enemy_ranged.can_attack = true
	state.enemy_board[1] = enemy_ranged
	state.player_hp = 3
	assert_eq(rules.resolve_combat(state).state.winner, "enemy")


func test_end_turn_runs_ai_combat_draw_and_starts_next_turn() -> void:
	var state: Dictionary = _new_state(44)
	var deployed: Dictionary = rules.apply_player_action(
		state, {"type": "deploy", "hand_index": 0, "lane": 0}
	)
	assert_true(deployed.ok)
	var ended: Dictionary = rules.apply_player_action(deployed.state, {"type": "end_turn"})
	assert_true(ended.ok)
	assert_eq(ended.state.turn, 2)
	assert_eq(ended.state.phase, "player")
	assert_true(ended.state.enemy_played)
	assert_eq(ended.state.player_hand.size(), 3)
	assert_eq(ended.state.enemy_hand.size(), 3)
	assert_true(ended.state.action_log.size() >= 3)
	assert_eq(_events_of_type(ended.events, "new_turn").size(), 1)


func test_end_turn_without_ai_hand_or_lanes_still_resolves() -> void:
	var state: Dictionary = _empty_state()
	state.enemy_hand = []
	state.enemy_deck = []
	state.player_hand = []
	state.player_deck = []
	for lane in range(3):
		state.enemy_board[lane] = _unit("thorn_guard", "full_%d" % lane)
		state.player_board[lane] = _unit("thorn_guard", "player_%d" % lane)
	var result: Dictionary = rules.apply_player_action(state, {"type": "end_turn"})
	assert_true(result.ok)
	assert_eq(result.state.turn, 2)
	assert_eq(result.state.enemy_hand.size(), 0)
	assert_eq(result.state.player_hand.size(), 0)


func test_turn_limit_uses_health_then_draws_on_tie() -> void:
	for case in [
		{"player": 15, "enemy": 10, "winner": "player"},
		{"player": 10, "enemy": 15, "winner": "enemy"},
		{"player": 10, "enemy": 10, "winner": "draw"}
	]:
		var state: Dictionary = _empty_state()
		state.turn = state.max_turns
		state.player_hp = case.player
		state.enemy_hp = case.enemy
		var result: Dictionary = rules.apply_player_action(state, {"type": "end_turn"})
		assert_eq(result.state.winner, case.winner)
		assert_eq(result.state.phase, "over")


func test_hand_draw_respects_maximum_and_empty_deck() -> void:
	var state: Dictionary = _empty_state()
	state.player_hand = [
		_unit("thorn_guard", "h1"),
		_unit("thorn_guard", "h2"),
		_unit("thorn_guard", "h3"),
		_unit("thorn_guard", "h4"),
		_unit("thorn_guard", "h5")
	]
	state.player_deck = [_unit("thorn_guard", "extra")]
	state.enemy_hand = []
	state.enemy_deck = []
	var full: Dictionary = rules.apply_player_action(state, {"type": "end_turn"})
	assert_eq(full.state.player_hand.size(), 5)
	state = _empty_state()
	state.player_hand = []
	state.player_deck = []
	state.enemy_hand = []
	state.enemy_deck = []
	var empty: Dictionary = rules.apply_player_action(state, {"type": "end_turn"})
	assert_eq(empty.state.player_hand.size(), 0)


func test_replay_from_seed_and_player_actions_matches_exact_snapshot() -> void:
	var started: Dictionary = rules.create_battle(cards, setup, 8192)
	var deployed: Dictionary = rules.apply_player_action(
		started.state, {"type": "deploy", "hand_index": 0, "lane": 0}
	)
	var expected: Dictionary = rules.apply_player_action(deployed.state, {"type": "end_turn"}).state
	var replay: Dictionary = rules.create_battle(cards, setup, 8192)
	var replay_state: Dictionary = replay.state
	for action in expected.action_log:
		if action.side != "player":
			continue
		var replay_action: Dictionary = {"type": action.type}
		if action.type == "deploy":
			var index := _hand_index_by_uid(replay_state.player_hand, str(action.card_uid))
			replay_action["hand_index"] = index
			replay_action["lane"] = action.lane
		replay_state = rules.apply_player_action(replay_state, replay_action).state
	assert_eq(JSON.stringify(expected), JSON.stringify(replay_state))


func _new_state(seed_value: int) -> Dictionary:
	return rules.create_battle(cards, setup, seed_value).state


func _empty_state() -> Dictionary:
	var state: Dictionary = _new_state(17)
	state.player_board = [null, null, null]
	state.enemy_board = [null, null, null]
	state.player_hand = []
	state.enemy_hand = []
	state.player_deck = []
	state.enemy_deck = []
	return state


func _unit(card_id: String, uid: String) -> Dictionary:
	return rules.make_card_instance(cards[card_id], uid)


func _events_of_type(events: Array, event_type: String) -> Array:
	var matching: Array = []
	for event in events:
		if event.type == event_type:
			matching.append(event)
	return matching


func _hand_index_by_uid(hand: Array, uid: String) -> int:
	for index in range(hand.size()):
		if str(hand[index].uid) == uid:
			return index
	return -1


func _write_file(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	if file != null:
		file.store_string(contents)
		file.close()
