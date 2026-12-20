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
		"hex": Fixture.card_def(
			"hex", "Hex", "consume", 1, 0, [{"name": "entangle", "value": 1, "target_type": "enemy"}]
		),
		"swap_rod": Fixture.card_def(
			"swap_rod", "Swap Rod", "consume", 1, 0, [{"name": "swap", "value": 1, "target_type": "enemy"}]
		),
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
		"wildfire": Fixture.card_def(
			"wildfire", "Wildfire", "consume", 1, 0,
			[{"name": "chance", "value": 2, "target_type": "enemy"}]
		),
		"aegis": Fixture.card_def(
			"aegis", "Aegis", "consume", 1, 0,
			[
				{"name": "boost", "value": 2, "target_type": "own"},
				{"name": "armor", "value": 1, "target_type": "own"},
			]
		),
		"siphon": Fixture.card_def(
			"siphon", "Siphon", "consume", 1, 0,
			[
				{"name": "crystal", "value": 1},
				{"name": "damage", "value": 1, "target_type": "enemy"},
			]
		),
		"fragile": Fixture.card_def("fragile", "Fragile", "monster", 1, 1, [], 64),
		"tok_whelp": Fixture.card_def("tok_whelp", "Whelp", "monster", 1, 2, [{"name": "melee", "value": 1}], 4),
		"tok_sapling": Fixture.card_def("tok_sapling", "Sapling", "monster", 1, 1, [{"name": "melee", "value": 1}], 4),
		"tok_wraith": Fixture.card_def("tok_wraith", "Wraithguard", "monster", 3, 2, [{"name": "melee", "value": 2}], 8),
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


## Empty the enemy's hand/piles so the AI cannot act, while keeping its
## board monsters alive (so the wipeout check does not fire immediately).
func _below_half_engine(power_id: String, enemy_id: String) -> BattleEngine:
	var engine := _engine({"id": power_id})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", enemy_id, 0)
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


# ----------------------------------------------------------------- consumes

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


func test_swap_consume_rearranges_enemy_slots() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "swap_rod", 0)
	_place(engine, "enemy", "brute2", 0)
	_place(engine, "enemy", "tank2", 2)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_eq(str(engine.enemy.get_battle_card(0).monster.id), "tank2")
	assert_eq(str(engine.enemy.get_battle_card(2).monster.id), "brute2")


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


func test_disarm_consume_removes_only_positive_armor_items() -> void:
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
	# The engine guard skips items whose current armor durability is already zero.
	engine.own.cur_crystal = 9
	_give(engine, "player", "disarm_rod", 0)
	slot.set_item(engine._make_card_instance(coat, "coat_e2", "enemy"))
	slot.cur_ad = 0
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	assert_not_null(slot.item, "disarm leaves an item with cur_ad == 0 in place")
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


func test_chance_consume_damages_one_enemy_within_range() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "wildfire", 0)
	_place(engine, "enemy", "brute2", 0)
	_place(engine, "enemy", "tank2", 1)
	var brute = engine.enemy.get_battle_card(0)
	var tank = engine.enemy.get_battle_card(1)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	var lost: int = (4 - int(brute.cur_hp)) + (5 - int(tank.cur_hp))
	assert_true(lost >= 1 and lost <= 2, "chance with value 2 deals 1-2 damage")
	assert_true((brute.cur_hp == 4) != (tank.cur_hp == 5), "chance damages exactly one target")


func test_boost_and_armor_consume_powers_add_armor() -> void:
	var engine := _engine()
	engine.own.cur_crystal = 9
	_give(engine, "player", "aegis", 0)
	_place(engine, "player", "brute", 0)
	var slot = engine.own.get_battle_card(0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	assert_eq(slot.cur_ad, 3, "boost 2 and armor 1 both add to cur_ad")
	assert_eq(_attack_events(_drain(engine), "armor").size(), 2)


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


func test_entangle_lasts_until_the_affected_units_attack_phase() -> void:
	var engine := _engine()
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "enemy", "tank2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.own.get_battle_card(0).set_status(Model.ST_ENTANGLED, 1, 1)
	assert_eq(engine.handle_attack(), "")
	assert_true(engine.own.get_battle_card(0).can_attack() == false)
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 5)
	assert_true(engine.own.get_battle_card(0).can_attack())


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


func test_rally_and_demoralize_auras_apply_at_combat_start() -> void:
	var engine := _engine()
	engine.round = 2
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "banner", 1)  # rally 1 aura
	_place(engine, "enemy", "drummer", 0)  # demoralize 1 aura
	assert_eq(engine.handle_attack(), "")
	var brute = engine.own.get_battle_card(0)
	assert_true(brute.is_status("rallied"))
	assert_true(brute.is_status("demoralized"))
	# Strength math: melee 2 + rallied 1 - demoralized 1 = 2.
	assert_eq(brute.get_melee_strength(), 2)


func test_wipeout_victory_and_defeat() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	engine.enemy.hand_card = [null, null, null, null]
	assert_true(engine.check_game_over())
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, engine.own.user_id)

	var second = _engine()
	_place(second, "enemy", "brute2", 0)
	second.own.monster_card = []
	second.own.item_card = []
	second.own.hand_card = [null, null, null, null]
	assert_true(second.check_game_over())
	assert_eq(second.win_user_id, "enemy")


