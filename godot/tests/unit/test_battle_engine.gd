extends "res://tests/support/content_test.gd"

## Headless regression suite for the Lua-faithful battle engine.
## Uses two content sources: the committed fixture (real CSV cards) for
## content/integration checks, and tiny synthetic definitions for precise
## mechanic assertions.

const BattleAI = preload("res://scripts/core/battle_ai.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleContent = preload("res://scripts/core/battle_content.gd")
const Model = preload("res://scripts/core/battle_model.gd")

# ------------------------------------------------------------------ helpers

## Minimal card pool covering the mechanics the engine implements.
func _mini_cards() -> Dictionary:
	return {
		"brute": Fixture.card_def("brute", "Brute", "monster", 1, 4, [{"name": "melee", "value": 2}], 2),
		"archer": Fixture.card_def("archer", "Archer", "monster", 1, 3, [{"name": "ranged", "value": 2}], 4),
		"wizard": Fixture.card_def("wizard", "Wizard", "monster", 1, 3, [{"name": "magic", "value": 2}], 8),
		"mirror": Fixture.card_def(
			"mirror", "Mirror", "monster", 1, 4,
			[{"name": "magic", "value": 1}, {"name": "reflect", "value": 1}], 8
		),
		"mirror2": Fixture.card_def(
			"mirror2", "Mirror II", "monster", 2, 5,
			[{"name": "magic", "value": 1}, {"name": "reflect", "value": 2}], 8
		),
		"wizard3": Fixture.card_def(
			"wizard3", "Wizard III", "monster", 2, 4,
			[{"name": "magic", "value": 3}, {"name": "mshield", "value": 1}], 8
		),
		"tank": Fixture.card_def("tank", "Tank", "monster", 2, 6, [{"name": "melee", "value": 1}], 2),
		"spiker": Fixture.card_def(
			"spiker", "Spiker", "monster", 1, 3,
			[{"name": "melee", "value": 1}, {"name": "thorns", "value": 2}], 16
		),
		"brawler": Fixture.card_def(
			"brawler", "Brawler", "monster", 1, 4,
			[{"name": "melee", "value": 2}, {"name": "counter", "value": 2}], 2
		),
		"guarded": Fixture.card_def(
			"guarded", "Guarded", "monster", 1, 3,
			[{"name": "melee", "value": 1}, {"name": "immunity", "value": 1}], 2
		),
		"brute2": Fixture.card_def("brute2", "Brute II", "monster", 1, 4, [{"name": "melee", "value": 3}], 64),
		"tank2": Fixture.card_def("tank2", "Tank II", "monster", 1, 5, [{"name": "melee", "value": 1}], 64),
		"lancer": Fixture.card_def(
			"lancer", "Lancer", "monster", 2, 4,
			[{"name": "melee", "value": 2}, {"name": "reach", "value": 1}, {"name": "thrash", "value": 1}], 2
		),
		"bulwark": Fixture.card_def(
			"bulwark", "Bulwark", "monster", 2, 5,
			[{"name": "melee", "value": 1}, {"name": "aggro", "value": 1}], 2
		),
		"breaker": Fixture.card_def(
			"breaker", "Breaker", "monster", 1, 4,
			[{"name": "melee", "value": 2}, {"name": "breaker", "value": 1}], 2
		),
		"warden": Fixture.card_def(
			"warden", "Warden", "monster", 1, 4,
			[{"name": "melee", "value": 1}, {"name": "shield", "value": 1}], 4
		),
		"phoenix": Fixture.card_def(
			"phoenix", "Phoenix", "monster", 2, 2,
			[{"name": "melee", "value": 2}, {"name": "regenerate", "value": 1}], 5
		),
		"leech": Fixture.card_def(
			"leech", "Leech", "monster", 1, 3,
			[{"name": "melee", "value": 2}, {"name": "drain_crystal", "value": 1}], 5
		),
		"plaguebearer": Fixture.card_def(
			"plaguebearer", "Plaguebearer", "monster", 1, 3,
			[{"name": "melee", "value": 1}, {"name": "disease", "value": 1}], 5
		),
		"plague": Fixture.card_def(
			"plague", "Plague", "consume", 1, 0,
			[{"name": "disease", "value": 1, "target_type": "enemy"}]
		),
		"blight": Fixture.card_def(
			"blight", "Blight", "consume", 2, 0,
			[{"name": "disease_all", "value": 1, "target_type": "enemy"}]
		),
		"banner": Fixture.card_def(
			"banner", "War Banner", "monster", 1, 2, [{"name": "rally", "value": 1}], 2
		),
		"drummer": Fixture.card_def(
			"drummer", "Drummer", "monster", 1, 2, [{"name": "demoralize", "value": 1}], 5
		),
		"sword": Fixture.card_def("sword", "Sword", "equip", 1, 0, [{"name": "melee", "value": 1}], 2),
		"coat": Fixture.card_def("coat", "Coat", "armor", 1, 2, [{"name": "rally", "value": 1}], 64),
		"plate": Fixture.card_def("plate", "Plate", "armor", 1, 4, [], 64),
		"decay_armor": Fixture.card_def(
			"decay_armor", "Decay Armor", "armor", 1, 0,
			[{"name": "shield", "value": 2}, {"name": "mshield", "value": 1}, {"name": "decay", "value": 3}], 64
		),
		"bolt": Fixture.card_def(
			"bolt", "Bolt", "consume", 1, 0, [{"name": "damage", "value": 2, "target_type": "enemy"}]
		),
		"storm": Fixture.card_def(
			"storm", "Storm", "consume", 2, 0,
			[{"name": "damage_all", "value": 1, "target_type": "enemy"}]
		),
		"potion": Fixture.card_def(
			"potion", "Potion", "consume", 1, 0, [{"name": "heal", "value": 2, "target_type": "own"}]
		),
		"tear": Fixture.card_def("tear", "Tear", "consume", 1, 0, [{"name": "crystal", "value": 2}]),
		"recall": Fixture.card_def(
			"recall", "Recall", "consume", 1, 0, [{"name": "unsummon", "value": 1, "target_type": "all"}]
		),
		"shatter": Fixture.card_def(
			"shatter", "Shatter", "consume", 1, 0, [{"name": "destroy", "value": 1, "target_type": "enemy"}]
		),
		"silence_hex": Fixture.card_def(
			"silence_hex", "Silence Hex", "consume", 1, 0,
			[{"name": "silence", "value": 1, "target_type": "enemy"}]
		),
		"disarm_rod": Fixture.card_def(
			"disarm_rod", "Disarm Rod", "consume", 1, 0,
			[{"name": "disarm", "value": 1, "target_type": "enemy"}]
		),
		"herb_garden": Fixture.card_def(
			"herb_garden", "Herb Garden", "consume", 1, 0,
			[{"name": "heal_all", "value": 2, "target_type": "own"}]
		),
		"aegis": Fixture.card_def(
			"aegis", "Aegis", "consume", 1, 0,
			[{"name": "boost", "value": 2, "target_type": "own"}]
		),
		"siphon": Fixture.card_def(
			"siphon", "Siphon", "consume", 1, 0,
			[
				{"name": "crystal", "value": 1},
				{"name": "damage", "value": 1, "target_type": "enemy"},
			]
		),
		"fragile": Fixture.card_def("fragile", "Fragile", "monster", 1, 1, [], 64),
		"nullifier": Fixture.card_def("nullifier", "Nullifier", "monster", 1, 3, [{"name": "melee", "value": 1}, {"name": "antimagic", "value": 2}], 4),
		"charger": Fixture.card_def("charger", "Charger", "monster", 1, 3, [{"name": "melee", "value": 2}, {"name": "charge", "value": 2}], 2),
		"ranged_charger": Fixture.card_def("ranged_charger", "Ranged Charger", "monster", 1, 3, [{"name": "ranged", "value": 2}, {"name": "charge", "value": 2}], 4),
		"cautious_spiker": Fixture.card_def("cautious_spiker", "Cautious Spiker", "monster", 1, 3, [{"name": "melee", "value": 1}, {"name": "thorns", "value": 2}, {"name": "cautious", "value": 1}], 16),
		"stomper": Fixture.card_def("stomper", "Stomper", "monster", 2, 4, [{"name": "melee", "value": 2}, {"name": "trample", "value": 1}], 2),
		"cutpurse": Fixture.card_def("cutpurse", "Cutpurse", "monster", 1, 3, [{"name": "melee", "value": 2}, {"name": "disarm", "value": 1}], 2),
		"shade": Fixture.card_def("shade", "Shade", "monster", 1, 2, [{"name": "ranged", "value": 2}, {"name": "stealth", "value": 1}], 4),
		"oddity": Fixture.card_def("oddity", "Oddity", "battle", 0, 0, [], 0),
		"dud": Fixture.card_def("dud", "Dud", "consume", 1, 0, [], 0),
		"tok_whelp": Fixture.card_def("tok_whelp", "Whelp", "monster", 1, 2, [{"name": "melee", "value": 2}, {"name": "reach", "value": 1}], 4),
		"tok_sapling": Fixture.card_def("tok_sapling", "Sapling", "monster", 1, 1, [{"name": "melee", "value": 1}], 4),
		"fear_knight": Fixture.card_def("fear_knight", "Fear Knight", "monster", 1, 5, [{"name": "melee", "value": 2}, {"name": "fear", "value": 1}], 2),
		"onslaught_brute": Fixture.card_def("onslaught_brute", "Onslaught Brute", "monster", 1, 5, [{"name": "melee", "value": 2}, {"name": "onslaught", "value": 1}], 2),
		"spoils_guard": Fixture.card_def("spoils_guard", "Spoils Guard", "monster", 1, 3, [{"name": "melee", "value": 1}, {"name": "spoils", "value": 1}], 2),
		"spoils_armor": Fixture.card_def("spoils_armor", "Spoils Armor", "armor", 1, 3, [{"name": "spoils", "value": 1}], 64),
		"hexed_brute": Fixture.card_def("hexed_brute", "Hexed Brute", "monster", 1, 8, [{"name": "melee", "value": 1}, {"name": "hexed", "value": 1}], 64),
		"hexed_warden": Fixture.card_def("hexed_warden", "Hexed Warden", "monster", 2, 8, [{"name": "melee", "value": 1}, {"name": "hexed", "value": 1}, {"name": "mshield", "value": 1}], 64),
		"hexed_mirror": Fixture.card_def("hexed_mirror", "Hexed Mirror", "monster", 2, 8, [{"name": "reflect", "value": 1}, {"name": "hexed", "value": 1}], 64),
		"unhealable_brute": Fixture.card_def("unhealable_brute", "Unhealable Brute", "monster", 1, 4, [{"name": "melee", "value": 1}, {"name": "unhealable", "value": 1}], 64),
	}




func _mini_setup(power: Dictionary = {}) -> Dictionary:
	var setup_dict := {
		"battle_id": "mini",
		"title": "Mini",
		"max_rounds": 50,
		"player_deck": {
			"monsters": ["brute", "archer", "wizard", "tank"], "items": ["sword", "coat", "bolt", "potion"]
		},
		"enemy_deck": {
			"monsters": ["brute2", "tank2", "spiker", "brawler"], "items": ["bolt", "potion"]
		},
	}
	if not power.is_empty():
		setup_dict["enemy_power"] = power
	return setup_dict


func _engine(power: Dictionary = {}, seed_value: int = 7) -> BattleEngine:
	var engine := BattleEngine.new(_mini_cards(), _mini_setup(power), seed_value)
	engine.start()
	engine.take_commands()
	return engine


## Put an exact card into a hand slot (tests ignore shuffle order).
func _give(engine, side: String, id: String, pos: int) -> void:
	var actor = engine.own if side == "player" else engine.enemy
	var inst: Dictionary = engine._make_card_instance(
		engine.cards[id], "%s_t%d" % [side, pos], actor.user_id
	)
	actor.set_hand_card(pos, inst)


## Place a unit directly on a board slot (left-filled).
func _place(engine, side: String, id: String, pos: int) -> void:
	var actor = engine.own if side == "player" else engine.enemy
	var inst: Dictionary = engine._make_card_instance(
		engine.cards[id], "%s_p%d" % [side, pos], actor.user_id
	)
	var slot = Model.Slot.new()
	slot.actor = actor
	slot.pos = pos
	slot.set_monster(inst)
	actor.battle_slot[pos] = slot


func _drain(engine) -> Array:
	return engine.take_commands()


func _battle_over_data(engine) -> Dictionary:
	for command in _drain(engine):
		if str(command.cmd) == "cmd_battle_over":
			return command.data
	return {}


## Collect event dictionaries of one type from cmd_battle_attack commands.
func _attack_events(commands: Array, type_name: String) -> Array:
	var found: Array = []
	for command in commands:
		if str(command.cmd) != "cmd_battle_attack":
			continue
		for event in command.data.get("event_list", []):
			if str(event.get("type", "")) == type_name:
				found.append(event)
	return found


## Collect animation events for one power name from cmd_battle_attack commands.
func _anim_events(commands: Array, power_name: String) -> Array:
	var found: Array = []
	for event in _attack_events(commands, "anim"):
		if str(event.get("power_name", "")) == power_name:
			found.append(event)
	return found


func _spell_card(power_name: String, value: int) -> Dictionary:
	return {"power_list": [{"name": power_name, "value": value}]}


## Empty the enemy's hand/piles so the AI cannot act, while keeping its
## board monsters alive (so the wipeout check does not fire immediately).
func _below_half_engine(power_id: String, enemy_id: String) -> BattleEngine:
	var engine := _engine({"id": power_id})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", enemy_id, 0)
	return engine


func _duel_engine(player_id: String, enemy_id: String, power: Dictionary = {}) -> BattleEngine:
	var engine := _engine(power)
	_neutralize_enemy_turn(engine)
	_place(engine, "player", player_id, 0)
	_place(engine, "enemy", enemy_id, 0)
	return engine


func _ai_sacrifice_ready_engine(enemy_id: String = "") -> BattleEngine:
	var engine := _engine()
	engine.own.cur_crystal = 0
	engine.own.is_sacrifice = true
	engine.own.monster_card = []
	engine.own.item_card = []
	engine.own.hand_card = [null, null, null, null]
	_place(engine, "player", "spoils_guard", 0)
	if not enemy_id.is_empty():
		_place(engine, "enemy", enemy_id, 0)
	_give(engine, "player", "storm", 0)  # unaffordable storm is sacrifice fodder
	return engine


func _neutralize_enemy_turn(engine) -> void:
	engine.enemy.hand_card = [null, null, null, null]
	engine.enemy.monster_card = []
	engine.enemy.item_card = []


func _strip_attack(engine, side: String, pos: int) -> void:
	var slot = (engine.own if side == "player" else engine.enemy).get_battle_card(pos)
	# Strip only attack powers: reactive/defensive powers (thorns, shield,
	# aggro, regenerate, …) must survive for the tests that rely on them.
	var kept: Array = []
	for power in slot.monster.get("power_list", []):
		if power is Dictionary:
			var pname := str(power.get("name", ""))
			if pname != "melee" and pname != "ranged" and pname != "magic":
				kept.append(power)
	slot.monster["power_list"] = kept
	slot.rebuild_powers()


# ------------------------------------------------------------------ content

func test_fixture_content_validates() -> void:
	assert_eq(BattleContent.validate_content(cards, setup).size(), 0)


func test_validation_reports_independent_errors() -> void:
	assert_true(BattleContent.validate_content({}, setup).size() > 0)
	var bad_cards: Dictionary = cards.duplicate(true)
	var any_id: String = str(bad_cards.keys()[0])
	bad_cards[any_id]["id"] = "wrong_key"
	bad_cards[any_id]["type"] = "spell"
	bad_cards[any_id]["cost"] = -1
	var bad_setup: Dictionary = setup.duplicate(true)
	bad_setup.erase("player_deck")
	bad_setup["enemy_deck"] = {"monsters": [], "items": []}
	bad_setup["max_rounds"] = 0
	var errors: Array = BattleContent.validate_content(bad_cards, bad_setup)
	assert_true(errors.size() >= 6, "expected many errors, got %d" % errors.size())


func test_validation_rejects_wrong_pile_types() -> void:
	var bad := _mini_setup()
	bad["player_deck"]["monsters"] = ["sword"]
	bad["enemy_deck"]["items"] = ["brute2"]
	var errors: Array = BattleContent.validate_content(_mini_cards(), bad)
	assert_true(errors.size() >= 2)


func test_validation_rejects_retired_power_names() -> void:
	var bad_cards := _mini_cards()
	for retired in ["cleave", "flying", "draft", "chance", "entangle", "swap"]:
		var mutated := bad_cards.duplicate(true)
		mutated["brute"]["power_list"].append({"name": retired, "value": 1, "target_type": "enemy", "type": "passive"})
		var errors: Array = BattleContent.validate_content(mutated, _mini_setup())
		assert_true(errors.has("Card brute has unknown power %s" % retired), "retired power %s is rejected" % retired)


# -------------------------------------------------------------------- start

func test_start_emits_init_round_prep_and_deals_hands() -> void:
	var engine := BattleEngine.new(cards, setup, 42)
	engine.start()
	var names: Array = []
	for command in engine.take_commands():
		names.append(str(command.cmd))
	assert_eq(names, ["cmd_battle_start", "cmd_battle_init", "cmd_battle_round", "cmd_battle_prepa"])
	assert_eq(engine.round, 1)
	assert_eq(engine.own.cur_crystal, 3)
	assert_eq(engine.enemy.cur_crystal, 3)
	# Initial hand: positions 0/1 monsters, 2/3 items.
	assert_eq(str(engine.own.get_hand_card(0).type), "monster")
	assert_eq(str(engine.own.get_hand_card(1).type), "monster")
	assert_true(str(engine.own.get_hand_card(2).type) != "monster")
	assert_true(str(engine.own.get_hand_card(3).type) != "monster")
	# Deck-wipeout meter: every monster in the deck exists somewhere.
	var monster_count: int = setup["player_deck"]["monsters"].size()
	assert_eq(engine.own.get_monster_total(), monster_count)
	assert_eq(engine.enemy.get_monster_total(), setup["enemy_deck"]["monsters"].size())


func test_start_is_deterministic_for_a_seed() -> void:
	var first = BattleEngine.new(cards, setup, 99)
	first.start()
	var second = BattleEngine.new(cards, setup, 99)
	second.start()
	assert_eq(JSON.stringify(first.take_commands()), JSON.stringify(second.take_commands()))
	assert_eq(JSON.stringify(first.own.hand_card), JSON.stringify(second.own.hand_card))


# -------------------------------------------------------------------- moves

func test_deploy_pays_crystal_draws_replacement_and_occupies_slot() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 5
	_give(engine, "player", "brute", 0)
	var error_code: String = engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0})
	assert_eq(error_code, "")
	assert_eq(engine.own.cur_crystal, 4)
	var slot = engine.own.get_battle_card(0)
	assert_not_null(slot)
	assert_eq(str(slot.monster.id), "brute")
	var replacement = engine.own.get_hand_card(0)
	if replacement != null:
		assert_eq(str(replacement.type), "monster")
	var commands := _drain(engine)
	assert_eq(str(commands[0].cmd), "cmd_battle_move")
	assert_eq(int(commands[0].data.sync_crystal), 4)


