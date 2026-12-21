extends GutTest

const Session = preload("res://scripts/core/campaign_session.gd")
const EncounterBuilder = preload("res://scripts/core/campaign_encounter_builder.gd")
const Fixture = preload("res://tests/support/support.gd")


func _session_with_campaign() -> Session:
	var session := Session.new()
	var loaded := Fixture.load_fixture()
	session.cards = loaded.cards
	var campaign: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))
	session.campaign = campaign
	return session


func test_early_encounters_respect_their_limits() -> void:
	var session := _session_with_campaign()
	var campaign: Dictionary = session.campaign
	var nodes: Array = campaign.regions[0].nodes
	for index in range(3):
		var node: Dictionary = nodes[index]
		var pool: Dictionary = node.pool
		for seed_value in range(5):
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var deck := session.enemy_deck_for(node, rng)
			assert_eq(deck.monsters.size(), int(pool.size))
			assert_eq(deck.items.size(), int(pool.itemCount))
			for id in deck.monsters:
				var card: Dictionary = session.cards[id]
				assert_lte(int(card.level), int(pool.lvMax))
				assert_lte(int(card.cost), int(pool.maxCost))
			for id in deck.items:
				var card: Dictionary = session.cards[id]
				assert_lte(int(card.level), int(pool.itemMaxLevel))
				assert_lte(int(card.cost), int(pool.itemMaxCost))
	session.run = {"node": 0, "seed": 42, "deck": {"monsters": [], "items": []}}
	session.campaign = campaign
	assert_eq(int(session.encounter({}).enemy_opening_deploy_limit), 1)
	session.free()


func test_enemy_scout_preview_returns_exact_seeded_cards() -> void:
	var session := _session_with_campaign()
	session.run = {"node": 0, "seed": 42, "deck": {"monsters": [], "items": []}}
	var preview: Dictionary = session.enemy_preview()
	var scout: Array = preview.get("cards", [])
	assert_eq(scout.size(), 3)
	assert_eq(int(preview.get("creature_total", 0)), 5)
	assert_eq(int(preview.get("item_total", 0)), 3)
	var deck: Dictionary = session.encounter({}).enemy_deck
	assert_true(str(scout[0].id) in deck.monsters, "first scout card is a seeded monster")
	assert_true(str(scout[1].id) in deck.monsters, "second scout card is a seeded monster")
	assert_true(str(scout[2].id) in deck.items, "third scout card is a seeded item")
	assert_ne(str(scout[0].id), str(scout[1].id), "the scout avoids duplicate card entries")
	assert_eq(preview, session.enemy_preview(), "the scout is deterministic for the save")
	# Fixed decks without items still show three distinct creatures.
	session.run["node"] = 3
	var fixed_preview: Dictionary = session.enemy_preview()
	var fixed_cards: Array = fixed_preview.get("cards", [])
	assert_eq(fixed_cards.size(), 3)
	var fixed_deck: Dictionary = session.encounter({}).enemy_deck
	var seen := {}
	for card in fixed_cards:
		assert_eq(str(card.get("type", "")), "monster")
		assert_true(str(card.get("id", "")) in fixed_deck.monsters)
		seen[str(card.get("id", ""))] = true
	assert_eq(seen.size(), 3)
	session.free()


func test_boss_power_and_one_shot_flags_reset_after_retry() -> void:
	var session := _session_with_campaign()
	session.save_path = "user://test_campaign_retry_power.json"
	session.run = {
		"node": session.nodes().size() - 1, "seed": 42, "phase": "route",
		"deck": {"monsters": [], "items": []},
	}
	var first: Dictionary = session.encounter({})
	assert_eq(str(first.get("enemy_power", {}).get("id", "")), "toll")
	var first_power: Dictionary = first.enemy_power
	first_power["eclipse_used"] = true
	first_power["start_total"] = 99
	assert_false(session.current_node().power.has("eclipse_used"), "encounter returns a copy of authored power data")
	session.finish_battle(false)
	assert_eq(str(session.run.phase), "failed")
	session.retry_current()
	assert_eq(str(session.run.phase), "route")
	assert_eq(int(session.run.node), session.nodes().size() - 1)
	var second: Dictionary = session.encounter({})
	assert_eq(str(second.get("enemy_power", {}).get("id", "")), "toll")
	assert_false(second.enemy_power.has("eclipse_used"), "retry starts with clean one-shot flags")
	assert_false(second.enemy_power.has("start_total"), "engine setup seeds the baseline, not the session")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	session.free()