func test_max_rounds_tiebreak_prefers_the_larger_forces() -> void:
	var engine := _engine()
	_place(engine, "player", "brute", 0)
	_place(engine, "player", "archer", 1)
	_place(engine, "enemy", "brute2", 0)
	engine.round = 50
	assert_eq(engine.handle_attack(), "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, engine.own.user_id)


func test_surrender_loses() -> void:
	var engine := _engine()
	assert_eq(engine.handle_surrender(), "")
	assert_true(engine.is_over)
	assert_eq(engine.win_user_id, "enemy")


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

func test_muster_power_summons_a_whelp_on_round_three() -> void:
	var engine := _engine({"id": "muster", "name": "Muster"})
	_place(engine, "player", "tank", 0)
	_place(engine, "enemy", "brute2", 0)
	engine.round = 3
	assert_eq(engine.take_commands().size(), 0)
	assert_eq(engine.handle_attack(), "")
	var saw_sync := false
	var whelp_present := false
	for command in engine.take_commands():
		if str(command.cmd) == "cmd_battle_sync":
			saw_sync = true
	for pos in range(3):
		var slot = engine.enemy.get_battle_card(pos)
		if slot != null and str(slot.monster.id) == "tok_whelp":
			whelp_present = true
	assert_true(saw_sync, "muster should push a board sync")
	assert_true(whelp_present, "muster should summon a Beast Whelp token")


func test_flamewave_scorches_the_player_board_on_round_three() -> void:
	var engine := _engine({"id": "flamewave"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)  # hp 6
	_place(engine, "player", "brute", 1)  # hp 4
	_place(engine, "enemy", "brute2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.round = 3
	assert_eq(engine.handle_attack(), "")
	assert_eq(engine.own.get_battle_card(0).cur_hp, 4)  # 6 - 2
	if engine.own.get_battle_card(1) != null:
		assert_eq(engine.own.get_battle_card(1).cur_hp, 2)  # 4 - 2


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


func test_hunger_devours_the_player_board_from_round_four() -> void:
	var engine := _engine({"id": "hunger"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "brute", 0)  # hp 4
	_place(engine, "enemy", "brute2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.round = 4
	assert_eq(engine.handle_attack(), "")
	var brute = engine.own.get_battle_card(0)
	if brute != null:
		assert_eq(brute.cur_hp, 3)  # hunger 1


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
	slot.set_status("entangled", 1, 1)
	assert_false(slot.can_attack())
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


func test_hunger_devours_every_weak_unit_when_the_front_dies() -> void:
	var engine := _engine({"id": "hunger"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "fragile", 0)
	_place(engine, "player", "fragile", 1)
	_place(engine, "player", "fragile", 2)
	_place(engine, "enemy", "brute2", 0)
	_strip_attack(engine, "enemy", 0)
	engine.round = 4
	assert_eq(engine.handle_attack(), "")
	for pos in range(3):
		assert_null(engine.own.get_battle_card(pos), "hunger must hit slot %d" % pos)
	assert_eq(engine.own.dead_num, 3)


func test_toll_drains_the_front_creature_and_heals_a_wounded_enemy() -> void:
	var engine := _engine({"id": "toll"})
	_neutralize_enemy_turn(engine)
	_place(engine, "player", "tank", 0)  # hp 6, melee 1
	_place(engine, "enemy", "tank2", 0)  # hp 5
	_strip_attack(engine, "enemy", 0)
	engine.enemy.get_battle_card(0).cur_hp = 2
	engine.round = 3
	assert_eq(engine.handle_attack(), "")
	# Player tank chips the enemy to 1, then the toll drains 1 HP and heals 1.
	assert_eq(engine.own.get_battle_card(0).cur_hp, 5, "toll drains the player front creature")
	assert_eq(engine.enemy.get_battle_card(0).cur_hp, 2, "toll heals the most wounded enemy creature")


func test_toll_eclipse_summons_two_wraithguards_below_half_strength() -> void:
	var engine := _below_half_engine("toll", "tank2")
	_strip_attack(engine, "enemy", 0)
	engine.round = 1
	assert_eq(engine.handle_attack(), "")
	assert_true(bool(engine.enemy_power.get("eclipse_used", false)))
	assert_eq(engine._count_tokens(engine.enemy, "tok_wraith"), 2, "ECLIPSE summons two Wraithguard")
	engine.round = 4
	engine._fire_enemy_power()
	assert_eq(engine._count_tokens(engine.enemy, "tok_wraith"), 2, "ECLIPSE triggers only once")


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
	var engine := _engine({"id": "toll"})
	assert_eq(int(engine.enemy_power.get("start_total", 0)), 4)
	_neutralize_enemy_turn(engine)
	_place(engine, "enemy", "tank2", 0)
	_place(engine, "enemy", "brute2", 1)
	assert_false(engine._enemy_below_half(), "two of four is exactly half, not below half")
	engine.enemy.battle_slot[1] = null
	assert_true(engine._enemy_below_half(), "one of four is below half")


func test_enemy_power_flags_do_not_leak_between_battles() -> void:
	var shared_power := {"id": "toll"}
	var first := BattleEngine.new(_mini_cards(), _mini_setup(shared_power), 7)
	first.start()
	first.take_commands()
	first.enemy_power["eclipse_used"] = true
	first.enemy_power["start_total"] = 99
	var second := BattleEngine.new(_mini_cards(), _mini_setup(shared_power), 7)
	second.start()
	second.take_commands()
	assert_eq(int(second.enemy_power.get("start_total", 0)), 4, "baseline comes from the new enemy deck")
	assert_false(bool(second.enemy_power.get("eclipse_used", false)), "a new battle starts with clean one-shot flags")
	assert_false(shared_power.has("eclipse_used"), "the authored power dictionary is not mutated")
	assert_false(shared_power.has("start_total"), "runtime baseline stays out of authored data")


# ------------------------------------------------------- skipped-turn penalty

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