func test_deploy_rejects_bad_targets_and_costs() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 0
	_give(engine, "player", "brute", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}),
		"battle_crystal_not_enough"
	)
	engine.own.cur_crystal = 5
	assert_eq(
		engine.handle_move({"src_pos": 9, "is_enemy": false, "target_pos": 0}),
		"battle_deploy_hand_null"
	)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 3}),
		"battle_deploy_slot_full"
	)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": -1}),
		"battle_deploy_slot_full"
	)
	# Deploying past the first empty slot is illegal.
	_place(engine, "player", "tank", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 2}),
		"battle_deploy_slot_full"
	)
	# Deploying into the occupied first slot shifts residents right.
	_place(engine, "player", "archer", 1)
	var error_code: String = engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0})
	assert_eq(error_code, "")
	assert_eq(str(engine.own.get_battle_card(0).monster.id), "brute")
	assert_eq(str(engine.own.get_battle_card(1).monster.id), "tank")
	assert_eq(str(engine.own.get_battle_card(2).monster.id), "archer")


func test_full_board_rejects_deploy() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "archer", 1)
	_place(engine, "player", "wizard", 2)
	_give(engine, "player", "tank", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}),
		"battle_deploy_slot_full"
	)
	assert_false(engine.can_play(0))


func test_place_slots_highlights_legal_targets() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "brute", 0)
	var targets: Dictionary = engine.get_place_slots(0)
	assert_eq(targets.own, [0], "empty board: only the front slot is a legal deploy")
	_place(engine, "player", "tank", 0)
	targets = engine.get_place_slots(0)
	assert_eq(targets.own, [0, 1])
	# Damage consumes highlight occupied enemy slots only.
	_place(engine, "enemy", "brute2", 1)
	_give(engine, "player", "bolt", 1)
	targets = engine.get_place_slots(1)
	assert_eq(targets.own, [])
	assert_eq(targets.enemy, [1])


# ---------------------------------------------------------------- sacrifice

func test_hand_sacrifice_grants_crystal_and_is_once_per_prep() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 1
	_give(engine, "player", "brute", 0)
	var error_code: String = engine.handle_sacrifice({"is_hand": true, "pos": 0})
	assert_eq(error_code, "")
	assert_eq(engine.own.cur_crystal, 3)  # monster immolation = 2
	assert_false(engine.own.is_sacrifice)
	assert_eq(engine.handle_sacrifice({"is_hand": true, "pos": 1}), "sacrifice_error")


func test_board_sacrifice_compacts_and_lowers_wipeout_meter() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "archer", 1)
	var before_total := engine.own.get_monster_total()
	var error_code: String = engine.handle_sacrifice({"is_hand": false, "pos": 0})
	assert_eq(error_code, "")
	assert_eq(str(engine.own.get_battle_card(0).monster.id), "archer")
	assert_null(engine.own.get_battle_card(1))
	assert_eq(engine.own.get_monster_total(), before_total - 1)


# dup-ok: scenario test repeats standard battle setup and scripted play
func test_sacrificing_the_last_monster_loses_the_battle() -> void:
	var engine := _engine()
	engine.own.monster_card = []
	engine.own.item_card = []
	for index in range(4):
		engine.own.set_hand_card(index, null)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "brute2", 0)
	engine.enemy.monster_card = []
	engine.enemy.hand_card = [null, null, null, null]
	var error_code: String = engine.handle_sacrifice({"is_hand": false, "pos": 0})
	assert_eq(error_code, "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, "enemy")


# -------------------------------------------------------------------- equips

func test_equip_requires_kind_match_and_adds_attack() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "sword", 0)
	_place(engine, "player", "brute", 0)  # kind war (2), all-flag not set
	var error_code: String = engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0})
	assert_eq(error_code, "")
	var slot = engine.own.get_battle_card(0)
	assert_not_null(slot.item)
	assert_eq(slot.cur_ad, 0)  # sword has no durability, only powers
	assert_eq(slot.get_melee_strength(), 3)  # brute 2 + sword 1

	# A war-only equip cannot attach to a nature monster.
	_give(engine, "player", "sword", 1)
	_place(engine, "player", "spiker", 1)  # kind nature (16)
	assert_eq(
		engine.handle_move({"src_pos": 1, "is_enemy": false, "target_pos": 1}),
		"battle_monster_kind_not_match"
	)


func test_armor_equip_sets_durability() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "coat", 0)  # kind all -> fits anyone
	_place(engine, "player", "brute", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_eq(engine.own.get_battle_card(0).cur_ad, 2)


func test_equip_without_target_fails() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "sword", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}),
		"equip_target_card_is_null"
	)


func test_equipment_replaces_previous_item_and_cannot_target_enemy() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "brute2", 0)
	_give(engine, "player", "sword", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "equip_target_card_is_null")
	assert_null(engine.enemy.get_battle_card(0).item)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	_give(engine, "player", "coat", 1)
	assert_eq(engine.handle_move({"src_pos": 1, "is_enemy": false, "target_pos": 0}), "")
	var slot = engine.own.get_battle_card(0)
	assert_eq(str(slot.item.id), "coat")
	assert_eq(slot.cur_ad, 2)
	assert_eq(slot.get_melee_strength(), 2)


func test_armor_absorbs_physical_damage_and_breaks() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	var slot = engine.own.get_battle_card(0)
	slot.set_item(engine.cards["coat"].duplicate(true))
	var hp_before: int = slot.cur_hp
	engine._damage_slot(slot, 3, [], null, "melee")
	assert_eq(slot.cur_hp, hp_before - 1)
	assert_eq(slot.cur_ad, 0)
	assert_null(slot.item)


# dup-ok: focused scenario test repeats shared setup
func test_decay_armor_has_no_durability_and_is_destroyed_after_three_turns() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "tank2", 0)
	_strip_attack(engine, "player", 0)
	_strip_attack(engine, "enemy", 0)
	var no_hp_def: Dictionary = engine.cards["decay_armor"].duplicate(true)
	no_hp_def.erase("hp")
	var no_hp_instance: Dictionary = engine._make_card_instance(no_hp_def, "decay_nohp", "player")
	assert_false(no_hp_instance.has("hp"), "a definition without hp creates an instance without hp")
	var slot = engine.own.get_battle_card(0)
	slot.set_item(engine._make_card_instance(engine.cards["decay_armor"], "decay_armor_p", "player"))
	engine.take_commands()
	assert_eq(slot.cur_ad, 0, "Decay armor has no durability")
	assert_eq(slot.item_decay, 3)
	assert_eq(slot.get_power_value("shield"), 2)
	assert_eq(slot.get_power_value("mshield"), 1)
	var hp_before: int = slot.cur_hp
	engine._damage_slot(slot, 3, [], null, "melee")
	assert_eq(slot.cur_hp, hp_before - 1, "Shield 2 leaves 1 damage and armor absorbs none")
	assert_eq(slot.cur_ad, 0)
	assert_not_null(slot.item, "a hit does not break an item without durability")
	# One End Turn = one round of protection. Decay counts down at the start of
	# the player's next preparation, then destroys the item on the third tick.
	assert_eq(engine.handle_attack(), "")
	engine.take_commands()
	assert_eq(engine.round, 3)
	assert_not_null(slot.item)
	assert_eq(slot.item_decay, 2)
	assert_eq(engine.handle_attack(), "")
	engine.take_commands()
	assert_not_null(slot.item)
	assert_eq(slot.item_decay, 1)
	assert_eq(engine.handle_attack(), "")
	var commands := engine.take_commands()
	assert_eq(engine.round, 5)
	assert_null(slot.item)
	assert_eq(slot.item_decay, 0)
	assert_eq(slot.cur_ad, 0)
	assert_eq(slot.get_power_value("shield"), 0)
	assert_eq(slot.get_power_value("decay"), 0)
	assert_eq(_attack_events(commands, "destroy").size(), 1)


# dup-ok: focused scenario test repeats shared setup
func test_enemy_decay_armor_counts_down_at_enemy_preparation() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "tank2", 0)
	_strip_attack(engine, "player", 0)
	_strip_attack(engine, "enemy", 0)
	var slot = engine.enemy.get_battle_card(0)
	slot.set_item(engine._make_card_instance(engine.cards["decay_armor"], "decay_armor_e", "enemy"))
	engine.take_commands()
	assert_eq(slot.cur_ad, 0)
	assert_eq(slot.item_decay, 3)
	assert_eq(engine.handle_attack(), "")
	engine.take_commands()
	assert_eq(engine.round, 3)
	assert_eq(slot.item_decay, 2)
	assert_eq(engine.handle_attack(), "")
	engine.take_commands()
	assert_eq(slot.item_decay, 1)
	assert_eq(engine.handle_attack(), "")
	var commands := engine.take_commands()
	assert_null(slot.item)
	var destroy_events := _attack_events(commands, "destroy")
	assert_eq(destroy_events.size(), 1)
	assert_eq(str(destroy_events[0].get("tar_user_id", "")), "enemy")


## Real Shield and Rock Armor data: Decay 1 protects through the enemy's next
## turn, then breaks at the start of the player's next preparation.
# dup-ok: focused scenario test repeats shared setup
func test_real_shield_and_rock_armor_are_decay_one_and_break_next_turn() -> void:
	var test_cards: Dictionary = cards.duplicate(true)
	test_cards["decay_attacker"] = Fixture.card_def(
		"decay_attacker", "Decay Attacker", "monster", 1, 8, [{"name": "melee", "value": 3}], 2
	)
	for item_id in ["220172", "220252"]:
		var real_setup := {
			"battle_id": "real_decay_" + str(item_id),
			"title": "Real Decay",
			"max_rounds": 50,
			"player_deck": {"monsters": ["120011", "120011"], "items": [item_id, item_id]},
			"enemy_deck": {"monsters": ["decay_attacker", "decay_attacker"], "items": ["40003"]},
		}
		var engine := BattleEngine.new(test_cards, real_setup, 11)
		engine.start()
		engine.take_commands()
		engine.round = 2
		_neutralize_enemy_turn(engine)
		_place(engine, "player", "120011", 0)  # Lost Drums, 5 HP
		_place(engine, "enemy", "decay_attacker", 0)  # Melee 3
		_strip_attack(engine, "player", 0)
		engine.own.cur_crystal = 9
		_give(engine, "player", str(item_id), 2)
		assert_eq(
			engine.handle_move({"src_pos": 2, "is_enemy": false, "target_pos": 0}),
			"",
			"%s equips on a Fortune monster" % str(item_id)
		)
		var slot = engine.own.get_battle_card(0)
		assert_eq(slot.item_decay, 1, "%s has Decay 1" % str(item_id))
		assert_eq(slot.cur_ad, 0, "%s has no durability" % str(item_id))
		assert_eq(slot.get_power_value("shield"), 2, "%s keeps Shield 2" % str(item_id))
		assert_eq(slot.get_power_value("mshield"), 1, "%s keeps Mshield 1" % str(item_id))
		engine.take_commands()
		assert_eq(engine.handle_attack(), "")
		var commands := engine.take_commands()
		assert_eq(engine.round, 3)
		assert_eq(slot.cur_hp, 4, "%s Shield 2 cuts the live Melee 3 hit to 1" % str(item_id))
		assert_null(slot.item, "%s breaks at the next preparation" % str(item_id))
		assert_eq(slot.item_decay, 0)
		assert_eq(slot.get_power_value("shield"), 0)
		assert_eq(slot.get_power_value("mshield"), 0)
		assert_eq(_attack_events(commands, "destroy").size(), 1, "%s emits one destroy event" % str(item_id))
		assert_eq(engine.handle_attack(), "")
		engine.take_commands()
		assert_eq(slot.cur_hp, 1, "%s stops protecting on the following enemy turn" % str(item_id))


## Enemy-equipped real Shield and Rock Armor: Decay 1 protects through the
## player's next attack, then breaks at the start of the enemy preparation.
# dup-ok: focused scenario test repeats shared setup
func test_real_shield_and_rock_armor_on_enemy_break_at_enemy_preparation() -> void:
	var test_cards: Dictionary = cards.duplicate(true)
	test_cards["decay_attacker"] = Fixture.card_def(
		"decay_attacker", "Decay Attacker", "monster", 1, 8, [{"name": "melee", "value": 3}], 4
	)
	for item_id in ["220172", "220252"]:
		var engine := BattleEngine.new(test_cards, {
			"battle_id": "real_enemy_decay_" + str(item_id),
			"title": "Real Enemy Decay",
			"max_rounds": 50,
			"player_deck": {"monsters": ["decay_attacker", "decay_attacker"], "items": ["40003", "40003"]},
			"enemy_deck": {"monsters": ["110032", "110032"], "items": ["40003"]},
		}, 11)
		engine.start()
		engine.take_commands()
		engine.round = 2
		_neutralize_enemy_turn(engine)
		_place(engine, "player", "decay_attacker", 0)  # Melee 3
		_place(engine, "enemy", "110032", 0)  # Triclops, 7 HP
		_strip_attack(engine, "enemy", 0)
		var slot = engine.enemy.get_battle_card(0)
		slot.set_item(engine._make_card_instance(engine.cards[str(item_id)], "enemy_real_item", "enemy"))
		assert_eq(slot.item_decay, 1, "%s on an enemy has Decay 1" % str(item_id))
		assert_eq(slot.cur_ad, 0, "%s on an enemy has no durability" % str(item_id))
		assert_eq(slot.get_power_value("shield"), 2, "%s on an enemy keeps Shield 2" % str(item_id))
		assert_eq(slot.get_power_value("mshield"), 1, "%s on an enemy keeps Mshield 1" % str(item_id))
		engine.take_commands()
		assert_eq(engine.handle_attack(), "")
		var commands := engine.take_commands()
		assert_eq(engine.round, 3)
		assert_eq(slot.cur_hp, 6, "%s Shield 2 cuts the live Melee 3 hit to 1" % str(item_id))
		assert_null(slot.item, "%s on an enemy breaks at enemy preparation" % str(item_id))
		assert_eq(slot.item_decay, 0)
		assert_eq(slot.get_power_value("shield"), 0)
		var destroy_events := _attack_events(commands, "destroy")
		assert_eq(destroy_events.size(), 1, "%s on an enemy emits one destroy event" % str(item_id))
		assert_eq(str(destroy_events[0].get("tar_user_id", "")), "enemy")


func test_slot_item_decay_resets_on_replace_and_clean() -> void:
	var slot := Model.Slot.new()
	slot.set_monster(Fixture.card_def("m", "M", "monster", 1, 3, [], 64))
	var decay_card: Dictionary = _mini_cards()["decay_armor"]
	slot.set_item(decay_card.duplicate(true))
	assert_eq(slot.cur_ad, 0)
	assert_eq(slot.item_decay, 3)
	slot.set_item(Fixture.card_def("coatx", "Coat", "armor", 1, 2, [], 64))
	assert_eq(slot.item_decay, 0)
	slot.set_item(decay_card.duplicate(true))
	slot.clean_item()
	assert_eq(slot.item_decay, 0)


# ----------------------------------------------------------------- consumes

# dup-ok: scenario test repeats standard battle setup and scripted play
func test_damage_consume_hits_enemy_and_can_kill() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "bolt", 0)
	_place(engine, "enemy", "brute2", 0)
	engine.enemy.get_battle_card(0).cur_hp = 2
	var error_code: String = engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0})
	assert_eq(error_code, "")
	assert_null(engine.enemy.get_battle_card(0))
	var attack_count := 0
	for command in _drain(engine):
		if str(command.cmd) == "cmd_battle_attack":
			attack_count += 1
	assert_eq(attack_count, 1)


func test_consume_requires_matching_side() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "bolt", 0)
	_place(engine, "player", "brute", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}),
		"battle_consume_deploy_target_fail"
	)


func test_crystal_only_consume_is_sacrifice_fuel_not_a_spell() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "tear", 0)
	_place(engine, "enemy", "brute2", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}),
		"extra_crystal_use_desc"
	)
	# Sacrificing it pays the crystal power: 1 (consume) + 2 (power).
	engine.own.is_sacrifice = true
	var before := engine.own.cur_crystal
	assert_eq(engine.handle_sacrifice({"is_hand": true, "pos": 0}), "")
	assert_eq(engine.own.cur_crystal, before + 3)


func test_heal_consume_restores_own_unit() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "potion", 0)
	_place(engine, "player", "brute", 0)
	engine.own.get_battle_card(0).cur_hp = 2
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_eq(engine.own.get_battle_card(0).cur_hp, 4)


func test_hexed_doubles_magic_damage_before_mshield() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "wizard", 0)  # magic 2
	_place(engine, "enemy", "hexed_warden", 0)  # hp 8, mshield 1, hexed
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var target = engine.enemy.get_battle_card(0)
	assert_not_null(target)
	assert_eq(target.cur_hp, 5, "magic 2 doubles to 4, then Mshield 1 leaves 3 damage")


# dup-ok: focused scenario test repeats shared setup
func test_hexed_magic_doubles_before_reflect() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "wizard", 0)  # magic 2, hp 3
	_place(engine, "enemy", "hexed_mirror", 0)  # hp 8, reflect 1, hexed
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var target = engine.enemy.get_battle_card(0)
	var wizard = engine.own.get_battle_card(0)
	assert_not_null(target)
	assert_not_null(wizard)
	assert_eq(target.cur_hp, 5, "magic 2 doubles to 4, Reflect 1 takes 1, target takes 3")
	assert_eq(wizard.cur_hp, 2, "Reflect 1 hits the caster once")


# dup-ok: focused scenario test repeats shared setup
func test_hexed_does_not_double_physical_damage() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)  # melee 2
	_place(engine, "enemy", "hexed_brute", 0)  # hp 8, hexed
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 6, "melee 2 is not doubled")


# dup-ok: focused scenario test repeats shared setup
func test_hexed_does_not_double_consume_damage() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "bolt", 0)
	_place(engine, "enemy", "hexed_brute", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 6, "consume Damage 2 is not doubled by Hexed")


# dup-ok: focused scenario test repeats shared setup
func test_unhealable_unit_is_not_a_heal_target() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "potion", 0)
	_place(engine, "player", "unhealable_brute", 0)
	assert_eq(engine.get_place_slots(0).own, [], "Unhealable ally is not a legal Heal target")
	assert_false(engine.can_play(0), "Heal is unplayable with only an Unhealable ally")
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}),
		"battle_consume_deploy_target_fail"
	)
	assert_eq(engine.own.cur_crystal, 9, "rejected Heal costs no crystal")
	assert_not_null(engine.own.get_hand_card(0), "rejected Heal stays in hand")
	_place(engine, "player", "brute", 1)
	assert_eq(engine.get_place_slots(0).own, [1], "normal ally stays a legal Heal target")