func test_every_declared_campaign_power_is_supported() -> void:
	var session := _session_with_campaign()
	var campaign: Dictionary = session.campaign
	var saw_toll := false
	var node_index := 0
	for region in campaign.regions:
		for node in region.nodes:
			var power: Dictionary = node.get("power", {})
			if not power.is_empty():
				var power_id := str(power.get("id", ""))
				assert_true(power_id in Session.SUPPORTED_POWERS, "campaign power must be supported: %s" % power_id)
				if power_id == "toll":
					saw_toll = true
					session.run = {"node": node_index, "seed": 42, "deck": {"monsters": [], "items": []}}
					var enc: Dictionary = session.encounter({})
					assert_eq(str(enc.get("enemy_power", {}).get("id", "")), "toll")
			node_index += 1
	assert_true(saw_toll, "campaign data should declare the final boss toll power")
	session.free()

func test_skirmish_pools_cap_score_and_fixed_decks_keep_items() -> void:
	var session := _session_with_campaign()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pool_node := {"pool": {
		"kinds": ["nature"], "lvMin": 1, "lvMax": 4, "maxCost": 4,
		"maxScore": 200, "size": 6, "itemCount": 3,
		"itemMaxLevel": 2, "itemMaxCost": 3,
	}}
	var deck: Dictionary = session.enemy_deck_for(pool_node, rng)
	assert_eq(deck.monsters.size(), 6)
	assert_eq(deck.items.size(), 3)
	for id in deck.monsters:
		var card: Dictionary = session.cards[str(id)]
		assert_lte(int(card.score), 200, "pool monsters respect maxScore")
	for id in deck.items:
		var card: Dictionary = session.cards[str(id)]
		assert_lte(int(card.level), 2)
		assert_lte(int(card.cost), 3)
		assert_true(Session.item_fits_kinds(card, ["nature"]), "pool items must fit the pool kinds")
	# Fixed decks fill only from deckIds: no random fallback items.
	var fixed: Dictionary = session.enemy_deck_for({"deckIds": [120023, 120023]}, rng)
	assert_eq(fixed.monsters, ["120023", "120023"])
	assert_true(fixed.items.is_empty(), "fixed decks get no random items")
	var fixed_items: Dictionary = session.enemy_deck_for({"deckIds": [120023, 210021]}, rng)
	assert_eq(fixed_items.monsters, ["120023"])
	assert_eq(fixed_items.items, ["210021"])
	session.free()


func test_item_kind_legality_covers_helpers_pools_and_fixed_decks() -> void:
	assert_true(Session.item_fits_kinds({"type": "consume", "kind_list": []}, ["war"]))
	assert_true(Session.item_fits_kinds({"type": "armor", "kind_list": ["all"]}, ["war"]))
	assert_true(Session.item_fits_kinds({"type": "equip", "kind_list": ["war"]}, ["war", "nature"]))
	assert_false(Session.item_fits_kinds({"type": "armor", "kind_list": ["fortune"]}, ["war"]))
	var session := _session_with_campaign()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for region in session.campaign.regions:
		for node in region.nodes:
			var node_id := str(node.get("id", "?"))
			var pool: Dictionary = node.get("pool", {})
			if not pool.is_empty():
				for _roll in range(3):
					var deck: Dictionary = session.enemy_deck_for(node, rng)
					for id in deck.items:
						var item: Dictionary = session.cards[str(id)]
						assert_true(
							Session.item_fits_kinds(item, pool.get("kinds", [])),
							"%s pool item %s must fit %s" % [node_id, id, pool.get("kinds", [])]
						)
			var deck_ids: Array = node.get("deckIds", [])
			if deck_ids.is_empty():
				continue
			var monster_kinds: Array = []
			for raw_id in deck_ids:
				var card: Dictionary = session.cards[Session.card_id(raw_id)]
				if card.get("type") != "monster":
					continue
				for kind in card.get("kind_list", []):
					if not kind in monster_kinds:
						monster_kinds.append(kind)
			for raw_id in deck_ids:
				var card: Dictionary = session.cards[Session.card_id(raw_id)]
				if card.get("type") in ["equip", "armor"]:
					assert_true(
						Session.item_fits_kinds(card, monster_kinds),
						"%s fixed item %s must fit %s" % [node_id, raw_id, monster_kinds]
					)
	session.free()


func test_fresh_encounter_builder_matches_session_facade() -> void:
	var session := _session_with_campaign()
	session.run = {
		"seed": 424242,
		"node": 0,
		"deck": {"monsters": [], "items": []},
		"boons": {},
	}
	var base := {"battle_id": "base", "title": "Base"}
	assert_eq(EncounterBuilder.new(session).build_encounter(base), session.encounter(base))
	assert_eq(EncounterBuilder.new(session).enemy_preview(), session.enemy_preview())
	assert_eq(EncounterBuilder.new(session).enemy_preview(), EncounterBuilder.new(session).enemy_preview())
	var node: Dictionary = session.current_node()
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 99
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 99
	assert_eq(
		EncounterBuilder.new(session).enemy_deck_for(node, rng_a),
		session.enemy_deck_for(node, rng_b)
	)
	session.free()

