extends "res://tests/support/content_test.gd"

## True Power ladder rules and non-rarity deck proposal checks.

const TruePower = preload("res://tests/support/true_power.gd")


func test_enemy_value_size_scale() -> void:
	assert_eq(TruePower.enemy_size_for_value(0), {"monsters": 4, "items": 4})
	assert_eq(TruePower.enemy_size_for_value(17), {"monsters": 5, "items": 5})
	assert_eq(TruePower.enemy_size_for_value(33), {"monsters": 6, "items": 6})
	assert_eq(TruePower.enemy_size_for_value(50), {"monsters": 7, "items": 7})
	assert_eq(TruePower.enemy_size_for_value(67), {"monsters": 8, "items": 8})
	assert_eq(TruePower.enemy_size_for_value(83), {"monsters": 9, "items": 9})
	assert_eq(TruePower.enemy_size_for_value(100), {"monsters": 10, "items": 10})
	assert_eq(TruePower.enemy_size_for_value(-10), {"monsters": 4, "items": 4})
	assert_eq(TruePower.enemy_size_for_value(500), {"monsters": 10, "items": 10})
	assert_eq(TruePower.value_for_size(4), 0)
	assert_eq(TruePower.value_for_size(7), 50)
	assert_eq(TruePower.value_for_size(10), 100)


func test_combat_rating_ignores_rarity_and_score() -> void:
	var monster: Dictionary = {
		"id": "m1", "type": "monster", "quality": "normal", "score": 40,
		"hp": 5, "cost": 2, "kind_list": ["war"],
		"power_list": [
			{"name": "melee", "value": 2},
			{"name": "trample", "value": 1},
		],
	}
	var changed: Dictionary = monster.duplicate(true)
	changed["quality"] = "epic"
	changed["score"] = 9999
	assert_eq(
		TruePower.monster_combat_rating(monster, 0.25),
		TruePower.monster_combat_rating(changed, 0.25)
	)
	var item: Dictionary = {
		"id": "i1", "type": "armor", "quality": "normal", "score": 70,
		"hp": 4, "cost": 2, "kind_list": ["war"],
		"power_list": [
			{"name": "shield", "value": 2},
			{"name": "boost", "value": 1},
		],
	}
	var changed_item: Dictionary = item.duplicate(true)
	changed_item["quality"] = "epic"
	changed_item["score"] = 9999
	assert_eq(
		TruePower.item_combat_rating(item, 0.25),
		TruePower.item_combat_rating(changed_item, 0.25)
	)


func test_build_enemy_deck_fills_min_and_max_with_legal_cards() -> void:
	var pools: Dictionary = TruePower.enemy_pools(cards)
	var smallest: Dictionary = TruePower.build_enemy_deck(cards, pools.monsters, pools.items, 4, 4, 0.25, 0.25)
	assert_eq(TruePower.validate_enemy_deck(cards, smallest, 4, 4), [])
	var biggest: Dictionary = TruePower.build_enemy_deck(cards, pools.monsters, pools.items, 10, 10, 0.25, 0.25)
	assert_eq(biggest.get("monsters", []).size(), 10, "max enemy has 10 monsters")
	assert_eq(biggest.get("items", []).size(), 10, "max enemy has 10 items")
	assert_eq(TruePower.validate_enemy_deck(cards, biggest, 10, 10), [])
	var counts: Dictionary = {}
	for raw_id in biggest.monsters + biggest.items:
		var id := str(raw_id)
		counts[id] = int(counts.get(id, 0)) + 1
		assert_lte(int(counts[id]), TruePower.MAX_COPIES, "card %s stays within the copy cap" % id)