# dup-ok: focused scenario test repeats shared setup
func test_unhealable_unit_ignores_heal_and_heal_all() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "herb_garden", 0)
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "unhealable_brute", 1)
	var brute = engine.own.get_battle_card(0)
	var marked = engine.own.get_battle_card(1)
	brute.cur_hp = 2
	marked.cur_hp = 1
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_eq(brute.cur_hp, 4, "Heal All still heals other allies")
	assert_eq(marked.cur_hp, 1, "Heal All skips an Unhealable unit")
	var commands := _drain(engine)
	var heal_events := _attack_events(commands, "heal")
	assert_eq(heal_events.size(), 1, "only the healable ally gets a heal event")
	assert_eq(_anim_events(commands, "heal_all").size(), 1, "no heal animation for the unhealable ally")
	var direct_events: Array = []
	engine._combat().heal_slot(marked, 2, direct_events)
	assert_eq(marked.cur_hp, 1, "direct healing is blocked")
	assert_true(direct_events.is_empty(), "blocked heal emits no heal event")
	var ai_engine := _engine()
	_place(ai_engine, "player", "unhealable_brute", 0)
	ai_engine.own.get_battle_card(0).cur_hp = 1
	var ai := BattleAI.new(ai_engine)
	assert_almost_eq(ai._ai_spell_value(_spell_card("heal", 2), ai_engine.own.get_battle_card(0)), 0.0, 0.001)
	assert_almost_eq(ai._ai_spell_value(_spell_card("heal_all", 2), ai_engine.own.get_battle_card(0)), 0.0, 0.001)


func test_immunity_blocks_consume() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "bolt", 0)
	_place(engine, "enemy", "guarded", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}),
		"battle_immunity_consume_card"
	)


func test_all_target_consume_hits_the_whole_enemy_board() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "storm", 0)
	_place(engine, "enemy", "brute2", 0)
	_place(engine, "enemy", "tank2", 1)
	var error_code: String = engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0})
	assert_eq(error_code, "")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 3)
	assert_eq(engine.enemy.get_battle_card(1).cur_hp, 4)


func test_unsummon_returns_enemy_monster_to_deck() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "recall", 0)
	_place(engine, "enemy", "brute2", 0)
	var deck_before := engine.enemy.monster_card.size()
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_null(engine.enemy.get_battle_card(0))
	assert_eq(engine.enemy.monster_card.size(), deck_before + 1)
	# The wipeout meter went back up: the monster still exists in the deck.
	assert_true(engine.enemy.get_monster_total() > 0)


func test_destroy_consume_removes_armor() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "shatter", 0)
	_place(engine, "enemy", "brute2", 0)
	var coat: Dictionary = _mini_cards()["coat"]
	engine.enemy.get_battle_card(0).set_item(engine._make_card_instance(coat, "coat_e", "enemy"))
	assert_true(engine.enemy.get_battle_card(0).cur_ad > 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_eq(engine.enemy.get_battle_card(0).cur_ad, 0)


# dup-ok: focused scenario test repeats shared setup
func test_destroy_consume_removes_zero_durability_decay_armor() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "shatter", 0)
	_place(engine, "enemy", "brute2", 0)
	var slot = engine.enemy.get_battle_card(0)
	slot.set_item(engine._make_card_instance(engine.cards["decay_armor"], "decay_e", "enemy"))
	engine.take_commands()
	assert_eq(slot.cur_ad, 0)
	assert_eq(slot.item_decay, 3)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_null(slot.item)
	assert_eq(slot.cur_ad, 0)
	assert_eq(slot.item_decay, 0)
	assert_eq(_attack_events(_drain(engine), "destroy").size(), 1)


func test_silence_consume_hits_non_immune_units_and_blocks_magic() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "silence_hex", 0)
	_place(engine, "enemy", "brute2", 0)
	_place(engine, "enemy", "guarded", 1)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_true(engine.enemy.get_battle_card(0).is_silenced())
	assert_false(engine.enemy.get_battle_card(1).is_silenced(), "immunity blocks silence")
	var status_events := _attack_events(_drain(engine), "status")
	assert_eq(status_events.size(), 1)
	assert_eq(str(status_events[0].get("power_name", "")), Model.ST_SILENCED)
	# A silenced pure mage cannot fall through to melee or ranged damage.
	_place(engine, "player", "wizard", 0)
	var wizard = engine.own.get_battle_card(0)
	wizard.set_status(Model.ST_SILENCED, 1, 1)
	var events: Array = []
	assert_false(engine._slot_attack_magic(wizard, engine.enemy, events))
	assert_true(events.is_empty())


func test_disarm_consume_removes_any_attached_item() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "disarm_rod", 0)
	_place(engine, "enemy", "brute2", 0)
	var slot = engine.enemy.get_battle_card(0)
	var coat: Dictionary = _mini_cards()["coat"]
	slot.set_item(engine._make_card_instance(coat, "coat_e", "enemy"))
	assert_true(slot.cur_ad > 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_null(slot.item)
	assert_eq(slot.cur_ad, 0)
	assert_eq(_attack_events(_drain(engine), "destroy").size(), 1)
	# Zero-durability equipment (including Decay armor) is still attached equipment.
	engine.own.cur_crystal = 9
	_give(engine, "player", "disarm_rod", 0)
	slot.set_item(engine._make_card_instance(engine.cards["decay_armor"], "decay_e", "enemy"))
	assert_eq(slot.cur_ad, 0)
	assert_eq(slot.item_decay, 3)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_null(slot.item, "disarm removes an attached item with cur_ad == 0")
	assert_eq(slot.item_decay, 0)
	assert_eq(_attack_events(_drain(engine), "destroy").size(), 1)
	# A unit with no item is unchanged and emits no destroy event.
	engine.own.cur_crystal = 9
	_give(engine, "player", "disarm_rod", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_true(_attack_events(_drain(engine), "destroy").is_empty())


func test_heal_all_consume_heals_every_own_unit() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "herb_garden", 0)
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "tank", 1)
	var brute = engine.own.get_battle_card(0)
	var tank = engine.own.get_battle_card(1)
	brute.cur_hp = 2
	tank.cur_hp = 3
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_eq(brute.cur_hp, 4)
	assert_eq(tank.cur_hp, 5)


func test_boost_consume_power_adds_armor() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "aegis", 0)
	_place(engine, "player", "brute", 0)
	var slot = engine.own.get_battle_card(0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_eq(slot.cur_ad, 2, "boost 2 adds to cur_ad")
	assert_eq(_attack_events(_drain(engine), "armor").size(), 1)


func test_consume_crystal_power_with_second_effect_adds_crystal_and_damages() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "siphon", 0)
	_place(engine, "enemy", "brute2", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_eq(engine.own.cur_crystal, 9, "cost 1 is offset by crystal power +1")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 3)


# ------------------------------------------------------------------- combat

func test_attack_phases_alternate_with_preparation() -> void:
	var engine := _engine()
	_neutralize_enemy_turn(engine)
	_give(engine, "player", "tank", 0)
	_give(engine, "enemy", "brute2", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	engine.take_commands()
	assert_eq(engine.handle_attack(), "")
	var opening: Array = []
	for command in engine.take_commands():
		if command.cmd in ["cmd_battle_prepa", "cmd_battle_phase"]:
			opening.append([command.cmd, command.data.user_id])
	assert_eq(opening, [
		["cmd_battle_prepa", "enemy"], ["cmd_battle_phase", "enemy"],
		["cmd_battle_prepa", engine.own.user_id]
	])
	assert_eq(engine.handle_attack(), "")
	var following: Array = []
	for command in engine.take_commands():
		if command.cmd in ["cmd_battle_prepa", "cmd_battle_phase"]:
			following.append([command.cmd, command.data.user_id])
	assert_eq(following, [
		["cmd_battle_phase", engine.own.user_id], ["cmd_battle_prepa", "enemy"],
		["cmd_battle_phase", "enemy"], ["cmd_battle_prepa", engine.own.user_id]
	])


func test_final_combat_is_presented_before_the_result() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "brute2", 0)
	engine.enemy.get_battle_card(0).cur_hp = 1
	assert_eq(engine.handle_attack(), "")
	var commands := engine.take_commands()
	var attack_index := -1
	var result_index := -1
	for i in range(commands.size()):
		if commands[i].cmd == "cmd_battle_attack":
			attack_index = i
		elif commands[i].cmd == "cmd_battle_over":
			result_index = i
	assert_true(attack_index >= 0)
	assert_true(result_index > attack_index)


func test_rally_does_not_grant_missing_attack_types() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "archer", 1)
	_place(engine, "player", "banner", 2)
	for slot in engine.own.battle_slot:
		slot.set_status(Model.ST_RALLIED, 1, 1)
	assert_eq(engine.own.get_battle_card(0).get_melee_strength(), 3)
	assert_eq(engine.own.get_battle_card(0).get_ranged_strength(), 0)
	assert_eq(engine.own.get_battle_card(1).get_ranged_strength(), 3)
	assert_eq(engine.own.get_battle_card(1).get_melee_strength(), 0)
	assert_eq(engine.own.get_battle_card(2).get_melee_strength(), 0)
	assert_eq(engine.own.get_battle_card(2).get_ranged_strength(), 0)


func test_playability_excludes_incompatible_equipment_and_immune_targets() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "sword", 0)  # kind 2
	_give(engine, "player", "bolt", 1)
	_place(engine, "player", "brute2", 0)  # kind 64
	_place(engine, "enemy", "guarded", 0)
	assert_false(engine.can_play(0))
	assert_false(engine.can_play(1))
	assert_eq(engine.get_place_slots(0).own.size(), 0)
	assert_eq(engine.get_place_slots(1).enemy.size(), 0)


func test_newly_deployed_units_attack_in_the_same_round() -> void:
	var engine := _engine()
	_neutralize_enemy_turn(engine)
	_give(engine, "player", "tank", 0)
	_give(engine, "enemy", "brute2", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_eq(engine.handle_attack(), "")
	var player_slot = engine.own.get_battle_card(0)
	var enemy_slot = engine.enemy.get_battle_card(0)
	assert_not_null(player_slot)
	assert_not_null(enemy_slot)
	if player_slot != null and enemy_slot != null:
		assert_eq(enemy_slot.cur_hp, 4, "Opening player deployment waits for the player's attack phase")
		assert_eq(player_slot.cur_hp, 3, "New enemy unit attacks immediately")
	assert_eq(engine.round, 2)
	_give(engine, "player", "brute", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 2, "New player unit attacks during its next attack phase")


func test_combat_player_front_melee_trades_with_enemy_front() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)  # melee 2
	_place(engine, "enemy", "tank2", 0)  # melee 1, hp 5
	assert_eq(engine.handle_attack(), "")
	var enemy_slot = engine.enemy.get_battle_card(0)
	var player_slot = engine.own.get_battle_card(0)
	assert_not_null(enemy_slot)
	assert_not_null(player_slot)
	assert_eq(enemy_slot.cur_hp, 3)  # took the brute's melee 2
	assert_eq(player_slot.cur_hp, 3)  # traded back for 1
	assert_eq(engine.round, 3)
	assert_eq(engine.own.cur_crystal, 6)  # starting 3 + 3 round crystals


func test_round_income_is_three_crystals_for_both_sides() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "tank2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.own.cur_crystal = 0
	engine.enemy.cur_crystal = 0
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.round, 3)
	assert_eq(engine.own.cur_crystal, 3, "player gains 3 crystals per round")
	assert_eq(engine.enemy.cur_crystal, 3, "enemy gains 3 crystals per round")
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.own.cur_crystal, 6, "player keeps gaining 3 each round")
	assert_eq(engine.enemy.cur_crystal, 6, "enemy keeps gaining 3 each round")


func test_ranged_back_row_hits_the_diagonal_slot() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "archer", 1)  # ranged, back row
	_place(engine, "enemy", "tank2", 0)
	_place(engine, "enemy", "brute2", 2)  # diagonal from the archer
	_strip_attack(engine, "enemy", 0)
	_strip_attack(engine, "enemy", 2)
	assert_eq(engine.handle_attack(), "")
	var diagonal = engine.enemy.get_battle_card(2)
	if diagonal != null:
		assert_eq(diagonal.cur_hp, 2, "ranged 2 should hit the diagonal slot")
	var front = engine.enemy.get_battle_card(0)
	if front != null:
		assert_eq(front.cur_hp, 3, "the front slot only takes the melee trade")


func test_magic_prefers_the_opposite_slot_then_front() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "wizard", 1)  # magic from the back row
	_place(engine, "enemy", "brute2", 0)  # nothing opposite slot 1
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var front = engine.enemy.get_battle_card(0)
	if front != null:
		assert_eq(front.cur_hp, 2, "magic 2 falls back to the front-most foe")


func test_reflect_reduces_magic_and_hits_the_caster() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "wizard", 0)  # magic 2, hp 3
	_place(engine, "enemy", "mirror", 0)  # reflect 1, hp 4
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var mirror = engine.enemy.get_battle_card(0)
	assert_not_null(mirror)
	assert_eq(mirror.cur_hp, 3, "reflect 1 should reduce magic 2 to 1")
	var wizard = engine.own.get_battle_card(0)
	assert_not_null(wizard)
	assert_eq(wizard.cur_hp, 2, "reflect 1 should deal 1 back to the caster")


func test_reflect_two_negates_magic_two_without_self_kill() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "wizard", 0)  # magic 2, hp 3
	_place(engine, "enemy", "mirror2", 0)  # reflect 2, hp 5
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var mirror = engine.enemy.get_battle_card(0)
	assert_not_null(mirror)
	assert_eq(mirror.cur_hp, 5, "reflect 2 should absorb magic 2")
	var wizard = engine.own.get_battle_card(0)
	assert_not_null(wizard)
	assert_eq(wizard.cur_hp, 1, "reflect 2 should deal 2 back, not kill a 3 HP caster")


func test_caster_mshield_reduces_reflected_damage() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "wizard3", 0)  # magic 3, mshield 1, hp 4
	_place(engine, "enemy", "mirror2", 0)  # reflect 2, hp 5
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var mirror = engine.enemy.get_battle_card(0)
	assert_not_null(mirror)
	assert_eq(mirror.cur_hp, 4, "reflect 2 should take 2 of the magic 3, leaving 1")
	var wizard = engine.own.get_battle_card(0)
	assert_not_null(wizard)
	assert_eq(wizard.cur_hp, 3, "mshield 1 should reduce reflected 2 to 1")


func test_attack_with_no_blocker_whiffs_in_deck_wipeout_mode() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	engine.enemy.monster_card = [
		engine._make_card_instance(engine.cards["brute2"], "res_1", "enemy")
	]
	var total_before := engine.enemy.get_monster_total()
	assert_eq(engine.handle_attack(), "")
	assert_false(engine.is_over)
	assert_eq(engine.enemy.get_monster_total(), total_before)


# dup-ok: scenario test repeats standard battle setup and scripted play
func test_thorns_react_to_melee() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)  # melee 2, hp 4
	_place(engine, "enemy", "spiker", 0)  # thorns 2
	_strip_attack(engine, "enemy", 0)  # keep the reply at zero
	assert_eq(engine.handle_attack(), "")
	var player_slot = engine.own.get_battle_card(0)
	if player_slot != null:
		assert_true(player_slot.cur_hp <= 2, "thorns should bite the melee attacker")


func test_counter_returns_half_the_melee_hit_rounded_up() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute2", 0)  # melee 3, hp 4
	_place(engine, "enemy", "brawler", 0)  # counter, melee 2, hp 4
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var player_slot = engine.own.get_battle_card(0)
	var brawler = engine.enemy.get_battle_card(0)
	assert_not_null(player_slot)
	assert_not_null(brawler)
	assert_eq(brawler.cur_hp, 1, "brawler takes the full melee 3")
	assert_eq(player_slot.cur_hp, 2, "counter returns half of melee 3, rounded up (2)")


func test_breaker_deals_bonus_damage_to_armor() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "breaker", 0)  # melee 2 + breaker
	_place(engine, "enemy", "tank2", 0)  # hp 5
	var target = engine.enemy.get_battle_card(0)
	target.set_item(engine.cards["plate"].duplicate(true))
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	assert_eq(target.cur_ad, 1, "breaker turns melee 2 into 3 armor damage")
	assert_eq(target.cur_hp, 5, "the armor still absorbs the whole hit")


# dup-ok: parallel combat scenario repeats shared setup and assertions
func test_ranged_hits_armored_target_without_random_block() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "archer", 1)  # ranged 2, no diagonal target
	_place(engine, "enemy", "tank2", 0)  # hp 5, front fallback
	var target = engine.enemy.get_battle_card(0)
	target.set_item(engine.cards["coat"].duplicate(true))
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	assert_null(target.item, "ranged 2 removes the durability-2 coat every time")
	assert_eq(target.cur_hp, 5, "the armor absorbs the ranged hit")


func test_shield_reduces_incoming_melee() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)  # melee 2
	_place(engine, "enemy", "warden", 0)  # shield 1, hp 4
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var warden = engine.enemy.get_battle_card(0)
	if warden != null:
		assert_eq(warden.cur_hp, 3, "shield 1 should absorb one of the melee 2")


func test_reach_lets_back_row_melee_strike_and_thrash_hits_frontmost_back() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "lancer", 1)  # melee 2 + reach + thrash, back row
	_place(engine, "enemy", "tank2", 0)  # front blocker, hp 5
	_place(engine, "enemy", "tank2", 1)  # first back-row unit, hp 5
	_place(engine, "enemy", "brute2", 2)  # second back-row unit, hp 4
	_strip_attack(engine, "enemy", 0)
	_strip_attack(engine, "enemy", 1)
	_strip_attack(engine, "enemy", 2)
	assert_eq(engine.handle_attack(), "")
	var front = engine.enemy.get_battle_card(0)
	var first_back = engine.enemy.get_battle_card(1)
	var second_back = engine.enemy.get_battle_card(2)
	assert_not_null(front)
	assert_not_null(first_back)
	assert_not_null(second_back)
	assert_eq(front.cur_hp, 3, "reach should let the back-row lancer hit the front")
	assert_eq(first_back.cur_hp, 4, "thrash 1 hits the front-most back-row unit")
	assert_eq(second_back.cur_hp, 4, "thrash does not hit deeper back-row units")