func test_c5_boss_uses_fixed_fortune_monster_deck() -> void:
	var session := _session_with_campaign()
	var nodes: Array = session.nodes()
	var c5_index := -1
	for index in range(nodes.size()):
		if str(nodes[index].get("id", "")) == "c5":
			c5_index = index
	assert_gte(c5_index, 0)
	var c5: Dictionary = nodes[c5_index]
	assert_false(c5.has("pool"), "c5 must not have a random pool")
	var expected: Array = ["120133", "120073", "120064", "120104", "120054", "120044", "120014", "120024"]
	var authored: Array = []
	for raw_id in c5.get("deckIds", []):
		authored.append(Session.card_id(raw_id))
	assert_eq(authored, expected)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var deck: Dictionary = session.enemy_deck_for(c5, rng)
	assert_eq(deck.monsters, expected)
	assert_true(deck.items.is_empty(), "c5 fixed deck has no items")
	for id in deck.monsters:
		var card: Dictionary = session.cards[id]
		assert_eq(str(card.get("type", "")), "monster")
		assert_true("fortune" in card.get("kind_list", []))
	session.free()


func test_tier_modifiers_apply_to_elite_boss_powers_and_crystals() -> void:
	var session := _session_with_campaign()
	session.run = {
		"seed": 42, "node": 3, "deck": {"monsters": [], "items": []},
		"boons": {}, "tier": 0, "help": {},
	}
	var base: Dictionary = session.encounter({})
	assert_eq(int(base.enemy_hp_bonus), 0)
	assert_eq(int(base.player_crystal_penalty), 0)
	session.run["node"] = 8  # c4 elite, plunder
	session.run["tier"] = 1
	var elite_t1: Dictionary = session.encounter({})
	assert_eq(int(elite_t1.enemy_hp_bonus), 1)
	assert_eq(str(elite_t1.enemy_power.get("id", "")), "plunder")
	assert_false(elite_t1.enemy_power.has("round_shift"))
	session.run["node"] = 9  # c5 boss, hunger
	session.run["tier"] = 2
	var boss_t2: Dictionary = session.encounter({})
	assert_eq(int(boss_t2.enemy_hp_bonus), 1)
	assert_false(boss_t2.enemy_power.has("round_shift"))
	session.run["node"] = 0
	session.run["tier"] = 5
	var skirmish: Dictionary = session.encounter({})
	assert_eq(int(skirmish.enemy_hp_bonus), 0, "skirmishes never get the HP bonus")
	assert_eq(int(skirmish.player_crystal_penalty), 1)
	session.run["node"] = 9
	session.run["help"] = {"crystal": true, "rest": false}
	var boss_t5: Dictionary = session.encounter({})
	assert_eq(int(boss_t5.enemy_hp_bonus), 1)
	assert_eq(str(boss_t5.enemy_power.get("id", "")), "hunger")
	assert_eq(int(boss_t5.enemy_power.get("round_shift", 0)), 1)
	assert_eq(int(boss_t5.player_crystal_bonus), 1)
	assert_eq(int(boss_t5.player_crystal_penalty), 1)
	session.run["tier"] = 4
	var boss_t4: Dictionary = session.encounter({})
	assert_false(boss_t4.enemy_power.has("round_shift"), "power shift unlocks at tier 5")
	assert_eq(int(boss_t4.player_crystal_penalty), 1)
	session.run["tier"] = 5
	session.run["node"] = 8
	var elite_t5: Dictionary = session.encounter({})
	assert_eq(int(elite_t5.enemy_hp_bonus), 1)
	assert_eq(int(elite_t5.enemy_power.get("round_shift", 0)), 1)
	session.run["node"] = 17  # s3 elite, passive warding
	var warding_t5: Dictionary = session.encounter({})
	assert_eq(int(warding_t5.enemy_hp_bonus), 1)
	assert_false(warding_t5.enemy_power.has("round_shift"), "passive warding never gains a round shift")
	session.free()

func test_power_shift_notes_follow_shiftable_powers() -> void:
	assert_true(EncounterBuilder.supports_round_shift("muster"))
	assert_true(EncounterBuilder.supports_round_shift("overgrowth"))
	assert_false(EncounterBuilder.supports_round_shift("warding"))
	assert_false(EncounterBuilder.supports_round_shift("unknown"))
	assert_eq(EncounterBuilder.power_shift_note("warding", 1, 5), "")
	assert_eq(EncounterBuilder.power_shift_note("hunger", 0, 5), "")
	assert_eq(EncounterBuilder.power_shift_note("unknown", 1, 5), "")
	assert_eq(EncounterBuilder.power_shift_note("hunger", 1, 5), "Tier 5: Hunger starts 1 round earlier.")
	assert_eq(EncounterBuilder.power_shift_note("overgrowth", 1, 5), "Tier 5: Overgrowth reaches two Saplings 1 round earlier.")
	assert_eq(EncounterBuilder.power_shift_note("muster", 2, 5), "Tier 5: Muster starts 2 rounds earlier.")