func test_benchmark_field_is_five_legal_equal_size_decks() -> void:
	var pools: Dictionary = TruePower.enemy_pools(cards)
	var field: Array = TruePower.benchmark_field(cards, pools)
	assert_eq(field.size(), 5, "one benchmark deck per faction")
	var names: Dictionary = {}
	for deck in field:
		names[str(deck.name)] = true
		assert_eq(
			TruePower.validate_enemy_deck(cards, deck, TruePower.BENCHMARK_SIZE, TruePower.BENCHMARK_SIZE),
			[],
			"%s is legal" % str(deck.name)
		)
	assert_eq(names.size(), 5, "benchmark decks are distinct")


func test_nested_enemy_deck_trims_the_same_max_deck() -> void:
	var pools: Dictionary = TruePower.enemy_pools(cards)
	var max_deck: Dictionary = TruePower.build_max_enemy_deck(cards, pools)
	assert_eq(TruePower.validate_enemy_deck(cards, max_deck, 10, 10), [])
	assert_eq(max_deck.monsters.size(), 10, "max enemy has 10 monsters")
	assert_eq(max_deck.items.size(), 10, "max enemy has 10 items")
	var max_monsters: Array = max_deck.monsters
	var max_items: Array = max_deck.items
	for size in range(TruePower.MIN_MONSTERS, TruePower.MAX_MONSTERS + 1):
		var nested: Dictionary = TruePower.nested_enemy_deck(cards, max_deck, size)
		assert_eq(
			TruePower.validate_enemy_deck(cards, nested, size, size),
			[],
			"nested %dM+%dI is legal" % [size, size]
		)
		for card_id in nested.monsters:
			assert_true(card_id in max_monsters, "nested monster %s comes from max deck" % str(card_id))
		for card_id in nested.items:
			assert_true(card_id in max_items, "nested item %s comes from max deck" % str(card_id))
		assert_eq(nested.monsters.size(), size, "nested size %d uses %d monsters" % [size, size])
		assert_eq(nested.items.size(), size, "nested size %d uses %d items" % [size, size])
	var full: Dictionary = TruePower.nested_enemy_deck(cards, max_deck, 10)
	assert_eq(full.monsters, max_monsters, "value 100 uses all max monsters")
	assert_eq(full.items.size(), 10, "value 100 fills all max items")



func test_monster_combat_rating_scales_rally_exponentially() -> void:
	var base: Dictionary = {
		"id": "rally_base", "type": "monster", "quality": "normal", "score": 0,
		"hp": 5, "cost": 0, "kind_list": ["war"],
		"power_list": [{"name": "melee", "value": 2}],
	}
	var base_rating := TruePower.monster_combat_rating(base, 0.25)
	var deltas: Dictionary = {}
	for rally in [1, 2, 3, 4]:
		var card: Dictionary = base.duplicate(true)
		card["power_list"].append({"name": "rally", "value": rally})
		var delta := TruePower.monster_combat_rating(card, 0.25) - base_rating
		deltas[rally] = delta
		assert_almost_eq(delta, 0.35 * (pow(2.0, float(rally)) - 1.0), 0.0001, "Rally %d weight" % rally)
	assert_gt(deltas[4], 4.0 * deltas[2], "Rally 4 outweighs four Rally 2 copies")


## Elite reservation is a campaign-pool rule; the True Power ladder keeps all
## legal enemy monsters and equipment so elite cards stay comparable on the
## same benchmark.
func test_elite_cards_stay_in_true_power_ladder_pool() -> void:
	var pools: Dictionary = TruePower.enemy_pools(cards)
	for id in ["110074", "110194", "150154"]:
		assert_true(cards.has(id), "elite card %s exists" % id)
		assert_true(bool(cards[id].get("elite", false)), "%s is marked elite" % id)
		assert_true(id in pools.monsters, "%s stays in the True Power ladder pool" % id)
	for id in ["220172", "220252", "320022", "320242", "320301", "350252"]:
		assert_true(cards.has(id), "elite equipment %s exists" % id)
		assert_true(bool(cards[id].get("elite", false)), "%s is marked elite" % id)
		assert_true(id in pools.items, "%s stays in the True Power item pool" % id)