# dup-ok: parallel combat scenario repeats shared setup and assertions
func test_aggro_redirects_ranged_fire() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "archer", 1)  # ranged 2, diagonal = enemy slot 2
	_place(engine, "enemy", "bulwark", 0)  # first aggro taunt in slot order
	_place(engine, "enemy", "bulwark", 1)  # second aggro taunt, hp 5
	_place(engine, "enemy", "brute2", 2)  # would normally be the diagonal target
	_strip_attack(engine, "enemy", 0)
	_strip_attack(engine, "enemy", 1)
	_strip_attack(engine, "enemy", 2)
	assert_eq(engine.handle_attack(), "")
	var back = engine.enemy.get_battle_card(2)
	if back != null:
		assert_eq(back.cur_hp, 4, "aggro should pull the shot to the front")
	var first_taunt = engine.enemy.get_battle_card(0)
	var second_taunt = engine.enemy.get_battle_card(1)
	assert_not_null(first_taunt)
	assert_not_null(second_taunt)
	assert_eq(first_taunt.cur_hp, 3, "the first Aggro unit in slot order takes the ranged 2")
	assert_eq(second_taunt.cur_hp, 5, "later Aggro units do not split the shot randomly")


func test_regenerate_survives_one_lethal_blow() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)  # melee 2
	_place(engine, "enemy", "phoenix", 0)  # hp 2, regenerate
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var phoenix = engine.enemy.get_battle_card(0)
	assert_not_null(phoenix)
	assert_eq(phoenix.cur_hp, 1, "regenerate should save it at 1 hp")
	# A second hit finishes it for good.
	assert_eq(engine.handle_attack(), "")
	assert_null(engine.enemy.get_battle_card(0))


func test_drain_crystal_pays_the_killer() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "leech", 0)  # melee 2 + drain_crystal
	_place(engine, "enemy", "brute2", 0)
	engine.enemy.get_battle_card(0).cur_hp = 2  # dies to melee 2
	var crystal_before := engine.own.cur_crystal
	assert_eq(engine.handle_attack(), "")
	# +1 kill spoil (DamageSlot) +1 drain_crystal. The kill wipes out the
	# neutralized enemy, so the battle ends before round income pays out.
	assert_eq(engine.own.cur_crystal, crystal_before + 2)


func test_disease_lands_on_physical_hits() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "plaguebearer", 0)
	_place(engine, "enemy", "tank2", 0)
	assert_eq(engine.handle_attack(), "")
	var tank = engine.enemy.get_battle_card(0)
	assert_not_null(tank)
	assert_true(tank.is_status("diseased"), "physical hit applies Diseased")
	assert_eq(tank.get_melee_strength(), 0, "Diseased removes 1 Melee strength")


func test_disease_reduces_every_attack_type() -> void:
	# dup-ok: focused Disease test reuses the standard battle setup
	var engine := _engine()
	_place(engine, "enemy", "archer", 0)
	_place(engine, "enemy", "wizard", 1)
	_place(engine, "enemy", "tank2", 2)
	for pos in range(3):
		engine.enemy.get_battle_card(pos).set_status(Model.ST_DISEASED, 2, 1)
	assert_eq(engine.enemy.get_battle_card(0).get_ranged_strength(), 1)
	assert_eq(engine.enemy.get_battle_card(1).get_magic_strength(), 1)
	assert_eq(engine.enemy.get_battle_card(2).get_melee_strength(), 0)



func test_disease_wears_off_after_two_enemy_attacks() -> void:
	# dup-ok: focused Disease expiry test reuses the standard battle setup
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "tank2", 0)
	engine.enemy.get_battle_card(0).set_status(Model.ST_DISEASED, 2, 1)
	assert_eq(engine.handle_attack(), "")
	var diseased = engine.enemy.get_battle_card(0)
	assert_not_null(diseased)
	assert_true(diseased.is_status(Model.ST_DISEASED))
	assert_eq(engine.own.get_battle_card(0).cur_hp, 6, "Diseased unit deals no damage at 0 strength")
	assert_eq(engine.handle_attack(), "")
	diseased = engine.enemy.get_battle_card(0)
	assert_not_null(diseased)
	assert_false(diseased.is_status(Model.ST_DISEASED), "Disease expires after two rounds")
	assert_eq(diseased.get_melee_strength(), 1)
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.own.get_battle_card(0).cur_hp, 5, "A healed unit attacks normally again")


func test_disease_consumes_apply_diseased_to_targets() -> void:
	# dup-ok: focused Disease consume test reuses the standard battle setup
	var engine := _engine()
	_place(engine, "enemy", "guarded", 0)
	_place(engine, "enemy", "tank2", 1)
	_place(engine, "enemy", "brute2", 2)
	var single: Array = engine._apply_card_powers(
		engine.cards["plague"], engine.enemy.get_battle_card(1), engine.own, "enemy"
	)
	assert_false(engine.enemy.get_battle_card(0).is_status(Model.ST_DISEASED), "Immunity blocks Disease")
	assert_true(engine.enemy.get_battle_card(1).is_status(Model.ST_DISEASED), "Disease marks its target")
	assert_false(engine.enemy.get_battle_card(2).is_status(Model.ST_DISEASED), "Disease is single-target")
	var single_events := 0
	for event in single:
		if str(event.get("type", "")) == "status" and str(event.get("power_name", "")) == Model.ST_DISEASED:
			single_events += 1
	assert_eq(single_events, 1)
	engine.enemy.get_battle_card(1).del_status(Model.ST_DISEASED)
	var area: Array = engine._apply_card_powers(
		engine.cards["blight"], engine.enemy.get_battle_card(1), engine.own, "enemy"
	)
	assert_false(engine.enemy.get_battle_card(0).is_status(Model.ST_DISEASED), "Immunity blocks Disease All")
	assert_true(engine.enemy.get_battle_card(1).is_status(Model.ST_DISEASED), "Disease All marks its target")
	assert_true(engine.enemy.get_battle_card(2).is_status(Model.ST_DISEASED), "Disease All marks every enemy")
	var area_events := 0
	for event in area:
		if str(event.get("type", "")) == "status" and str(event.get("power_name", "")) == Model.ST_DISEASED:
			area_events += 1
	assert_eq(area_events, 2)


func test_rally_and_demoralize_activate_on_their_sides_attack_phase() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "banner", 1)  # rally 1 aura
	_place(engine, "enemy", "drummer", 0)  # demoralize 1 aura
	engine.enemy.get_battle_card(0).cur_hp = 10
	assert_eq(engine.handle_attack(), "")
	var brute = engine.own.get_battle_card(0)
	var drummer = engine.enemy.get_battle_card(0)
	# Player attack phase: Rally is active, enemy Demoralize has not activated yet.
	assert_eq(drummer.cur_hp, 7, "player attacks before the enemy aura activates")
	assert_true(brute.is_status("rallied"))
	assert_true(brute.is_status("demoralized"), "enemy aura activates on the enemy attack phase")
	# Strength math after the enemy phase: melee 2 + rallied 1 - demoralized 1 = 2.
	assert_eq(brute.get_melee_strength(), 2)
	assert_eq(engine.handle_attack(), "")
	drummer = engine.enemy.get_battle_card(0)
	assert_eq(drummer.cur_hp, 5, "Demoralize stays for the next player attack")


# dup-ok: focused scenario test repeats shared setup
func test_new_unit_attacks_before_enemy_demoralize_activates() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 1)
	_place(engine, "enemy", "drummer", 0)
	engine.enemy.get_battle_card(0).cur_hp = 10
	assert_eq(engine.handle_attack(), "")
	assert_true(engine.own.get_battle_card(1).is_status(Model.ST_DEMORALIZED))
	# Round 3 preparation: play a fresh 3-Melee unit.
	_place(engine, "player", "brute2", 0)
	assert_eq(engine.handle_attack(), "")
	var fresh = engine.own.get_battle_card(0)
	var drummer = engine.enemy.get_battle_card(0)
	assert_eq(drummer.cur_hp, 7, "fresh 3-Melee unit deals 3 before the enemy acts")
	assert_true(fresh.is_status(Model.ST_DEMORALIZED), "the enemy phase applies Demoralize after the attack")
	assert_eq(fresh.get_melee_strength(), 2)


# dup-ok: focused scenario test repeats shared setup
func test_disease_keeps_active_demoralize_and_blocks_next() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "drummer", 0)
	var drummer = engine.enemy.get_battle_card(0)
	drummer.cur_hp = 10
	# Let the enemy aura activate first.
	engine._prepare_attack_auras(engine.enemy)
	var brute = engine.own.get_battle_card(0)
	assert_true(brute.is_status(Model.ST_DEMORALIZED))
	# Disease does not remove the Demoralize that is already active.
	engine._apply_card_powers(engine.cards["plague"], drummer, engine.own, "enemy")
	assert_true(drummer.is_status(Model.ST_DISEASED))
	assert_true(brute.is_status(Model.ST_DEMORALIZED), "Disease keeps active Demoralize")
	assert_eq(brute.get_melee_strength(), 1, "active Demoralize still reduces this attack")
	# The player attacks with the active Demoralize; the enemy phase then clears it
	# and cannot activate a new one from the Diseased source.
	assert_eq(engine.handle_attack(), "")
	brute = engine.own.get_battle_card(0)
	var enemy_slot = engine.enemy.get_battle_card(0)
	assert_not_null(enemy_slot)
	assert_eq(enemy_slot.cur_hp, 9, "Demoralized 2-Melee unit deals 1 Melee damage")
	assert_false(brute.is_status(Model.ST_DEMORALIZED), "Disease prevents the next Demoralize activation")
	assert_eq(brute.get_melee_strength(), 2)


# dup-ok: focused scenario test repeats shared setup
func test_disease_keeps_active_sources_and_spares_fresh_units() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "drummer", 0)
	_place(engine, "enemy", "drummer", 1)
	engine.enemy.get_battle_card(0).cur_hp = 10
	engine.enemy.get_battle_card(1).cur_hp = 10
	assert_eq(engine.handle_attack(), "")
	var tank = engine.own.get_battle_card(0)
	assert_true(tank.is_status(Model.ST_DEMORALIZED), "two Drummers demoralize the old unit")
	# Round 3 preparation: play a fresh unit after the enemy's last attack.
	_place(engine, "player", "brute", 1)
	var fresh = engine.own.get_battle_card(1)
	assert_false(fresh.is_status(Model.ST_DEMORALIZED))
	# Disease on both sources keeps the already-active Demoralize.
	engine._apply_card_powers(engine.cards["plague"], engine.enemy.get_battle_card(0), engine.own, "enemy")
	engine._apply_card_powers(engine.cards["plague"], engine.enemy.get_battle_card(1), engine.own, "enemy")
	assert_true(tank.is_status(Model.ST_DEMORALIZED), "Disease keeps the active Demoralize")
	assert_eq(tank.get_melee_strength(), 0)
	assert_false(fresh.is_status(Model.ST_DEMORALIZED), "fresh unit stays clean until the next enemy attack")
	# Removing one Diseased source keeps the other Diseased source's active contribution.
	engine._apply_card_powers(engine.cards["recall"], engine.enemy.get_battle_card(1), engine.own, "enemy")
	assert_null(engine.enemy.get_battle_card(1))
	assert_true(tank.is_status(Model.ST_DEMORALIZED), "a Diseased source keeps its active contribution")
	assert_eq(tank.get_melee_strength(), 0)
	# The next enemy attack phase re-evaluates the remaining Diseased source and clears the old effect.
	engine._prepare_attack_auras(engine.enemy)
	assert_false(tank.is_status(Model.ST_DEMORALIZED), "Diseased sources cannot activate the next Demoralize")
	assert_eq(tank.get_melee_strength(), 1)
	assert_false(fresh.is_status(Model.ST_DEMORALIZED))


# dup-ok: focused scenario test repeats shared setup
func test_heal_removes_disease_before_restoring_hp() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "potion", 0)
	_place(engine, "player", "brute", 0)
	var brute = engine.own.get_battle_card(0)
	brute.cur_hp = 2
	brute.set_status(Model.ST_DISEASED, 2, 1)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_false(brute.is_status(Model.ST_DISEASED), "Heal removes Disease first")
	assert_eq(brute.cur_hp, 4, "Heal restores full 2 HP after removing Disease")
	var commands := _drain(engine)
	var clear_events := _attack_events(commands, "status_clear")
	assert_eq(clear_events.size(), 1, "curing Disease emits one status clear event")
	assert_eq(str(clear_events[0].get("power_name", "")), Model.ST_DISEASED)
	assert_eq(_attack_events(commands, "heal").size(), 1)


# dup-ok: focused scenario test repeats shared setup
func test_heal_all_removes_disease_before_hp_and_skips_unhealable() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "herb_garden", 0)
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "tank", 1)
	_place(engine, "player", "unhealable_brute", 2)
	var brute = engine.own.get_battle_card(0)
	var tank = engine.own.get_battle_card(1)
	var marked = engine.own.get_battle_card(2)
	brute.cur_hp = 2
	marked.cur_hp = 1
	for slot in [brute, tank, marked]:
		slot.set_status(Model.ST_DISEASED, 2, 1)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_false(brute.is_status(Model.ST_DISEASED), "Heal All removes Disease before HP")
	assert_eq(brute.cur_hp, 4)
	assert_false(tank.is_status(Model.ST_DISEASED), "full-HP Diseased ally is still cured")
	assert_eq(tank.cur_hp, 6)
	assert_true(marked.is_status(Model.ST_DISEASED), "Unhealable blocks the Disease cleanse")
	assert_eq(marked.cur_hp, 1)
	var commands := _drain(engine)
	assert_eq(_attack_events(commands, "status_clear").size(), 2, "Heal All clears Disease on both healable allies")
	assert_eq(_attack_events(commands, "heal").size(), 1, "a full-HP ally gets no heal number")


# dup-ok: focused scenario test repeats shared setup
func test_healed_demoralize_source_activates_on_next_enemy_phase() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "drummer", 0)
	var drummer = engine.enemy.get_battle_card(0)
	drummer.cur_hp = 10
	engine._prepare_attack_auras(engine.enemy)
	var brute = engine.own.get_battle_card(0)
	assert_true(brute.is_status(Model.ST_DEMORALIZED))
	engine._apply_card_powers(engine.cards["plague"], drummer, engine.own, "enemy")
	assert_true(brute.is_status(Model.ST_DEMORALIZED), "Disease keeps the active Demoralize")
	engine._apply_card_powers(engine.cards["potion"], drummer, engine.enemy, "enemy")
	assert_false(drummer.is_status(Model.ST_DISEASED), "Heal removes Disease first")
	assert_true(brute.is_status(Model.ST_DEMORALIZED), "Healing does not cancel the old active effect")
	assert_eq(engine.handle_attack(), "")
	brute = engine.own.get_battle_card(0)
	var enemy_slot = engine.enemy.get_battle_card(0)
	assert_not_null(enemy_slot)
	assert_eq(enemy_slot.cur_hp, 9, "active Demoralize reduced the player attack to 1")
	assert_true(brute.is_status(Model.ST_DEMORALIZED), "healed source activates Demoralize on the enemy phase")
	assert_eq(brute.get_melee_strength(), 1)


# dup-ok: focused scenario test repeats shared setup
func test_removing_demoralize_source_clears_active_effect() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "drummer", 0)
	engine.enemy.get_battle_card(0).cur_hp = 10
	assert_eq(engine.handle_attack(), "")
	var brute = engine.own.get_battle_card(0)
	assert_true(brute.is_status(Model.ST_DEMORALIZED))
	# Round 3 preparation: remove the source with Unsummon before attacking.
	engine.own.cur_crystal = 9
	_give(engine, "player", "recall", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_null(engine.enemy.get_battle_card(0))
	assert_false(brute.is_status(Model.ST_DEMORALIZED), "removing the source clears its active Demoralize")
	assert_eq(brute.get_melee_strength(), 2)


# dup-ok: focused scenario test repeats shared setup
func test_killing_demoralize_source_clears_active_effect() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "drummer", 0)
	engine.enemy.get_battle_card(0).cur_hp = 10
	assert_eq(engine.handle_attack(), "")
	var brute = engine.own.get_battle_card(0)
	assert_true(brute.is_status(Model.ST_DEMORALIZED))
	# Round 3 preparation: kill the source with Bolt before attacking.
	engine.enemy.get_battle_card(0).cur_hp = 2
	engine.own.cur_crystal = 9
	_give(engine, "player", "bolt", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_null(engine.enemy.get_battle_card(0))
	assert_false(brute.is_status(Model.ST_DEMORALIZED), "killing the source clears its active Demoralize")
	assert_eq(brute.get_melee_strength(), 2)


# dup-ok: scenario test repeats standard battle setup and scripted play
func test_wipeout_victory_and_defeat() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	engine.enemy.hand_card = [null, null, null, null]
	assert_true(engine.check_game_over())
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, engine.own.user_id)
	assert_eq(engine.end_reason, BattleEngine.END_WIPEOUT)
	assert_eq(str(_battle_over_data(engine).get("reason", "")), BattleEngine.END_WIPEOUT)

	var second = _engine()
	_place(second, "enemy", "brute2", 0)
	second.own.monster_card = []
	second.own.item_card = []
	second.own.hand_card = [null, null, null, null]
	assert_true(second.check_game_over())
	assert_eq(second.win_user_id, "enemy")
	assert_eq(second.end_reason, BattleEngine.END_WIPEOUT)


# dup-ok: focused scenario test repeats shared setup
func test_max_rounds_tiebreak_prefers_the_larger_forces() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "archer", 1)
	_place(engine, "enemy", "brute2", 0)
	engine.round = 50
	assert_eq(engine.handle_attack(), "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, engine.own.user_id)
	assert_eq(engine.end_reason, BattleEngine.END_TIMEOUT)
	assert_eq(str(_battle_over_data(engine).get("reason", "")), BattleEngine.END_TIMEOUT)


# dup-ok: focused scenario test repeats shared setup
func test_max_rounds_tie_counts_as_survival_and_wins() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "brute2", 0)
	assert_eq(engine.own.get_monster_total(), engine.enemy.get_monster_total())
	engine.round = 50
	assert_eq(engine.handle_attack(), "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, engine.own.user_id)
	assert_eq(engine.end_reason, BattleEngine.END_TIMEOUT)
	assert_eq(str(_battle_over_data(engine).get("reason", "")), BattleEngine.END_TIMEOUT)


func test_surrender_loses() -> void:
	var engine := _engine()
	assert_eq(engine.handle_surrender(), "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, "enemy")
	assert_eq(engine.end_reason, BattleEngine.END_SURRENDER)
	assert_eq(str(_battle_over_data(engine).get("reason", "")), BattleEngine.END_SURRENDER)


# ----------------------------------------------------------------------- AI

func test_enemy_ai_deploys_and_heals_on_its_turn() -> void:
	var engine := _engine()
	engine.enemy.cur_crystal = 9
	engine.enemy.hand_card = [null, null, null, null]
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	engine.enemy.set_hand_card(0, engine._make_card_instance(engine.cards["brute2"], "e0", "enemy"))
	engine.enemy.set_hand_card(1, engine._make_card_instance(engine.cards["potion"], "e1", "enemy"))
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "spiker", 0)
	engine.enemy.get_battle_card(0).cur_hp = 1
	assert_eq(engine.handle_attack(), "")
	var deployed := false
	var healed := false
	for pos in range(3):
		var slot = engine.enemy.get_battle_card(pos)
		if slot != null and str(slot.monster.id) == "brute2":
			deployed = true
		if slot != null and str(slot.monster.id) == "spiker":
			healed = slot.cur_hp > 1
	assert_true(healed, "AI should heal its wounded unit")
	assert_true(deployed, "AI should deploy an affordable monster")


func test_ai_sacrifices_unaffordable_cards_for_crystal() -> void:
	var engine := _engine()
	engine.enemy.cur_crystal = 0
	engine.enemy.hand_card = [null, null, null, null]
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	engine.enemy.set_hand_card(0, engine._make_card_instance(engine.cards["storm"], "e0", "enemy"))
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "brute2", 0)
	var crystal_before := engine.enemy.cur_crystal
	assert_eq(engine.handle_attack(), "")
	# storm costs 2 > 0 crystal: sacrificed for consume immolation (+1).
	assert_true(engine.enemy.cur_crystal > crystal_before)


func test_ai_sacrifices_at_most_once_per_prep() -> void:
	var engine := _engine()
	engine.enemy.cur_crystal = 0
	engine.enemy.is_sacrifice = true
	engine.enemy.hand_card = [null, null, null, null]
	_give(engine, "enemy", "brute2", 0)
	_give(engine, "enemy", "lancer", 1)
	_give(engine, "enemy", "tank2", 2)
	engine._ai_do_prep()
	var sacrifices := 0
	for command in engine.take_commands():
		if str(command.cmd) == "cmd_battle_discard":
			sacrifices += 1
	assert_eq(sacrifices, 1)
	assert_false(engine.enemy.is_sacrifice)


func test_tutorial_enemy_opening_deploy_limit_applies_only_once() -> void:
	var engine := _engine()
	_neutralize_enemy_turn(engine)
	engine.opts["enemy_opening_deploy_limit"] = 1
	engine.enemy.cur_crystal = 9
	_give(engine, "enemy", "brute2", 0)
	_give(engine, "enemy", "tank2", 1)
	_give(engine, "enemy", "spiker", 2)
	engine._ai_do_prep()
	assert_eq(engine.enemy.get_cur_monster_slot_pos(), 1)
	engine.round = 2
	engine.enemy.is_sacrifice = true
	engine._ai_do_prep()
	assert_eq(engine.enemy.get_cur_monster_slot_pos(), -1)


func test_ai_places_melee_front_and_ranged_behind() -> void:
	var engine := _engine()
	engine.enemy.battle_slot = [null, null, null]
	engine.enemy.hand_card = [null, null, null, null]
	_give(engine, "enemy", "brute2", 0)
	var action := BattleAI.new(engine)._ai_best_action(engine.enemy, 9)
	assert_eq(int(action.pos), 0)
	_place(engine, "enemy", "brute2", 0)
	_give(engine, "enemy", "archer", 0)
	action = BattleAI.new(engine)._ai_best_action(engine.enemy, 9)
	assert_eq(int(action.pos), 1)


func test_ai_uses_damage_spell_on_opponent() -> void:
	var engine := _engine()
	engine.enemy.hand_card = [null, null, null, null]
	_give(engine, "enemy", "bolt", 0)
	_place(engine, "player", "brute", 0)
	engine.own.get_battle_card(0).cur_hp = 2
	var action := BattleAI.new(engine)._ai_best_action(engine.enemy, 9)
	assert_eq(str(action.type), "consume")
	assert_eq(str(action.side), "enemy")
	assert_eq(int(action.pos), 0)


func test_ai_values_disease_spells_and_targets_only_enemies() -> void:
	var engine := _engine()
	_place(engine, "player", "brute2", 0)
	_place(engine, "player", "brute", 1)
	var ai := BattleAI.new(engine)
	var target = engine.own.get_battle_card(0)
	assert_almost_eq(ai._ai_spell_value(engine.cards["plague"], target), 2.0, 0.001)
	assert_almost_eq(ai._ai_spell_value(engine.cards["blight"], target), 3.0, 0.001)
	# Immunity and an existing Disease status both stop the value.
	_place(engine, "player", "guarded", 2)
	assert_almost_eq(ai._ai_spell_value(engine.cards["blight"], target), 3.0, 0.001)
	target.set_status(Model.ST_DISEASED, 2)
	assert_almost_eq(ai._ai_spell_value(engine.cards["plague"], target), 0.0, 0.001)
	assert_almost_eq(ai._ai_spell_value(engine.cards["blight"], target), 1.5, 0.001)
	for id in ["plague", "blight"]:
		assert_false(ai._ai_spell_target_allowed(engine.cards[id], "own"))
		assert_true(ai._ai_spell_target_allowed(engine.cards[id], "enemy"))


func test_ai_values_healing_even_when_current_hp_exceeds_heal_amount() -> void:
	var engine := _engine()
	engine.enemy.hand_card = [null, null, null, null]
	_give(engine, "enemy", "potion", 0)
	_place(engine, "enemy", "tank2", 0)
	engine.enemy.get_battle_card(0).cur_hp = 3
	var action := BattleAI.new(engine)._ai_best_action(engine.enemy, 9)
	assert_eq(str(action.type), "consume")
	assert_eq(str(action.side), "own")


# dup-ok: focused scenario test repeats shared setup
func test_ai_heals_diseased_demoralize_source_at_full_hp() -> void:
	var engine := _engine()
	engine.enemy.cur_crystal = 9
	engine.enemy.hand_card = [null, null, null, null]
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	_give(engine, "enemy", "potion", 0)
	_place(engine, "enemy", "drummer", 0)
	var drummer = engine.enemy.get_battle_card(0)
	drummer.set_status(Model.ST_DISEASED, 2, 1)
	var ai := BattleAI.new(engine)
	assert_gt(ai._ai_spell_value(engine.cards["potion"], drummer), 0.0, "AI values the Disease cleanse")
	ai.prep(engine.enemy, engine.own)
	assert_false(drummer.is_status(Model.ST_DISEASED), "AI uses Heal to cure its Diseased Demoralize source")


# dup-ok: focused scenario test repeats shared setup
func test_enemy_ai_heals_diseased_source_then_activates_demoralize() -> void:
	var engine := _engine()
	engine.round = 2
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "drummer", 0)
	var drummer = engine.enemy.get_battle_card(0)
	drummer.cur_hp = 10
	engine.enemy.cur_crystal = 9
	engine.enemy.hand_card = [null, null, null, null]
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	_give(engine, "enemy", "potion", 0)
	# Activate Demoralize once, then Disease the source.
	engine._prepare_attack_auras(engine.enemy)
	var brute = engine.own.get_battle_card(0)
	assert_true(brute.is_status(Model.ST_DEMORALIZED))
	engine._apply_card_powers(engine.cards["plague"], drummer, engine.own, "enemy")
	assert_true(drummer.is_status(Model.ST_DISEASED))
	assert_true(brute.is_status(Model.ST_DEMORALIZED), "Disease keeps the active Demoralize")
	# The player attacks with the old effect; then enemy AI prepares by healing
	# the source and its attack phase activates Demoralize again in the same turn.
	assert_eq(engine.handle_attack(), "")
	var drummer_after = engine.enemy.get_battle_card(0)
	assert_not_null(drummer_after)
	assert_false(drummer_after.is_status(Model.ST_DISEASED), "enemy AI heals its Diseased Demoralize source")
	assert_eq(drummer_after.cur_hp, 9, "active Demoralize reduced the player attack to 1")
	brute = engine.own.get_battle_card(0)
	assert_true(brute.is_status(Model.ST_DEMORALIZED), "healed source activates Demoralize in the same enemy phase")


func test_ai_prep_for_player_casts_damage_on_opponent() -> void:
	var engine := _engine()
	engine.own.hand_card = [null, null, null, null]
	_give(engine, "player", "bolt", 0)
	_place(engine, "enemy", "brute2", 0)
	engine.enemy.get_battle_card(0).cur_hp = 2
	BattleAI.new(engine).prep(engine.own, engine.enemy)
	assert_null(engine.enemy.get_battle_card(0), "player AI should damage the enemy")


func test_ai_prep_for_player_heals_own_unit() -> void:
	var engine := _engine()
	engine.own.hand_card = [null, null, null, null]
	_give(engine, "player", "potion", 0)
	_place(engine, "player", "tank", 0)
	engine.own.get_battle_card(0).cur_hp = 1
	BattleAI.new(engine).prep(engine.own, engine.enemy)
	assert_gt(engine.own.get_battle_card(0).cur_hp, 1)


func test_ai_prep_for_player_sacrifices_unaffordable_card() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 0
	engine.own.is_sacrifice = true
	engine.own.hand_card = [null, null, null, null]
	engine.own.monster_card = []
	engine.own.item_card = []
	_give(engine, "player", "storm", 0)
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "brute2", 0)
	BattleAI.new(engine).prep(engine.own, engine.enemy)
	assert_eq(engine.own.cur_crystal, 1, "player AI should sacrifice an unaffordable card")
	assert_null(engine.own.get_hand_card(0))


# ------------------------------------------------------- scripted encounter

## Chromatic Hydra engine with the shipped 5/2/Immunity stat line and heads.
func _hydra_engine(start_hp: int = 100) -> BattleEngine:
	var hydra_cards: Dictionary = _mini_cards()
	hydra_cards["990001"] = {
		"id": "990001", "name": "Chromatic Hydra", "type": "monster", "quality": "epic",
		"kind": 0, "kind_list": ["white"], "level": 1, "cost": 0, "hp": 100, "score": 0,
		"art_key": "chromatic_hydra", "tint": "#f2eee2", "description": "",
		"power_list": [
			{"name": "melee", "value": 5, "target_type": "enemy", "type": "active"},
			{"name": "rally", "value": 2, "target_type": "own", "type": "passive"},
			{"name": "immunity", "value": 1, "target_type": "", "type": "passive"},
		],
	}
	var token_defs := {
		"tok_hydra_war": [2, [["melee", 2], ["reach", 1]]],
		"tok_hydra_nature": [2, [["melee", 1], ["reach", 1], ["thorns", 1]]],
		"tok_hydra_fortune": [2, [["ranged", 2]]],
		"tok_hydra_balance": [2, [["magic", 1], ["shield", 1]]],
		"tok_hydra_chaos": [2, [["melee", 1], ["reach", 1], ["disease", 1]]],
	}
	for token_id in token_defs:
		var power_list: Array = []
		for raw in token_defs[token_id][1]:
			power_list.append({
				"name": str(raw[0]), "value": int(raw[1]),
				"target_type": "enemy" if str(raw[0]) in ["melee", "ranged", "magic"] else "own",
				"type": "active" if str(raw[0]) in ["melee", "ranged", "magic"] else "passive",
			})
		hydra_cards[token_id] = {
			"id": token_id, "name": token_id, "type": "monster", "quality": "normal",
			"kind": 0, "kind_list": [], "level": 1, "cost": 1,
			"hp": int(token_defs[token_id][0]), "score": 0, "art_key": token_id,
			"tint": "#f2eee2", "description": "", "power_list": power_list,
			"token": true, "pool": "enemy",
		}
	var hydra_setup := _mini_setup({"id": "hydra", "name": "Chromatic Hydra", "start_hp": start_hp})
	hydra_setup["enemy_deck"] = {"monsters": ["990001"], "items": []}
	var engine := BattleEngine.new(hydra_cards, hydra_setup, 7)
	engine.start()
	engine.take_commands()
	return engine


func test_hydra_starts_on_front_with_persisted_hp_and_stats() -> void:
	var engine := _hydra_engine(73)
	var boss = engine.enemy.get_battle_card(0)
	assert_not_null(boss, "Hydra starts on the front slot")
	assert_eq(str(boss.monster.id), "990001")
	assert_null(engine.enemy.get_battle_card(1))
	assert_null(engine.enemy.get_battle_card(2))
	assert_eq(boss.cur_hp, 73, "persisted HP becomes current HP")
	assert_eq(int(boss.monster.hp), 100, "maximum HP stays 100")
	assert_true(engine.enemy.monster_card.is_empty())
	assert_true(engine.enemy.item_card.is_empty())
	for card in engine.enemy.hand_card:
		assert_null(card, "boss starts on board, not in hand")
	assert_eq(boss.get_melee_strength(), 5)
	assert_eq(boss.get_power_value("rally"), 2)
	assert_true(boss.has_power("immunity"))
	engine._prepare_attack_auras(engine.enemy)
	assert_eq(boss.get_melee_strength(), 7, "Rally 2 raises its melee to 7")
	assert_eq(engine.hydra_hp_remaining(), 73)
	assert_eq(engine.hydra_damage_dealt(), 0, "no damage dealt before the fight starts")
	boss.cur_hp = 50
	assert_eq(engine.hydra_damage_dealt(), 23, "damage tracks the HP lost this battle")
	boss.cur_hp = 73
	assert_true(engine._is_hydra_boss(boss))
	_give(engine, "player", "bolt", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}),
		"battle_immunity_consume_card", "Immunity blocks consume cards"
	)


# dup-ok: summon tests share the enemy-power fire and board sync assertion block
func test_hydra_summons_colored_heads_caps_and_ramps() -> void:
	var engine := _hydra_engine(100)
	engine.round = 1
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_hydra_war"), 0, "round 1 only fields the boss")
	engine.take_commands()
	engine.round = 2
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_hydra_war"), 1, "round 2 calls the first head")
	assert_eq(engine._count_tokens(engine.enemy, "tok_hydra_nature"), 0)
	var saw_sync := false
	for command in engine.take_commands():
		if str(command.cmd) == "cmd_battle_sync":
			saw_sync = true
	assert_true(saw_sync, "summoning pushes a board sync")
	var war = engine.enemy.get_battle_card(1)
	assert_eq(war.get_melee_strength(), 2)
	assert_eq(war.cur_hp, 2)
	assert_true(war.has_power("reach"))
	engine.round = 3
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_hydra_nature"), 1, "round 3 calls the second head")
	var nature = engine.enemy.get_battle_card(2)
	assert_eq(nature.get_melee_strength(), 1)
	assert_true(nature.has_power("reach"))
	assert_true(nature.has_power("thorns"))
	engine.round = 4
	engine._fire_enemy_power()
	assert_eq(war.get_melee_strength(), 2, "odd setup turn does not upgrade")
	assert_eq(war.cur_hp, 2)
	engine.take_commands()
	engine.round = 5
	engine._fire_enemy_power()
	assert_eq(war.get_melee_strength(), 3, "full brood grows +1 attack every 2 turns")
	assert_eq(war.cur_hp, 3)
	assert_eq(int(war.monster.hp), 3)
	assert_eq(nature.get_melee_strength(), 2)
	assert_eq(nature.cur_hp, 3)
	assert_eq(engine._count_tokens(engine.enemy, "tok_hydra_fortune"), 0, "summon cap is two heads")
	# A head lost later is replaced with the next colour and the ramped bonus.
	engine.enemy.battle_slot[2] = null
	engine.enemy.compact_slots()
	engine.round = 6
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_hydra_fortune"), 1)
	var fortune = engine.enemy.get_battle_card(2)
	assert_eq(fortune.get_ranged_strength(), 4, "newer summons arrive with the ramp bonus")
	assert_eq(fortune.cur_hp, 4)
	assert_eq(int(fortune.monster.hp), 4)


func test_hydra_phase_events_trigger_once() -> void:
	var engine := _hydra_engine(76)
	var boss = engine.enemy.get_battle_card(0)
	engine._fire_enemy_power()
	assert_eq(boss.get_power_value("trample"), 0, "76 HP is above the first phase")
	boss.cur_hp = 75
	engine._fire_enemy_power()
	assert_eq(boss.get_power_value("trample"), 2, "75 HP grants Trample 2")
	engine._fire_enemy_power()
	assert_eq(boss.get_power_value("trample"), 2, "Trample phase fires once")
	_place(engine, "player", "tank", 0)
	boss.cur_hp = 50
	engine._fire_enemy_power()
	assert_eq(engine.own.get_battle_card(0).cur_hp, 5, "50 HP Flame Wave hits every player unit for 1")
	engine._fire_enemy_power()
	assert_eq(engine.own.get_battle_card(0).cur_hp, 5, "Flame Wave phase fires once")
	boss.cur_hp = 25
	engine._fire_enemy_power()
	assert_eq(boss.get_power_value("melee"), 7, "25 HP adds +2 Melee")
	engine._fire_enemy_power()
	assert_eq(boss.get_power_value("melee"), 7, "Melee phase fires once")
	var jump := _hydra_engine(80)
	var jump_boss = jump.enemy.get_battle_card(0)
	_place(jump, "player", "tank", 0)
	jump_boss.cur_hp = 10
	jump._fire_enemy_power()
	assert_eq(jump_boss.get_power_value("trample"), 2, "skipping phases still grants Trample 2")
	assert_eq(jump.own.get_battle_card(0).cur_hp, 5, "skipping phases still fires Flame Wave once")
	assert_eq(jump_boss.get_power_value("melee"), 7, "skipping phases still adds Melee 2")


func test_hydra_boss_death_wins_despite_heads_and_timeout_is_loss() -> void:
	var engine := _hydra_engine(100)
	engine.round = 2
	engine._fire_enemy_power()
	engine.round = 3
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_hydra_war"), 1)
	assert_eq(engine._count_tokens(engine.enemy, "tok_hydra_nature"), 1)
	var boss = engine.enemy.get_battle_card(0)
	var events: Array = []
	engine._damage_slot(boss, 100, events, null, "others")
	engine.take_commands()
	assert_eq(engine.hydra_hp_remaining(), 0)
	assert_eq(engine.hydra_damage_dealt(), 100)
	assert_true(engine.check_game_over())
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, engine.own.user_id, "killing the boss wins even with heads alive")
	assert_eq(engine.end_reason, BattleEngine.END_HYDRA_SLAIN)
	assert_eq(str(_battle_over_data(engine).get("reason", "")), BattleEngine.END_HYDRA_SLAIN)
	assert_gt(engine.enemy.get_monster_total(), 0, "heads still live, but the boss is dead")
	var timed := _hydra_engine(60)
	timed.round = BattleEngine.MAX_ROUNDS
	assert_gte(timed.own.get_monster_total(), timed.enemy.get_monster_total())
	assert_eq(timed.handle_attack(), "")
	assert_true(timed.is_over)
	assert_eq(timed.win_user_id, "enemy", "Hydra timeout is a loss even when the player has more monsters")
	assert_eq(timed.end_reason, BattleEngine.END_TIMEOUT)
	assert_eq(timed.hydra_hp_remaining(), 60)


func test_muster_power_summons_a_whelp_on_round_three() -> void:
	var engine := _engine({"id": "muster", "name": "Muster"})
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "brute2", 0)
	engine.round = 3
	assert_eq(engine.take_commands().size(), 0)
	assert_eq(engine.handle_attack(), "")
	var saw_sync := false
	var whelp_present := false
	var whelp_slot = null
	for command in engine.take_commands():
		if str(command.cmd) == "cmd_battle_sync":
			saw_sync = true
	for pos in range(3):
		var slot = engine.enemy.get_battle_card(pos)
		if slot != null and str(slot.monster.id) == "tok_whelp":
			whelp_present = true
			whelp_slot = slot
	assert_true(saw_sync, "muster should push a board sync")
	assert_true(whelp_present, "muster should summon a Beast Whelp token")
	assert_true(whelp_slot != null and whelp_slot.has_power("reach"), "Beast Whelp has Reach")
	if whelp_slot != null:
		assert_eq(whelp_slot.get_melee_strength(), 2, "Beast Whelp has Melee 2")


func test_muster_whelp_attacks_from_the_back_slot_on_arrival() -> void:
	var engine := _engine({"id": "muster", "name": "Muster"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)  # hp 6
	_place(engine, "enemy", "brute2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.round = 3
	var hp_before: int = engine.own.get_battle_card(0).cur_hp
	assert_eq(engine.handle_attack(), "")
	var whelp_slot = engine.enemy.get_battle_card(1)
	assert_not_null(whelp_slot, "the Whelp enters the back slot")
	if whelp_slot != null:
		assert_eq(str(whelp_slot.monster.id), "tok_whelp")
		assert_true(whelp_slot.has_power("reach"), "Reach lets the back-slot Whelp attack")
	assert_eq(hp_before - engine.own.get_battle_card(0).cur_hp, 2, "the new Whelp hits the front unit on its arrival round")


func test_muster_summons_on_rounds_three_and_four_only() -> void:
	var engine := _engine({"id": "muster"})
	engine.round = 3
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_whelp"), 1, "Muster summons on round 3")
	engine.round = 4
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_whelp"), 2, "Muster summons a second Whelp on round 4")
	engine.round = 5
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_whelp"), 2, "Muster stops after round 4")


func test_muster_rallies_when_the_enemy_board_is_full() -> void:
	var engine := _engine({"id": "muster"})
	_neutralize_enemy_turn(engine)
	_place(engine, "enemy", "brute2", 0)  # melee 3
	_place(engine, "enemy", "tank2", 1)  # melee 1
	_place(engine, "enemy", "spiker", 2)  # melee 1
	engine.round = 3
	engine.take_commands()
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_whelp"), 0, "a full board has no room for a Whelp")
	assert_eq(engine.enemy.get_battle_card(0).get_melee_strength(), 4, "the front unit gains +1 attack")
	assert_eq(engine.enemy.get_battle_card(1).get_melee_strength(), 2, "the second unit gains +1 attack")
	assert_eq(engine.enemy.get_battle_card(2).get_melee_strength(), 2, "the third unit gains +1 attack")
	var saw_sync := false
	for command in engine.take_commands():
		if str(command.cmd) == "cmd_battle_sync":
			saw_sync = true
	assert_true(saw_sync, "the rally pushes a board sync")
	engine.round = 4
	engine._fire_enemy_power()
	assert_eq(engine.enemy.get_battle_card(0).get_melee_strength(), 5, "round 4 rallies the full board again")
	engine.round = 5
	engine.take_commands()
	engine._fire_enemy_power()
	assert_eq(engine.enemy.get_battle_card(0).get_melee_strength(), 5, "Muster stops rallying after round 4")
	var late_sync := false
	for command in engine.take_commands():
		if str(command.cmd) == "cmd_battle_sync":
			late_sync = true
	assert_false(late_sync, "round 5 pushes no board sync")


func test_flamewave_scorches_the_player_board_on_round_three() -> void:
	var engine := _engine({"id": "flamewave"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)  # hp 6
	_place(engine, "player", "brute", 1)  # hp 4
	_place(engine, "enemy", "brute2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.round = 3
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.own.get_battle_card(0).cur_hp, 5)  # 6 - 1
	if engine.own.get_battle_card(1) != null:
		assert_eq(engine.own.get_battle_card(1).cur_hp, 3)  # 4 - 1


func test_flamewave_damages_armor_first_and_bypasses_shield() -> void:
	var engine := _engine({"id": "flamewave"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)  # hp 6
	_place(engine, "player", "warden", 1)  # hp 4, shield 1
	var armored = engine.own.get_battle_card(0)
	armored.set_item(engine.cards["coat"].duplicate(true))  # armor durability 2
	var shielded = engine.own.get_battle_card(1)
	engine.round = 3
	engine._fire_enemy_power()
	assert_eq(armored.cur_ad, 1, "flamewave hits armor first")
	assert_eq(armored.cur_hp, 6, "armor absorbs the wave before HP")
	assert_eq(shielded.cur_hp, 3, "shield does not reduce flamewave")
	engine.round = 6
	engine._fire_enemy_power()
	assert_eq(armored.cur_ad, 0, "second wave breaks the armor")
	assert_null(armored.item, "broken armor is removed")
	assert_eq(armored.cur_hp, 6, "no HP damage on the wave that breaks armor")
	assert_eq(shielded.cur_hp, 2)
	engine.round = 9
	engine._fire_enemy_power()
	assert_eq(armored.cur_hp, 5, "next wave reaches HP after armor is gone")
	assert_eq(shielded.cur_hp, 1)


func test_plunder_steals_a_crystal_each_enemy_turn() -> void:
	var engine := _engine({"id": "plunder"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "brute2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.own.cur_crystal = 4
	engine.round = 2
	assert_eq(engine.handle_attack(), "")
	# 4 - 1 stolen + 3 round income = 6; the enemy keeps the stolen crystal.
	assert_eq(engine.own.cur_crystal, 6)
	assert_eq(engine.enemy.cur_crystal, 7)


func test_overgrowth_summons_saplings_from_round_five() -> void:
	# Needs the enemy still "fed" (deck or hand cards), so the enemy keeps
	# its reserves here — only the player's side is prepared.
	var engine := _engine({"id": "overgrowth"})
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "brute2", 0)
	engine.round = 5
	assert_eq(engine.handle_attack(), "")
	var saplings := 0
	for pos in range(3):
		var slot = engine.enemy.get_battle_card(pos)
		if slot != null and str(slot.monster.id) == "tok_sapling":
			saplings += 1
	assert_true(saplings >= 1, "overgrowth should summon saplings while still fed")


func test_overgrowth_grows_at_most_two_saplings_per_battle() -> void:
	var engine := _engine({"id": "overgrowth"})
	_place(engine, "enemy", "brute2", 0)
	engine.round = 5
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_sapling"), 2, "overgrowth grows at most two Saplings")
	engine.enemy.battle_slot[1] = null
	engine.enemy.battle_slot[2] = null
	engine.enemy.compact_slots()
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_sapling"), 0, "overgrowth cannot replace dead Saplings")


func test_bloodlust_buffs_the_enemy_board_once() -> void:
	var engine := _engine({"id": "bloodlust"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "brute2", 0)  # melee 3
	engine.round = 4
	assert_eq(engine.handle_attack(), "")
	var brute = engine.enemy.get_battle_card(0)
	if brute != null:
		assert_eq(brute.get_melee_strength(), 4, "bloodlust +1 should stick to the board")


func test_bloodlust_waits_for_round_four_and_triggers_once() -> void:
	var engine := _engine({"id": "bloodlust"})
	_place(engine, "enemy", "brute2", 0)
	var slot = engine.enemy.get_battle_card(0)
	engine.round = 3
	engine._fire_enemy_power()
	assert_eq(slot.get_melee_strength(), 3, "bloodlust does not trigger before round 4")
	assert_false(engine.enemy_power.has("used"))
	engine.round = 4
	engine._fire_enemy_power()
	assert_eq(slot.get_melee_strength(), 4)
	assert_true(bool(engine.enemy_power.get("used", false)))
	engine.round = 5
	engine._fire_enemy_power()
	assert_eq(slot.get_melee_strength(), 4, "bloodlust triggers only once")


func test_plunder_skips_before_round_two_and_with_empty_player_purse() -> void:
	var engine := _engine({"id": "plunder"})
	engine.own.cur_crystal = 3
	engine.enemy.cur_crystal = 2
	engine.round = 1
	engine._fire_enemy_power()
	assert_eq(engine.own.cur_crystal, 3)
	engine.round = 2
	engine.own.cur_crystal = 0
	engine._fire_enemy_power()
	assert_eq(engine.own.cur_crystal, 0)
	assert_eq(engine.enemy.cur_crystal, 2)
	engine.own.cur_crystal = 2
	engine._fire_enemy_power()
	assert_eq(engine.own.cur_crystal, 1)
	assert_eq(engine.enemy.cur_crystal, 3)
	assert_eq(_attack_events(_drain(engine), "crystal").size(), 1)


# ---------------------------------------------------------- determinism

func test_same_seed_and_actions_replay_identically() -> void:
	var run_one = BattleEngine.new(cards, setup, 1234)
	run_one.start()
	run_one.take_commands()
	var log_one := _scripted_play(run_one)

	var run_two = BattleEngine.new(cards, setup, 1234)
	run_two.start()
	run_two.take_commands()
	var log_two := _scripted_play(run_two)

	assert_eq(JSON.stringify(log_one), JSON.stringify(log_two))


# dup-ok: shared scripted play helper for battle scenario tests
func _scripted_play(engine) -> Array:
	var log: Array = []
	engine.own.cur_crystal = 6
	for index in range(4):
		var card = engine.own.get_hand_card(index)
		if card != null and str(card.type) == "monster" and int(card.cost) <= engine.own.cur_crystal:
			log.append(engine.handle_move({"src_pos": index, "is_enemy": false, "target_pos": 0}))
			break
	log.append(engine.handle_attack())
	for index in range(4):
		var card = engine.own.get_hand_card(index)
		if card != null and str(card.type) == "monster" and int(card.cost) <= engine.own.cur_crystal:
			log.append(engine.handle_move({"src_pos": index, "is_enemy": false, "target_pos": 1}))
			break
	log.append(engine.handle_attack())
	for command in engine.take_commands():
		log.append(command)
	return log


## Golden contract: seed 1234, starter content with the plunder power and a fixed
## three-turn action script pin the full command stream (types, order and payloads).
func test_seeded_battle_command_stream_matches_golden_contract() -> void:
	var golden_setup: Dictionary = setup.duplicate(true)
	golden_setup["enemy_power"] = {"id": "plunder"}
	var engine = BattleEngine.new(cards, golden_setup, 1234)
	engine.start()
	var log: Array = engine.take_commands()
	log.append_array(_golden_scripted_play(engine))
	var serialized := JSON.stringify(log)
	var command_types: Array = []
	var plunder_events := 0
	for entry in log:
		if not entry is Dictionary:
			continue
		command_types.append(str(entry.get("cmd", "")))
		if str(entry.get("cmd", "")) == "cmd_battle_attack":
			for event in entry.get("data", {}).get("event_list", []):
				if str(event.get("type", "")) == "crystal" and int(event.get("value", 0)) == -1:
					plunder_events += 1
	var expected_commands := [
		"cmd_battle_start", "cmd_battle_init", "cmd_battle_round", "cmd_battle_prepa",
		"cmd_battle_move", "cmd_battle_prepa", "cmd_battle_move", "cmd_battle_discard",
		"cmd_battle_move", "cmd_battle_phase", "cmd_battle_attack", "cmd_battle_round",
		"cmd_battle_prepa", "cmd_battle_move", "cmd_battle_phase", "cmd_battle_attack",
		"cmd_battle_prepa", "cmd_battle_attack", "cmd_battle_move", "cmd_battle_attack",
		"cmd_battle_discard", "cmd_battle_move", "cmd_battle_phase", "cmd_battle_attack",
		"cmd_battle_round", "cmd_battle_prepa", "cmd_battle_punish", "cmd_battle_prepa",
		"cmd_battle_attack", "cmd_battle_move", "cmd_battle_move", "cmd_battle_discard",
		"cmd_battle_phase", "cmd_battle_round", "cmd_battle_prepa",
	]
	assert_eq(command_types, expected_commands, "seeded command types/order contract changed")
	assert_eq(plunder_events, 2, "scripted plunder should emit its round-2 and round-3 events")
	assert_eq(
		serialized.sha256_text(),
		"fe4e6aabff651dfda1335ff7aa9827785a560ee2c722d8062a932ff5464a8b97",
		"seeded command stream payload contract changed; update this golden only for intentional changes"
	)


# dup-ok: separate fixed action script for the golden command stream contract
func _golden_scripted_play(engine) -> Array:
	var log: Array = []
	engine.own.cur_crystal = 6
	for turn in range(3):
		for index in range(4):
			var card = engine.own.get_hand_card(index)
			if card != null and str(card.type) == "monster" and int(card.cost) <= engine.own.cur_crystal:
				log.append(engine.handle_move({"src_pos": index, "is_enemy": false, "target_pos": turn}))
				break
		log.append(engine.handle_attack())
		for command in engine.take_commands():
			log.append(command)
	return log


# ------------------------------------------------------------ model unit-ish

func test_slot_power_merging_and_attack_type_priority() -> void:
	var slot = Model.Slot.new()
	slot.pos = 0
	var monster: Dictionary = Fixture.card_def("m", "M", "monster", 1, 3, [
		{"name": "melee", "value": 2}, {"name": "magic", "value": 1}
	])
	slot.monster = monster
	slot.cur_hp = 3
	slot.rebuild_powers()
	assert_eq(slot.attack_type, "magic", "magic wins the attack-type tie")
	assert_eq(slot.get_melee_strength(), 2)
	assert_eq(slot.get_magic_strength(), 1)
	slot.set_status("demoralized", 1, 1)
	assert_eq(slot.get_melee_strength(), 1)
	slot.add_attack(2)
	assert_eq(slot.get_magic_strength(), 3, "add_attack should buff the primary type")


func test_actor_totals_and_compaction() -> void:
	var actor = Model.Actor.new()
	actor.user_id = "t"
	var monster_a: Dictionary = Fixture.card_def("a", "A", "monster", 1, 3, [{"name": "melee", "value": 1}])
	var item_b: Dictionary = Fixture.card_def("b", "B", "armor", 1, 2, [])
	actor.monster_card = [monster_a.duplicate(true)]
	actor.item_card = [item_b.duplicate(true)]
	actor.set_hand_card(0, monster_a.duplicate(true))
	assert_eq(actor.get_monster_total(), 2)  # deck 1 + hand 1
	assert_eq(actor.get_item_total(), 1)
	assert_eq(actor.get_cur_monster_slot_pos(), 0)
	# Compact a hole at position 0.
	var slot_one = Model.Slot.new()
	slot_one.actor = actor
	slot_one.pos = 1
	slot_one.set_monster(monster_a.duplicate(true))
	actor.battle_slot[1] = slot_one
	actor.compact_slots()
	assert_null(actor.battle_slot[1])
	assert_eq(actor.battle_slot[0].pos, 0)
	assert_eq(actor.get_cur_monster_slot_pos(), 1)


# ------------------------------------------------- death shifting on the board

func test_consume_deaths_keep_survivors_left_filled_and_events_aligned() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "storm", 0)
	_place(engine, "enemy", "fragile", 0)
	_place(engine, "enemy", "fragile", 1)
	_place(engine, "enemy", "tank", 2)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	var survivor = engine.enemy.get_battle_card(0)
	assert_not_null(survivor)
	assert_eq(str(survivor.monster.id), "tank")
	assert_eq(survivor.pos, 0)
	assert_eq(survivor.cur_hp, 5)
	assert_null(engine.enemy.get_battle_card(1))
	assert_null(engine.enemy.get_battle_card(2))
	var dead_positions: Array = []
	var stray_targets: Array = []
	for command in _drain(engine):
		if str(command.cmd) != "cmd_battle_attack":
			continue
		for event in command.data.event_list:
			if str(event.type) == "dead":
				dead_positions.append(int(event.tar_pos))
			elif str(event.type) == "damage" and int(event.tar_pos) != 0:
				stray_targets.append(int(event.tar_pos))
	assert_eq(dead_positions, [0, 0], "dead events target the compacted front slot")
	assert_eq(stray_targets, [], "every later event targets the shifted front slot")


func test_flamewave_kills_every_weak_unit_when_the_front_dies() -> void:
	var engine := _engine({"id": "flamewave"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "fragile", 0)
	_place(engine, "player", "fragile", 1)
	_place(engine, "player", "fragile", 2)
	_place(engine, "enemy", "brute2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.round = 3
	assert_eq(engine.handle_attack(), "")
	for pos in range(3):
		assert_null(engine.own.get_battle_card(pos), "flamewave must hit slot %d" % pos)
	assert_eq(engine.own.dead_num, 3)


func test_flamewave_enrages_once_below_half_strength() -> void:
	var engine := _below_half_engine("flamewave", "brute2")
	var before: int = engine.enemy.get_battle_card(0).get_melee_strength()
	engine.round = 1
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.enemy.get_battle_card(0).get_melee_strength(), before + 1, "flamewave enrages below half strength")
	engine.round = 4
	engine._fire_enemy_power()
	assert_eq(engine.enemy.get_battle_card(0).get_melee_strength(), before + 1, "enrage triggers only once")


func test_below_half_threshold_uses_initial_enemy_deck_count() -> void:
	var engine := _engine({"id": "flamewave"})
	assert_eq(int(engine.enemy_power.get("start_total", 0)), 4)
	_neutralize_enemy_turn(engine)
	_place(engine, "enemy", "tank2", 0)
	_place(engine, "enemy", "brute2", 1)
	assert_false(engine._enemy_below_half(), "two of four is exactly half, not below half")
	engine.enemy.battle_slot[1] = null
	assert_true(engine._enemy_below_half(), "one of four is below half")


func test_enemy_power_flags_do_not_leak_between_battles() -> void:
	var shared_power := {"id": "flamewave"}
	var first := BattleEngine.new(_mini_cards(), _mini_setup(shared_power), 7)
	first.start()
	first.take_commands()
	first.enemy_power["enraged"] = true
	first.enemy_power["start_total"] = 99
	var second := BattleEngine.new(_mini_cards(), _mini_setup(shared_power), 7)
	second.start()
	second.take_commands()
	assert_eq(int(second.enemy_power.get("start_total", 0)), 4, "baseline comes from the new enemy deck")
	assert_false(bool(second.enemy_power.get("enraged", false)), "a new battle starts with clean one-shot flags")
	assert_false(shared_power.has("enraged"), "the authored power dictionary is not mutated")
	assert_false(shared_power.has("start_total"), "runtime baseline stays out of authored data")


# ------------------------------------------------------- skipped-turn penalty

# dup-ok: scenario test repeats standard battle setup and scripted play
func test_skipping_with_empty_board_sacrifices_top_monster_from_deck() -> void:
	var engine := _engine()
	assert_null(engine.own.get_battle_card(0))
	var top = engine.own.monster_card[0]
	var deck_before: int = engine.own.monster_card.size()
	var total_before: int = engine.own.get_monster_total()
	engine.own.cur_crystal = 0
	assert_eq(engine.handle_attack(), "")
	var punish: Dictionary = {}
	for command in _drain(engine):
		if str(command.cmd) == "cmd_battle_punish":
			punish = command.data
	assert_false(punish.is_empty(), "an empty board must trigger a deck punishment")
	assert_eq(str(punish.get("from", "")), "monster_deck")
	assert_eq(str(punish.card.uid), str(top.uid))
	assert_eq(str(punish.get("user_id", "")), engine.own.user_id)
	assert_eq(engine.own.monster_card.size(), deck_before - 1)
	for card in engine.own.monster_card:
		assert_ne(str(card.uid), str(top.uid), "the sacrificed card leaves the deck")
	assert_eq(engine.own.get_monster_total(), total_before - 1)
	assert_eq(engine.own.cur_crystal, 3, "no sacrifice crystal: only the +3 round income")


func test_skip_penalty_falls_back_to_item_deck_then_hand() -> void:
	var engine := _engine()
	engine.own.monster_card = []
	var item_top = engine.own.item_card[0]
	var items_before: int = engine.own.item_card.size()
	var hand_before: Array = engine.own.hand_card.duplicate()
	assert_gt(items_before, 0)
	assert_eq(engine.handle_attack(), "")
	var punish: Dictionary = {}
	for command in _drain(engine):
		if str(command.cmd) == "cmd_battle_punish":
			punish = command.data
	assert_eq(str(punish.get("from", "")), "item_deck")
	assert_eq(str(punish.card.uid), str(item_top.uid))
	assert_eq(engine.own.item_card.size(), items_before - 1)
	assert_eq(engine.own.hand_card, hand_before, "hand is untouched while the item deck has cards")
	# Next skip: both decks empty, so a hand creature is sacrificed.
	engine.own.item_card = []
	var monster_slot := -1
	for i in range(4):
		var card = engine.own.get_hand_card(i)
		if card is Dictionary and str(card.type) == "monster":
			monster_slot = i
			break
	assert_true(monster_slot >= 0, "opening hand holds monsters")
	var monster_total_before: int = engine.own.get_monster_total()
	var crystal_before: int = engine.own.cur_crystal
	assert_eq(engine.handle_attack(), "")
	punish = {}
	for command in _drain(engine):
		if str(command.cmd) == "cmd_battle_punish":
			punish = command.data
	assert_eq(str(punish.get("from", "")), "hand")
	assert_eq(int(punish.card.get("hand_pos", -1)), monster_slot)
	assert_null(engine.own.get_hand_card(monster_slot))
	assert_eq(engine.own.get_monster_total(), monster_total_before - 1)
	assert_eq(engine.own.cur_crystal, crystal_before + 3, "only round income, no sacrifice crystal")


func test_skip_penalty_taking_the_last_monster_loses_the_battle() -> void:
	var engine := _engine()
	_place(engine, "enemy", "brute2", 0)
	engine.own.monster_card = []
	engine.own.item_card = []
	for i in range(4):
		engine.own.set_hand_card(i, null)
	_give(engine, "player", "brute", 0)
	assert_eq(engine.own.get_monster_total(), 1)
	assert_eq(engine.handle_attack(), "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, "enemy")
	var punish_index := -1
	var over_index := -1
	var commands := _drain(engine)
	for i in range(commands.size()):
		if str(commands[i].cmd) == "cmd_battle_punish":
			punish_index = i
		elif str(commands[i].cmd) == "cmd_battle_over":
			over_index = i
	assert_true(punish_index >= 0, "the last card is sacrificed before defeat")
	assert_true(over_index > punish_index)
	assert_null(engine.own.get_hand_card(0))


func test_last_attacker_dying_in_combat_does_not_trigger_skip_penalty() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)  # melee 2
	engine.own.get_battle_card(0).cur_hp = 2
	_place(engine, "enemy", "spiker", 0)  # thorns 2
	_strip_attack(engine, "enemy", 0)
	var deck_before: int = engine.own.monster_card.size()
	assert_eq(engine.handle_attack(), "")
	assert_null(engine.own.get_battle_card(0), "thorns kill the attacker")
	assert_false(engine.is_over)
	assert_eq(engine.own.monster_card.size(), deck_before, "a creature that attacked is not a skipped turn")
	var punished := false
	for command in _drain(engine):
		if str(command.cmd) == "cmd_battle_punish":
			punished = true
	assert_false(punished)


func test_board_monster_prevents_skip_penalty() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "brute2", 0)
	_strip_attack(engine, "enemy", 0)
	var deck_before: int = engine.own.monster_card.size()
	assert_eq(engine.handle_attack(), "")
	assert_not_null(engine.own.get_battle_card(0))
	assert_eq(engine.own.monster_card.size(), deck_before)
	for command in _drain(engine):
		assert_ne(str(command.cmd), "cmd_battle_punish", "a creature on the board is not a skip")


func test_each_skipped_turn_costs_exactly_one_card() -> void:
	var engine := _engine()
	var pile_cards := func() -> int:
		return engine.own.monster_card.size() + engine.own.item_card.size()
	var cards_before: int = pile_cards.call()
	assert_gte(cards_before, 3)
	for _turn in range(3):
		var before: int = pile_cards.call()
		assert_eq(engine.handle_attack(), "")
		assert_false(engine.is_over)
		var punishes := 0
		for command in _drain(engine):
			if str(command.cmd) == "cmd_battle_punish":
				punishes += 1
		assert_eq(punishes, 1, "each skipped turn sacrifices exactly one card")
		assert_eq(pile_cards.call(), before - 1)
	assert_eq(pile_cards.call(), cards_before - 3)


func test_player_starting_crystal_bonus_applies_only_to_player() -> void:
	var setup_dict := _mini_setup()
	setup_dict["player_crystal_bonus"] = 2
	var engine = BattleEngine.new(_mini_cards(), setup_dict, 7)
	engine.start()
	assert_eq(engine.own.cur_crystal, 5)
	assert_eq(engine.enemy.cur_crystal, 3)
	setup_dict["player_crystal_bonus"] = -4
	var clamped = BattleEngine.new(_mini_cards(), setup_dict, 7)
	clamped.start()
	assert_eq(clamped.own.cur_crystal, 3)


# ------------------------------------------- untested engine rule coverage

func test_place_slots_rejects_unaffordable_empty_and_crystal_only_cards() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 0
	_give(engine, "player", "brute", 0)
	assert_true(engine.get_place_slots(0).own.is_empty(), "unaffordable cards have no targets")
	engine.own.cur_crystal = 9
	_give(engine, "player", "dud", 1)
	assert_true(engine.get_place_slots(1).enemy.is_empty(), "a consume card without powers has no targets")
	_give(engine, "player", "tear", 2)
	assert_true(engine.get_place_slots(2).own.is_empty(), "a lone crystal card is not a targeted spell")
	assert_true(engine.get_place_slots(2).enemy.is_empty())
	assert_true(engine.get_place_slots(3).own.is_empty(), "empty hand slots have no targets")


func test_unknown_card_type_is_not_playable() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "oddity", 0)
	assert_false(engine.can_play(0), "unknown card types have no legal place")
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}),
		"battle_deploy_hand_null"
	)


func test_sacrifice_rejects_empty_hand_and_slot() -> void:
	var engine := _engine()
	engine.own.set_hand_card(0, null)
	assert_eq(engine.handle_sacrifice({"is_hand": true, "pos": 0}), "battle_deploy_hand_null")
	assert_eq(engine.handle_sacrifice({"is_hand": false, "pos": 0}), "battle_slot_null")
	assert_true(engine.own.is_sacrifice, "failed sacrifices do not consume the once-per-prep action")


func test_consume_targeting_empty_slot_fails() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "bolt", 0)
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}),
		"battle_consume_deploy_target_fail"
	)


# dup-ok: scenario test repeats standard battle setup and scripted play
func test_trample_hits_occupied_back_slots_and_skips_empty_ones() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "stomper", 0)  # melee 2 + trample 1
	_place(engine, "enemy", "brute2", 0)
	_place(engine, "enemy", "tank2", 1)
	_strip_attack(engine, "enemy", 0)
	_strip_attack(engine, "enemy", 1)
	assert_eq(engine.handle_attack(), "")
	var commands := _drain(engine)
	var trample_events := _anim_events(commands, "trample")
	assert_eq(trample_events.size(), 1)
	assert_eq(int(trample_events[0].tar_pos), 1)
	assert_eq(int(trample_events[0].value), 1)
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 2, "melee 2 hits the front unit")
	assert_eq(engine.enemy.get_battle_card(1).cur_hp, 4, "trample 1 hits the occupied back slot")
	assert_null(engine.enemy.get_battle_card(2), "empty back slots stay empty")


func test_ranged_attack_whiffs_without_a_target() -> void:
	var engine := _engine()
	engine.round = 2
	_place(engine, "player", "archer", 1)
	engine.take_commands()
	engine._run_attack_phase(engine.own)
	assert_true(_attack_events(_drain(engine), "anim").is_empty())
	assert_false(engine.is_over)


func test_stealth_back_row_redirects_ranged_fire_to_the_front() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "archer", 1)
	_place(engine, "enemy", "brute2", 0)
	_place(engine, "enemy", "shade", 2)  # stealth in the diagonal back slot
	_strip_attack(engine, "enemy", 0)
	_strip_attack(engine, "enemy", 2)
	assert_eq(engine.handle_attack(), "")
	var ranged_events := _anim_events(_drain(engine), "ranged")
	assert_eq(ranged_events.size(), 1)
	assert_eq(int(ranged_events[0].tar_pos), 0, "ranged fire redirects from stealth to the front unit")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 2)
	assert_eq(engine.enemy.get_battle_card(2).cur_hp, 2, "the stealthed unit is not hit")


func test_disarm_on_hit_strips_armor() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "cutpurse", 0)  # melee 2 + disarm
	_place(engine, "enemy", "tank2", 0)
	var target = engine.enemy.get_battle_card(0)
	var plate: Dictionary = engine._make_card_instance(engine.cards["plate"], "enemy_plate", "enemy")
	engine._equip_item(target, plate)
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	assert_eq(target.cur_hp, 5, "the armor absorbs the melee hit before disarm triggers")
	assert_eq(target.cur_ad, 0)
	assert_null(target.item)
	var destroy_events := _attack_events(_drain(engine), "destroy")
	assert_eq(destroy_events.size(), 1)


# dup-ok: focused scenario test repeats shared setup
func test_disarm_on_hit_strips_zero_durability_item() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "cutpurse", 0)  # melee 2 + disarm
	_place(engine, "enemy", "tank2", 0)
	var target = engine.enemy.get_battle_card(0)
	var decay_armor: Dictionary = engine._make_card_instance(engine.cards["decay_armor"], "enemy_decay", "enemy")
	engine._equip_item(target, decay_armor)
	_strip_attack(engine, "enemy", 0)
	assert_eq(target.cur_ad, 0)
	assert_eq(engine.handle_attack(), "")
	assert_eq(target.cur_hp, 5, "Shield 2 blocks the whole melee 2 hit")
	assert_null(target.item, "on-hit disarm removes zero-durability equipment")
	assert_eq(target.item_decay, 0)
	var destroy_events := _attack_events(_drain(engine), "destroy")
	assert_eq(destroy_events.size(), 1)


func test_antimagic_aura_reduces_enemy_magic_strength() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "wizard3", 0)  # magic 3
	_place(engine, "enemy", "nullifier", 0)  # antimagic 2
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var wizard = engine.own.get_battle_card(0)
	assert_true(wizard.is_status(Model.ST_ANTIMAGICD))
	assert_eq(wizard.get_magic_strength(), 1, "magic 3 is reduced by antimagic 2")
	var nullifier = engine.enemy.get_battle_card(0)
	assert_not_null(nullifier)
	assert_eq(nullifier.cur_hp, 2, "only 1 magic damage lands")


func test_charge_buffs_the_first_attack_once() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "charger", 0)  # melee 2 + charge 2
	_place(engine, "enemy", "tank", 0)  # hp 6
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var charger = engine.own.get_battle_card(0)
	assert_true(charger.used_charge)
	assert_eq(charger.get_melee_strength(), 2, "Charged expires after the attack")
	var tank = engine.enemy.get_battle_card(0)
	assert_not_null(tank)
	assert_eq(tank.cur_hp, 2, "melee 2 + charge 2 leaves 2 HP")
	engine._prepare_attack_auras(engine.own)
	assert_false(charger.is_status(Model.ST_CHARGED), "charge does not trigger twice")
	assert_eq(charger.get_melee_strength(), 2)


# dup-ok: focused scenario test repeats shared setup
func test_charge_buffs_ranged_first_attack_once() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "ranged_charger", 1)  # ranged 2 + charge 2
	_place(engine, "enemy", "tank", 0)  # hp 6
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var charger = engine.own.get_battle_card(1)
	assert_true(charger.used_charge)
	assert_eq(charger.get_ranged_strength(), 2, "Charged expires after the attack")
	var tank = engine.enemy.get_battle_card(0)
	assert_not_null(tank)
	assert_eq(tank.cur_hp, 2, "ranged 2 + charge 2 leaves 2 HP")
	engine._prepare_attack_auras(engine.own)
	assert_false(charger.is_status(Model.ST_CHARGED), "charge does not trigger twice")
	assert_eq(charger.get_ranged_strength(), 2)


# dup-ok: scenario test repeats standard battle setup and scripted play
func test_cautious_blocks_thorns_for_the_round() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)  # melee 2, hp 4
	_place(engine, "enemy", "cautious_spiker", 0)  # thorns 2 + cautious, hp 3
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var brute = engine.own.get_battle_card(0)
	var spiker = engine.enemy.get_battle_card(0)
	assert_true(spiker.is_status(Model.ST_CAUTIOUS))
	assert_eq(spiker.cur_hp, 1)
	assert_eq(brute.cur_hp, 4, "Cautious suppresses Thorns")


func test_warding_reduces_strong_hits_by_one() -> void:
	var engine := _engine({"id": "warding"})
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute2", 0)  # melee 3
	_place(engine, "enemy", "tank2", 0)  # hp 5
	_strip_attack(engine, "enemy", 0)
	assert_eq(engine.handle_attack(), "")
	var tank = engine.enemy.get_battle_card(0)
	assert_not_null(tank)
	assert_eq(tank.cur_hp, 3, "Warding turns 3 damage into 2")


func test_max_rounds_tiebreak_awards_enemy_when_enemy_has_more_monsters() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "brute2", 0)
	_place(engine, "enemy", "tank2", 1)
	engine.round = 50
	assert_eq(engine.handle_attack(), "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, "enemy")
	assert_eq(engine.end_reason, BattleEngine.END_TIMEOUT)
	assert_eq(str(_battle_over_data(engine).get("reason", "")), BattleEngine.END_TIMEOUT)


func test_finished_battle_rejects_further_actions() -> void:
	var engine := _engine()
	assert_eq(engine.handle_surrender(), "")
	assert_true(engine.check_game_over(), "game over check stays true after the battle ends")
	assert_eq(
		engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}),
		"battle_is_null"
	)
	assert_eq(engine.handle_sacrifice({"is_hand": true, "pos": 0}), "battle_is_null")
	assert_eq(engine.handle_attack(), "battle_is_null")
	assert_eq(engine.handle_surrender(), "battle_is_null")


func test_summon_token_fails_for_unknown_token_and_full_board() -> void:
	var engine := _engine()
	assert_false(engine._summon_token(engine.enemy, "missing"))
	_place(engine, "enemy", "brute2", 0)
	_place(engine, "enemy", "tank2", 1)
	_place(engine, "enemy", "fragile", 2)
	assert_false(engine._summon_token(engine.enemy, "whelp"))


func test_non_dictionary_deck_is_treated_as_empty() -> void:
	var engine := BattleEngine.new(
		_mini_cards(), {"player_deck": "bad", "enemy_deck": []}, 7
	)
	assert_eq(engine.own.monster_card.size(), 0)
	assert_eq(engine.enemy.monster_card.size(), 0)
	assert_true(engine.check_game_over())
	assert_eq(engine.win_user_id, "enemy")


# dup-ok: scenario test repeats standard battle setup and scripted play
func test_punish_empty_board_falls_back_to_non_monster_hand_card() -> void:
	var engine := _engine()
	engine.own.monster_card = []
	engine.own.item_card = []
	for index in range(4):
		engine.own.set_hand_card(index, null)
	_give(engine, "player", "bolt", 2)
	engine._punish_empty_board()
	var punish: Dictionary = {}
	for command in _drain(engine):
		if str(command.cmd) == "cmd_battle_punish":
			punish = command.data
	assert_eq(str(punish.get("from", "")), "hand")
	assert_eq(int(punish.card.get("hand_pos", -1)), 2)
	assert_null(engine.own.get_hand_card(2))
	assert_true(engine.is_over)


func test_ai_values_control_and_support_spells() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "brute", 1)
	engine.own.get_battle_card(0).cur_hp = 1
	engine.own.get_battle_card(1).cur_hp = 2
	_place(engine, "enemy", "wizard3", 0)
	_place(engine, "enemy", "tank2", 1)
	var wizard = engine.enemy.get_battle_card(0)
	var tank = engine.enemy.get_battle_card(1)
	var ai := BattleAI.new(engine)
	assert_almost_eq(ai._ai_spell_value(_spell_card("heal_all", 2), engine.own.get_battle_card(0)), 5.6, 0.001)
	assert_almost_eq(ai._ai_spell_value(_spell_card("unsummon", 1), wizard), 7.0, 0.001)
	engine._equip_item(tank, engine._make_card_instance(engine.cards["plate"], "tank_plate", "enemy"))
	assert_almost_eq(ai._ai_spell_value(_spell_card("destroy", 1), tank), 4.8, 0.001)
	assert_almost_eq(ai._ai_spell_value(_spell_card("disarm", 1), tank), 4.8, 0.001)
	tank.set_item(engine._make_card_instance(engine.cards["decay_armor"], "tank_decay", "enemy"))
	assert_almost_eq(ai._ai_spell_value(_spell_card("destroy", 1), tank), 1.2, 0.001, "zero-durability items still have strip value")
	assert_almost_eq(ai._ai_spell_value(_spell_card("disarm", 1), tank), 1.2, 0.001)
	tank.clean_item()
	assert_almost_eq(ai._ai_spell_value(_spell_card("silence", 1), wizard), 4.0, 0.001)
	assert_almost_eq(ai._ai_spell_value(_spell_card("boost", 2), tank), 1.8, 0.001)
	var mixed := {"power_list": [null, {"name": "heal", "value": 2}]}
	assert_true(ai._ai_spell_target_allowed(mixed, "own"))
	assert_false(ai._ai_spell_target_allowed(mixed, "enemy"))
	assert_almost_eq(ai._ai_spell_value(mixed, engine.own.get_battle_card(0)), 2.8, 0.001)


# dup-ok: scenario test repeats standard battle setup and scripted play
func test_handle_attack_finishes_when_opponent_has_no_monsters_left() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	for index in range(4):
		engine.enemy.set_hand_card(index, null)
	assert_eq(engine.handle_attack(), "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, engine.own.user_id)


func test_engine_collaborators_are_fresh_refcounted_helpers() -> void:
	var engine := _engine()
	var combat = engine._combat()
	var deployment = engine._deployment()
	var encounter = engine._encounter()
	var status = engine._status()
	assert_true(combat is RefCounted)
	assert_true(deployment is RefCounted)
	assert_true(encounter is RefCounted)
	assert_true(status is RefCounted)
	assert_ne(combat, engine._combat(), "the engine must not cache the combat resolver")
	assert_ne(deployment, engine._deployment(), "the engine must not cache the deployment system")
	assert_ne(encounter, engine._encounter(), "the engine must not cache the encounter system")
	assert_ne(status, engine._status(), "the engine must not cache the status system")


func test_warding_hook_only_reduces_strong_enemy_hits() -> void:
	var engine := _engine({"id": "warding"})
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "tank2", 0)
	var attacker = engine.own.get_battle_card(0)
	var defender = engine.enemy.get_battle_card(0)
	var encounter = engine._encounter()
	assert_eq(encounter.reduce_incoming_damage(defender, attacker, "melee", 3), 2)
	assert_eq(encounter.reduce_incoming_damage(defender, attacker, "melee", 2), 2)
	assert_eq(encounter.reduce_incoming_damage(defender, attacker, "ranged", 4), 3)
	assert_eq(encounter.reduce_incoming_damage(attacker, defender, "melee", 3), 3, "player units are not warded")
	assert_eq(encounter.reduce_incoming_damage(defender, null, "melee", 3), 3, "spell damage has no attacker")
	assert_eq(encounter.reduce_incoming_damage(defender, attacker, "others", 3), 3, "only physical and magic hits are reduced")

func test_enemy_hp_bonus_and_crystal_penalty_apply_only_to_enemy_side() -> void:
	var setup_dict := _mini_setup()
	setup_dict["enemy_deck"] = {"monsters": ["brute", "tank"], "items": []}
	setup_dict["enemy_hp_bonus"] = 2
	setup_dict["player_crystal_bonus"] = 1
	setup_dict["player_crystal_penalty"] = 2
	var engine = BattleEngine.new(_mini_cards(), setup_dict, 7)
	engine.start()
	assert_eq(engine.own.cur_crystal, 2, "bonus 1 minus penalty 2 leaves base 3 at 2")
	assert_eq(engine.enemy.cur_crystal, 3, "enemy crystals never get help or tier penalties")
	var enemy_cards: Array = []
	for card in engine.enemy.monster_card + engine.enemy.hand_card:
		if card is Dictionary:
			enemy_cards.append(card)
	assert_eq(enemy_cards.size(), 2)
	for card in enemy_cards:
		var base_hp := 4 if str(card.id) == "brute" else 6
		assert_eq(int(card.hp), base_hp + 2, "enemy monsters gain the tier HP bonus")
	var player_brute: Dictionary = {}
	for card in engine.own.monster_card + engine.own.hand_card:
		if card is Dictionary and str(card.id) == "brute":
			player_brute = card
	assert_eq(int(player_brute.get("hp", 0)), 4, "player monsters never gain the enemy HP bonus")


func test_round_shift_moves_each_active_power_trigger_one_round_earlier() -> void:
	# muster: rounds 3-4 normally, 2-3 with shift 1.
	var muster := _engine({"id": "muster", "round_shift": 1})
	muster.round = 2
	muster._fire_enemy_power()
	assert_eq(muster._count_tokens(muster.enemy, "tok_whelp"), 1, "shifted muster starts on round 2")
	# plunder: round 2 normally, 1 with shift 1.
	var plunder := _engine({"id": "plunder", "round_shift": 1})
	plunder.own.cur_crystal = 2
	plunder.enemy.cur_crystal = 0
	plunder.round = 1
	plunder._fire_enemy_power()
	assert_eq(plunder.own.cur_crystal, 1, "shifted plunder steals on round 1")
	assert_eq(plunder.enemy.cur_crystal, 1)
	# bloodlust: round 4 normally, 3 with shift 1.
	var bloodlust := _engine({"id": "bloodlust", "round_shift": 1})
	_place(bloodlust, "enemy", "brute2", 0)
	bloodlust.round = 3
	bloodlust._fire_enemy_power()
	assert_eq(bloodlust.enemy.get_battle_card(0).get_melee_strength(), 4, "shifted bloodlust triggers on round 3")
	# overgrowth: double Saplings from round 5 normally, 4 with shift 1.
	var overgrowth := _engine({"id": "overgrowth", "round_shift": 1})
	overgrowth.round = 4
	overgrowth._fire_enemy_power()
	assert_eq(overgrowth._count_tokens(overgrowth.enemy, "tok_sapling"), 2, "shifted overgrowth doubles on round 4")
	# flamewave: round 3 normally, 2 with shift 1.
	var flamewave := _engine({"id": "flamewave", "round_shift": 1})
	_place(flamewave, "player", "tank", 0)
	flamewave.round = 2
	flamewave._fire_enemy_power()
	assert_eq(flamewave.own.get_battle_card(0).cur_hp, 5, "shifted flamewave burns on round 2")
func test_dual_faction_battle_card_instance_keeps_lore_only_when_present() -> void:
	var engine := BattleEngine.new(_mini_cards(), _mini_setup(), 7)
	var dual := Fixture.card_def("dual_lore", "Lore Bridge", "monster", 5, 5, [{"name": "reach", "value": 1}], 2)
	dual["kind_list"] = ["war", "nature"]
	dual["lore"] = "A shared oath binds two banners."
	var with_lore: Dictionary = engine._make_card_instance(dual, "dual_1", "player")
	assert_eq(str(with_lore.get("lore", "")), "A shared oath binds two banners.")
	var plain: Dictionary = engine._make_card_instance(engine.cards["brute"], "plain_1", "player")
	assert_false(plain.has("lore"), "plain cards keep the golden payload shape")


# --------------------------------------------------- War formation package

func test_fear_swaps_front_with_lowest_hp_back_unit_once_per_battle() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "fear_knight", 0)  # melee 2, hp 5, fear
	_place(engine, "enemy", "tank", 0)  # hp 6 survives 2
	_place(engine, "enemy", "brute", 1)  # hp 4
	_place(engine, "enemy", "tank2", 2)  # hp 5
	engine._run_attack_phase(engine.own)
	var commands := _drain(engine)
	var swaps := _attack_events(commands, "swap")
	assert_eq(swaps.size(), 1, "Fear swaps once on the first surviving hit")
	assert_eq(str(swaps[0].tar_user_id), "enemy")
	assert_eq(int(swaps[0].src_pos), 0)
	assert_eq(int(swaps[0].tar_pos), 1, "the lowest-current-HP back unit moves to the front")
	assert_eq(str(engine.enemy.get_battle_card(0).monster.id), "brute")
	assert_eq(str(engine.enemy.get_battle_card(1).monster.id), "tank")
	assert_eq(engine.enemy.get_battle_card(1).cur_hp, 4)
	assert_eq(engine.enemy.get_battle_card(2).cur_hp, 5)
	var knight = engine.own.get_battle_card(0)
	assert_true(knight.used_fear)
	engine._run_attack_phase(engine.own)
	var next_commands := _drain(engine)
	assert_true(_attack_events(next_commands, "swap").is_empty(), "Fear is once per battle per unit")
	assert_eq(str(engine.enemy.get_battle_card(0).monster.id), "brute")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 2)


func test_fear_tie_uses_earliest_back_slot_and_lethal_hit_does_not_use_it() -> void:
	var tie_engine := _engine()
	_neutralize_enemy_turn(tie_engine)
	_place(tie_engine, "player", "fear_knight", 0)
	_place(tie_engine, "enemy", "tank", 0)
	_place(tie_engine, "enemy", "brute", 1)
	_place(tie_engine, "enemy", "tank2", 2)
	tie_engine.enemy.get_battle_card(1).cur_hp = 3
	tie_engine.enemy.get_battle_card(2).cur_hp = 3
	tie_engine._run_attack_phase(tie_engine.own)
	var swaps := _attack_events(_drain(tie_engine), "swap")
	assert_eq(swaps.size(), 1)
	assert_eq(int(swaps[0].tar_pos), 1, "equal HP ties go to the earlier back slot")
	assert_eq(str(tie_engine.enemy.get_battle_card(0).monster.id), "brute")
	var kill_engine := _engine()
	_neutralize_enemy_turn(kill_engine)
	_place(kill_engine, "player", "fear_knight", 0)
	_place(kill_engine, "enemy", "banner", 0)  # hp 2 dies to melee 2
	_place(kill_engine, "enemy", "brute", 1)
	kill_engine._run_attack_phase(kill_engine.own)
	assert_true(_attack_events(_drain(kill_engine), "swap").is_empty(), "a lethal hit does not trigger Fear")
	assert_false(kill_engine.own.get_battle_card(0).used_fear)


func test_fear_stays_ready_without_a_back_row() -> void:
	var engine := _duel_engine("fear_knight", "tank")
	engine._run_attack_phase(engine.own)
	assert_true(_attack_events(_drain(engine), "swap").is_empty(), "no back-row unit means no swap")
	var knight = engine.own.get_battle_card(0)
	assert_false(knight.used_fear, "Fear stays ready when no swap was possible")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 4)
	_place(engine, "enemy", "brute", 1)
	engine._run_attack_phase(engine.own)
	assert_eq(_attack_events(_drain(engine), "swap").size(), 1)
	assert_true(knight.used_fear)


func test_onslaught_attacks_again_after_a_melee_kill_once_per_round() -> void:
	var engine := _engine()
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "onslaught_brute", 0)  # melee 2, hp 5
	_place(engine, "enemy", "banner", 0)  # hp 2 dies
	_place(engine, "enemy", "banner", 1)  # hp 2 dies to the second strike
	_place(engine, "enemy", "brute", 2)  # hp 4 untouched
	engine._run_attack_phase(engine.own)
	var commands := _drain(engine)
	assert_eq(_anim_events(commands, "melee").size(), 2, "kill triggers exactly one extra Melee attack")
	assert_eq(str(engine.enemy.get_battle_card(0).monster.id), "brute")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 4, "Onslaught does not chain a third attack")
	var attacker = engine.own.get_battle_card(0)
	assert_true(attacker.used_onslaught)
	engine._prepare_attack_auras(engine.own)
	assert_false(attacker.used_onslaught, "Onslaught refreshes for the next round")


func test_onslaught_does_not_trigger_when_the_target_survives() -> void:
	var engine := _engine()
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "onslaught_brute", 0)
	_place(engine, "enemy", "tank", 0)  # hp 6 survives 2
	_place(engine, "enemy", "brute", 1)
	engine._run_attack_phase(engine.own)
	var commands := _drain(engine)
	assert_eq(_anim_events(commands, "melee").size(), 1)
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 4)
	assert_eq(engine.enemy.get_battle_card(1).cur_hp, 4, "the back unit is not hit")
	assert_false(engine.own.get_battle_card(0).used_onslaught)


func test_spoils_deals_damage_to_enemy_front_when_sacrificing() -> void:
	var engine := _engine()
	_place(engine, "player", "spoils_guard", 0)
	_place(engine, "enemy", "warden", 0)  # hp 4, shield 1
	engine.own.cur_crystal = 1
	_give(engine, "player", "brute", 1)
	var error_code: String = engine.handle_sacrifice({"is_hand": true, "pos": 1})
	assert_eq(error_code, "")
	var commands := _drain(engine)
	assert_eq(str(commands[0].cmd), "cmd_battle_discard")
	var spoils_anims := _anim_events(commands, "spoils")
	assert_eq(spoils_anims.size(), 1)
	assert_eq(int(spoils_anims[0].value), 1)
	var damage_events := _attack_events(commands, "damage")
	assert_eq(damage_events.size(), 1)
	assert_eq(int(damage_events[0].value), 1)
	var warden = engine.enemy.get_battle_card(0)
	assert_not_null(warden)
	assert_eq(warden.cur_hp, 3, "Spoils damage ignores Shield")


func test_spoils_board_sacrifice_and_carrier_sacrifice() -> void:
	var engine := _engine()
	_place(engine, "player", "spoils_guard", 0)
	_place(engine, "player", "brute", 1)
	_place(engine, "enemy", "tank", 0)  # hp 6
	assert_eq(engine.handle_sacrifice({"is_hand": false, "pos": 1}), "")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 5, "sacrificing another board unit triggers Spoils")
	assert_eq(_anim_events(_drain(engine), "spoils").size(), 1)
	var carrier_engine := _engine()
	_place(carrier_engine, "player", "spoils_guard", 0)
	_place(carrier_engine, "player", "brute", 1)
	_place(carrier_engine, "enemy", "tank", 0)
	assert_eq(carrier_engine.handle_sacrifice({"is_hand": false, "pos": 0}), "")
	assert_eq(carrier_engine.enemy.get_battle_card(0).cur_hp, 6, "a sacrificed carrier does not trigger itself")
	assert_true(_anim_events(_drain(carrier_engine), "spoils").is_empty())


func test_spoils_armor_grants_spoils_while_equipped() -> void:
	var engine := _duel_engine("brute", "tank")
	engine.own.cur_crystal = 9
	_give(engine, "player", "spoils_armor", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	_give(engine, "player", "brute", 1)
	assert_eq(engine.handle_sacrifice({"is_hand": true, "pos": 1}), "")
	var commands := _drain(engine)
	assert_eq(_anim_events(commands, "spoils").size(), 1)
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 5)


func test_fear_does_not_trigger_when_attacker_dies_to_counter() -> void:
	var engine := _engine()
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "fear_knight", 0)
	var knight = engine.own.get_battle_card(0)
	knight.cur_hp = 1
	_place(engine, "enemy", "brawler", 0)  # counter kills the 1 HP attacker
	_place(engine, "enemy", "brute", 1)
	engine._run_attack_phase(engine.own)
	var commands := _drain(engine)
	assert_true(_attack_events(commands, "swap").is_empty(), "a dead attacker cannot trigger Fear")
	assert_eq(str(engine.enemy.get_battle_card(0).monster.id), "brawler")
	assert_eq(str(engine.enemy.get_battle_card(1).monster.id), "brute")
	assert_true(knight.is_dead())
	assert_false(knight.used_fear)


func test_spoils_stacks_and_ignores_armor() -> void:
	var engine := _duel_engine("spoils_guard", "tank")
	_place(engine, "player", "spoils_guard", 1)
	var tank = engine.enemy.get_battle_card(0)
	tank.set_item(engine.cards["plate"].duplicate(true))
	assert_eq(tank.cur_ad, 4)
	engine.own.cur_crystal = 1
	_give(engine, "player", "brute", 2)
	assert_eq(engine.handle_sacrifice({"is_hand": true, "pos": 2}), "")
	var commands := _drain(engine)
	assert_eq(_anim_events(commands, "spoils").size(), 2, "each living carrier deals 1")
	assert_eq(tank.cur_hp, 4)
	assert_eq(tank.cur_ad, 4, "Spoils bypasses armor")


func test_ai_monster_score_values_new_war_keywords() -> void:
	var engine := _engine()
	var ai := BattleAI.new(engine)
	var plain := Fixture.card_def("score_plain", "Score Plain", "monster", 1, 5, [{"name": "melee", "value": 2}], 2)
	var base: float = ai._ai_monster_score(plain, 0, engine.own, 0)
	for keyword in ["fear", "onslaught", "spoils"]:
		var card := Fixture.card_def("score_" + keyword, "Score", "monster", 1, 5, [{"name": "melee", "value": 2}, {"name": keyword, "value": 1}], 2)
		assert_gt(ai._ai_monster_score(card, 0, engine.own, 0), base, keyword)
	for weakness in ["hexed", "unhealable"]:
		var weakness_card := Fixture.card_def("score_" + weakness, "Score", "monster", 1, 5, [{"name": "melee", "value": 2}, {"name": weakness, "value": 1}], 2)
		assert_almost_eq(ai._ai_monster_score(weakness_card, 0, engine.own, 0), base, 0.001, "%s adds no deployment value" % weakness)
	var malformed := plain.duplicate(true)
	malformed["power_list"].append("not a power")
	assert_almost_eq(ai._ai_monster_score(malformed, 0, engine.own, 0), base, 0.001, "malformed powers are skipped")


func test_ai_spoils_bonus_is_larger_when_damage_can_kill_front() -> void:
	var engine := _engine()
	_place(engine, "player", "spoils_guard", 0)
	_place(engine, "enemy", "brute", 0)
	var ai := BattleAI.new(engine)
	var front = engine.enemy.get_battle_card(0)
	assert_almost_eq(ai._ai_spoils_bonus(engine.own, engine.enemy), 1.2, 0.001)
	assert_almost_eq(ai._ai_spoils_bonus(engine.own), 1.2, 0.001, "default foe resolves to the enemy actor")
	front.cur_hp = 1
	assert_almost_eq(ai._ai_spoils_bonus(engine.own, engine.enemy), 2.5, 0.001)


func test_ai_sacrifice_spoils_win_ends_prep() -> void:
	var engine := _ai_sacrifice_ready_engine()
	engine.enemy.battle_slot = [null, null, null]
	_neutralize_enemy_turn(engine)
	_place(engine, "enemy", "brute", 0)
	engine.enemy.get_battle_card(0).cur_hp = 1
	BattleAI.new(engine).prep(engine.own, engine.enemy)
	assert_true(engine.is_over, "Spoils lethal damage ends the battle")
	assert_eq(str(engine.win_user_id), str(engine.own.user_id))


func test_ai_sacrifice_triggers_spoils() -> void:
	var engine := _ai_sacrifice_ready_engine("tank")
	assert_gt(BattleAI.new(engine)._ai_spoils_bonus(engine.own, engine.enemy), 0.0)
	BattleAI.new(engine).prep(engine.own, engine.enemy)
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 5, "AI sacrifice triggers Spoils")
	assert_eq(_anim_events(_drain(engine), "spoils").size(), 1)
