extends GutTest

const Session = preload("res://scripts/core/campaign_session.gd")
const EncounterBuilder = preload("res://scripts/core/campaign_encounter_builder.gd")
const BossDossier = preload("res://scripts/core/campaign_boss_dossier.gd")
const RouteScreen = preload("res://scripts/ui/campaign/campaign_route_screen.gd")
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
	assert_eq(int(preview.get("creature_total", 0)), 8)
	assert_eq(int(preview.get("item_total", 0)), 5)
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
	var node_index := -1
	for index in range(session.nodes().size()):
		if str(session.nodes()[index].get("id", "")) == "c5":
			node_index = index
			break
	assert_gte(node_index, 0, "c5 boss exists")
	session.run = {
		"node": node_index, "seed": 42, "phase": "route",
		"deck": {"monsters": [], "items": []},
	}
	var first: Dictionary = session.encounter({})
	assert_eq(str(first.get("enemy_power", {}).get("id", "")), "overgrowth")
	var first_power: Dictionary = first.enemy_power
	first_power["saplings_grown"] = 2
	first_power["start_total"] = 99
	assert_false(session.current_node().power.has("saplings_grown"), "encounter returns a copy of authored power data")
	session.finish_battle(false)
	assert_eq(str(session.run.phase), "failed")
	session.retry_current()
	assert_eq(str(session.run.phase), "route")
	assert_eq(int(session.run.node), node_index)
	var second: Dictionary = session.encounter({})
	assert_eq(str(second.get("enemy_power", {}).get("id", "")), "overgrowth")
	assert_false(second.enemy_power.has("saplings_grown"), "retry starts with clean one-shot flags")
	assert_false(second.enemy_power.has("start_total"), "engine setup seeds the baseline, not the session")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	session.free()


func test_every_declared_campaign_power_is_supported() -> void:
	var session := _session_with_campaign()
	var campaign: Dictionary = session.campaign
	for region in campaign.regions:
		for node in region.nodes:
			var power: Dictionary = node.get("power", {})
			if not power.is_empty():
				var power_id := str(power.get("id", ""))
				assert_true(power_id in Session.SUPPORTED_POWERS, "campaign power must be supported: %s" % power_id)
			for choice in node.get("bossChoices", []):
				var choice_power: Dictionary = choice.get("power", {})
				if not choice_power.is_empty():
					var choice_power_id := str(choice_power.get("id", ""))
					assert_true(
						choice_power_id in Session.SUPPORTED_POWERS,
						"boss choice power must be supported: %s" % choice_power_id
					)
	session.free()


func test_final_boss_is_vex_with_plunder_and_e5_has_shadow_sovereign() -> void:
	var session := _session_with_campaign()
	var nodes: Array = session.nodes()
	var final_node: Dictionary = nodes[nodes.size() - 1]
	assert_eq(str(final_node.get("id", "")), "s4", "last node is the final boss")
	assert_true(bool(final_node.get("final", false)), "s4 stays the final node")
	assert_eq(str(final_node.get("enemyName", "")), "Fangmaster Vex", "Vex is the final boss")
	assert_eq(str(final_node.get("power", {}).get("id", "")), "plunder", "Vex keeps Plunder as final boss")
	session.run = {"node": nodes.size() - 1, "seed": 42, "deck": {"monsters": [], "items": []}}
	var enc: Dictionary = session.encounter({})
	assert_eq(str(enc.get("enemy_name", "")), "Fangmaster Vex", "final encounter fields Vex")
	var final_power: Dictionary = enc.get("enemy_power", {})
	assert_eq(str(final_power.get("id", "")), "plunder", "final boss encounter carries Plunder")
	var final_deck: Dictionary = enc.get("enemy_deck", {})
	assert_eq(final_deck.get("monsters", []).size(), 11, "Vex brings eleven creatures")
	assert_eq(final_deck.get("items", []).size(), 5, "Vex brings five items")
	var e5_node: Dictionary = nodes[_node_index(session, "e5")]
	assert_eq(str(e5_node.get("enemyName", "")), "Shadow Sovereign", "Shadow Sovereign moved up to e5")
	assert_false(bool(e5_node.get("final", false)), "e5 is not the final node")
	assert_false(e5_node.has("power"), "Shadow Sovereign has no scripted power")
	assert_true(e5_node.get("pool", {}).is_empty(), "e5 uses a fixed deck")
	session.free()


func test_supported_powers_have_route_notes_and_specific_dossier_tips() -> void:
	for raw_power in EncounterBuilder.SUPPORTED_POWERS:
		var power_id := str(raw_power)
		assert_true(RouteScreen.POWER_NOTES.has(power_id), "route note exists for %s" % power_id)
		assert_false(str(RouteScreen.POWER_NOTES.get(power_id, "")).is_empty(), "route note is not empty for %s" % power_id)
		assert_true(BossDossier.POWER_TIPS.has(power_id), "dossier tip exists for %s" % power_id)
		assert_ne(
			str(BossDossier.POWER_TIPS.get(power_id, "")),
			str(BossDossier.NO_POWER_TIP),
			"dossier tip is specific for %s" % power_id
		)
	assert_false(RouteScreen.POWER_NOTES.has("toll"), "removed toll has no route note")
	assert_false(BossDossier.POWER_TIPS.has("toll"), "removed toll has no dossier tip")

func test_skirmish_pools_cap_score_and_fixed_decks_keep_items() -> void:
	var session := _session_with_campaign()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pool_node := {"pool": {
		"kinds": ["nature"], "lvMin": 1, "lvMax": 4, "maxCost": 4,
		"maxScore": 200, "size": 6, "itemCount": 3,
		"itemMaxLevel": 2, "itemMaxCost": 3, "itemMaxScore": 210,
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
		assert_lte(int(card.score), 210, "pool items respect itemMaxScore")
		assert_true(Session.item_fits_kinds(card, ["nature"]), "pool items must fit the pool kinds")
	# monsterIds picks exact cards independent of the kinds/level/cost/score caps;
	# items still use those caps and kinds.
	var allow_node := {
		"pool": {
			"kinds": ["nature"], "lvMin": 1, "lvMax": 2, "maxCost": 2,
			"maxScore": 150, "size": 2, "itemCount": 2, "itemMaxLevel": 2,
			"monsterIds": [140094, 130093],
		}
	}
	for _roll in range(4):
		var allow_deck: Dictionary = session.enemy_deck_for(allow_node, rng)
		assert_eq(allow_deck.monsters.size(), 2)
		for id in allow_deck.monsters:
			var allowed_card: Dictionary = session.cards[str(id)]
			assert_true(str(id) in ["140094", "130093"], "monsterIds restricts the monster draw")
			assert_eq(str(allowed_card.get("type", "")), "monster", "allowlisted card is a monster")
			assert_ne(int(allowed_card.get("flags", 1)), 0, "allowlisted card is drawable")
		for id in allow_deck.items:
			var item: Dictionary = session.cards[str(id)]
			assert_true(Session.item_fits_kinds(item, ["nature"]), "items still follow pool kinds with monsterIds")
			assert_lte(int(item.get("level", 1)), 2)
	# Fixed decks fill only from deckIds: no random fallback items.
	var fixed: Dictionary = session.enemy_deck_for({"deckIds": [120023, 120023]}, rng)
	assert_eq(fixed.monsters, ["120023", "120023"])
	assert_true(fixed.items.is_empty(), "fixed decks get no random items")
	var fixed_items: Dictionary = session.enemy_deck_for({"deckIds": [120023, 210021]}, rng)
	assert_eq(fixed_items.monsters, ["120023"])
	assert_eq(fixed_items.items, ["210021"])
	session.free()


# dup-ok: focused encounter test repeats shared deck checks
func test_c4_ember_pool_mixes_factions_and_limits_equipment() -> void:
	var session := _session_with_campaign()
	var node: Dictionary = {}
	for candidate in session.nodes():
		if str(candidate.get("id", "")) == "c4":
			node = candidate
	assert_false(node.is_empty(), "campaign defines c4")
	assert_true(node.get("deckIds", []).is_empty(), "c4 keeps a seeded Ember Colossus pool")
	var ember_choice: Dictionary = {}
	for choice in node.get("bossChoices", []):
		if str(choice.get("enemyName", "")) == "Ember Colossus":
			ember_choice = choice
	assert_false(ember_choice.is_empty(), "c4 offers Ember Colossus")
	var ember_node := _choice_node(session, node, ember_choice)
	assert_eq(str(ember_node.get("enemyName", "")), "Ember Colossus")
	var pool: Dictionary = ember_node.get("pool", {})
	var allowed: Array = []
	var war_count := 0
	var other_factions := {}
	for raw_id in pool.get("monsterIds", []):
		var id := Session.card_id(raw_id)
		allowed.append(id)
		var card: Dictionary = session.cards[id]
		assert_eq(str(card.get("type", "")), "monster", "c4 Ember candidate %s is a monster" % id)
		assert_ne(int(card.get("flags", 1)), 0, "c4 Ember candidate %s is drawable" % id)
		assert_false(bool(card.get("token", false)), "c4 Ember candidate %s is not a token" % id)
		assert_false(bool(card.get("bossOnly", false)), "c4 Ember candidate %s is not bossOnly" % id)
		assert_false(bool(card.get("elite", false)), "c4 Ember candidate %s is not elite" % id)
		if "war" in card.get("kind_list", []):
			war_count += 1
		else:
			for kind in card.get("kind_list", []):
				other_factions[str(kind)] = true
	assert_eq(allowed.size(), 12, "c4 Ember authors twelve candidates")
	assert_eq(war_count, 6, "half the c4 Ember candidates stay War")
	assert_eq(other_factions.keys().size(), 4, "other c4 Ember candidates cover the four other factions")
	assert_eq(int(pool.get("size", 0)), 7, "c4 Ember fields seven guards per battle")
	var seen_other := {}
	for seed_value in range(40):
		var rng := RandomNumberGenerator.new()
		rng.seed = 500 + seed_value * 131
		var deck: Dictionary = session.enemy_deck_for(ember_node, rng)
		assert_eq(deck.monsters.size(), int(pool.size))
		var deck_war := 0
		for id in deck.monsters:
			assert_true(id in allowed, "c4 Ember monster %s comes from monsterIds" % id)
			var deck_card: Dictionary = session.cards[id]
			assert_false(bool(deck_card.get("token", false)), "c4 Ember monster %s is not a token" % id)
			assert_false(bool(deck_card.get("bossOnly", false)), "c4 Ember monster %s is not bossOnly" % id)
			assert_false(bool(deck_card.get("elite", false)), "c4 Ember monster %s is not elite" % id)
			assert_ne(int(deck_card.get("flags", 1)), 0, "c4 Ember monster %s is drawable" % id)
			if "war" in deck_card.get("kind_list", []):
				deck_war += 1
			else:
				seen_other[id] = true
		assert_gt(deck_war, 0, "every c4 Ember deck keeps at least one War guard")
		assert_lt(deck_war, deck.monsters.size(), "every c4 Ember deck brings at least one other faction")
		assert_eq(deck.items.size(), 4, "c4 Ember fields four items")
		for id in deck.items:
			var item: Dictionary = session.cards[id]
			assert_false(bool(item.get("elite", false)), "c4 Ember item %s is not elite" % id)
			assert_ne(int(item.get("flags", 1)), 0, "c4 Ember item %s is drawable" % id)
			assert_lte(int(item.get("level", 1)), 1, "c4 Ember items are level 1")
			assert_lte(int(item.get("cost", 0)), 3, "c4 Ember items cost at most 3")
			assert_lte(int(item.get("score", 0)), 210, "c4 Ember items stay at score 210 or lower")
			assert_true(Session.item_fits_kinds(item, ["war"]), "c4 Ember items fit War or neutral")
			var fits_guard := false
			for guard_id in allowed:
				if Session.item_fits_kinds(item, session.cards[guard_id].get("kind_list", [])):
					fits_guard = true
					break
			assert_true(fits_guard, "c4 Ember item %s fits at least one c4 Ember guard" % id)
	assert_eq(seen_other.size(), 6, "the seeded draw uses every non-War candidate")
	session.free()


# dup-ok: focused encounter test repeats shared deck checks
func test_c4_lazydragon_matches_ember_deck_shape() -> void:
	var session := _session_with_campaign()
	var node: Dictionary = {}
	for candidate in session.nodes():
		if str(candidate.get("id", "")) == "c4":
			node = candidate
	assert_false(node.is_empty(), "campaign defines c4")
	var ember_pool: Dictionary = node.get("pool", {})
	assert_eq(int(ember_pool.get("size", 0)), 7, "Ember Colossus fields seven creatures")
	assert_eq(int(ember_pool.get("itemCount", 0)), 4, "Ember Colossus fields four items")
	var lazydragon_choice: Dictionary = {}
	for choice in node.get("bossChoices", []):
		if str(choice.get("enemyName", "")) == "Lazydragon":
			lazydragon_choice = choice
	assert_false(lazydragon_choice.is_empty(), "c4 offers Lazydragon")
	var boss_deck: Dictionary = lazydragon_choice.get("bossDeck", {})
	assert_eq(int(boss_deck.get("maxMonsters", 0)), 7, "Lazydragon matches Ember Colossus with seven creatures")
	assert_eq(int(boss_deck.get("supportValueBudget", 0)), 800, "Lazydragon budget fills four support slots")
	var raw_items: Array = boss_deck.get("items", [])
	assert_eq(raw_items.size(), 4, "Lazydragon matches Ember Colossus with four items")
	var support_scores: Array = []
	for raw_id in boss_deck.get("supportMonsterIds", []):
		var support_card: Dictionary = session.cards.get(Session.card_id(raw_id), {})
		assert_false(support_card.is_empty(), "Lazydragon support %s exists" % Session.card_id(raw_id))
		assert_eq(str(support_card.get("type", "")), "monster", "Lazydragon support %s is a monster" % Session.card_id(raw_id))
		support_scores.append(int(support_card.get("score", 0)))
	support_scores.sort()
	support_scores.reverse()
	assert_eq(support_scores.size(), 15, "Lazydragon authors fifteen support candidates")
	var top_four := 0
	for i in range(mini(4, support_scores.size())):
		assert_lte(int(support_scores[i]), int(boss_deck.get("supportValueBudget", 0)), "each support fits the budget")
		top_four += int(support_scores[i])
	assert_lte(top_four, int(boss_deck.get("supportValueBudget", 0)), "Lazydragon budget fits its four highest supports")
	var expected_items: Array = []
	for raw_id in raw_items:
		var id := Session.card_id(raw_id)
		expected_items.append(id)
		var item: Dictionary = session.cards.get(id, {})
		assert_false(item.is_empty(), "Lazydragon item %s exists" % id)
		assert_true(str(item.get("type", "")) in ["equip", "armor"], "Lazydragon item %s is equipment" % id)
		assert_false(bool(item.get("elite", false)), "Lazydragon item %s is not elite" % id)
		assert_lte(int(item.get("level", 1)), 1, "Lazydragon item %s is level 1" % id)
		assert_lte(int(item.get("cost", 0)), 3, "Lazydragon item %s costs at most 3" % id)
		assert_lte(int(item.get("score", 0)), 210, "Lazydragon item %s stays at score 210 or lower" % id)
		assert_true(Session.item_fits_kinds(item, ["fortune"]), "Lazydragon item %s fits Fortune or neutral" % id)
	var resolved := _choice_node(session, node, lazydragon_choice)
	for seed_value in range(24):
		var rng := RandomNumberGenerator.new()
		rng.seed = 9100 + seed_value * 113
		var deck: Dictionary = session.enemy_deck_for(resolved, rng)
		assert_eq(deck.monsters.size(), 7, "every Lazydragon deck fields seven creatures")
		assert_eq(deck.items, expected_items, "every Lazydragon deck keeps its four items")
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
			if not pool.is_empty() and not node.has("bossChoices"):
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

func test_w5_boss_choices_use_fixed_decks_and_powers() -> void:
	var session := _session_with_campaign()
	var nodes: Array = session.nodes()
	var w5_index := -1
	for index in range(nodes.size()):
		if str(nodes[index].get("id", "")) == "w5":
			w5_index = index
	assert_gte(w5_index, 0, "campaign defines w5")
	var w5: Dictionary = nodes[w5_index]
	assert_false(w5.has("pool"), "w5 must not have a random pool")
	assert_false(w5.has("power"), "w5 top-level node has no scripted power")
	assert_eq(str(w5.get("enemyName", "")), "Hollow King")
	var expected_monsters: Array = ["120134", "120074", "120064", "120104", "120054", "120044", "120014", "120024"]
	var hollow_ids: Array = []
	for raw_id in w5.get("deckIds", []):
		hollow_ids.append(Session.card_id(raw_id))
	assert_eq(hollow_ids, expected_monsters + ["22011"], "Hollow King keeps his fixed deck and Monk Armor")
	var choices: Array = w5.get("bossChoices", [])
	assert_eq(choices.size(), 2, "w5 seeds two possible bosses")
	assert_eq(str(choices[0].get("enemyName", "")), "Hollow King")
	var boarlord: Dictionary = choices[1]
	assert_eq(str(boarlord.get("enemyName", "")), "Boarlord Gruff")
	assert_eq(str(boarlord.get("bossTitle", "")), "BOSS — Lord of the War-Camp")
	assert_eq(str(boarlord.get("power", {}).get("id", "")), "muster", "Boarlord brings Muster")
	assert_eq(str(boarlord.get("power", {}).get("name", "")), "Muster")
	var expected_boar: Array = ["140014", "140024", "140024", "140044", "140054", "140074", "140104", "150184"]
	var authored_boar: Array = []
	for raw_id in boarlord.get("deckIds", []):
		authored_boar.append(Session.card_id(raw_id))
	assert_eq(authored_boar, expected_boar + ["240011"], "Boarlord keeps his fixed deck and Plain Clothes")
	var hollow_node := _choice_node(session, w5, choices[0])
	var boar_node := _choice_node(session, w5, boarlord)
	assert_false(hollow_node.has("power"), "Hollow King has no scripted power")
	assert_eq(str(boar_node.get("power", {}).get("id", "")), "muster")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var hollow_deck: Dictionary = session.enemy_deck_for(hollow_node, rng)
	assert_eq(hollow_deck.monsters, expected_monsters)
	assert_eq(hollow_deck.items, ["22011"])
	var boar_deck: Dictionary = session.enemy_deck_for(boar_node, rng)
	assert_eq(boar_deck.monsters, expected_boar)
	assert_eq(boar_deck.items, ["240011"])
	for id in hollow_deck.monsters:
		var card: Dictionary = session.cards[id]
		assert_eq(str(card.get("type", "")), "monster")
		assert_true("fortune" in card.get("kind_list", []))
	for id in boar_deck.monsters:
		var card: Dictionary = session.cards[id]
		assert_eq(str(card.get("type", "")), "monster")
		assert_eq(int(card.get("level", 0)), 4, "Boarlord fields level-4 monsters")
	session.free()


func test_w4_vanguard_is_fixed_muster_elite() -> void:
	var session := _session_with_campaign()
	var w4_index := _node_index(session, "w4")
	assert_gte(w4_index, 0, "w4 exists")
	var w4: Dictionary = session.nodes()[w4_index]
	assert_eq(str(w4.get("type", "")), "elite", "w4 is an elite node")
	assert_eq(str(w4.get("name", "")), "Boarlord's Camp", "w4 keeps the camp name")
	assert_eq(str(w4.get("icon", "")), "🛡️", "w4 restores the elite icon")
	assert_false(w4.has("pool"), "w4 must not have a random pool")
	assert_eq(str(w4.get("enemyName", "")), "Boarlord's Vanguard")
	assert_eq(str(w4.get("power", {}).get("id", "")), "muster", "w4 vanguard brings Muster")
	assert_eq(str(w4.get("power", {}).get("name", "")), "Muster")
	var expected: Array = ["140014", "140024", "140024", "140044", "140054", "140074", "140104", "150184"]
	var authored: Array = []
	for raw_id in w4.get("deckIds", []):
		authored.append(Session.card_id(raw_id))
	assert_eq(authored, expected)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var deck: Dictionary = session.enemy_deck_for(w4, rng)
	assert_eq(deck.monsters, expected)
	assert_true(deck.items.is_empty(), "w4 fixed deck has no items")
	var back := 0
	for id in deck.monsters:
		var card: Dictionary = session.cards[id]
		assert_eq(str(card.get("type", "")), "monster")
		assert_eq(int(card.get("level", 0)), 4, "w4 fields level-4 monsters")
		if _can_attack_from_back(card):
			back += 1
	assert_gte(back, 3, "w4 keeps at least three back-row attackers")
	session.free()


func test_c5_boss_uses_fixed_verdant_deck_and_overgrowth() -> void:
	var session := _session_with_campaign()
	var nodes: Array = session.nodes()
	var c5_index := -1
	for index in range(nodes.size()):
		if str(nodes[index].get("id", "")) == "c5":
			c5_index = index
	assert_gte(c5_index, 0)
	var c5: Dictionary = nodes[c5_index]
	assert_false(c5.has("pool"), "c5 must not have a random pool")
	assert_eq(str(c5.get("enemyName", "")), "Verdant Tyrant")
	assert_eq(str(c5.get("power", {}).get("id", "")), "overgrowth")
	var expected_monsters: Array = ["140024", "150184", "140034", "140044", "140154", "140174", "140164", "140184"]
	var expected_items: Array = ["240272", "340292", "340232"]
	var authored: Array = []
	for raw_id in c5.get("deckIds", []):
		authored.append(Session.card_id(raw_id))
	assert_eq(authored, expected_monsters + expected_items)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var deck: Dictionary = session.enemy_deck_for(c5, rng)
	assert_eq(deck.monsters, expected_monsters)
	assert_eq(deck.items, expected_items)
	for id in deck.monsters:
		var card: Dictionary = session.cards[id]
		assert_eq(str(card.get("type", "")), "monster")
		assert_true("nature" in card.get("kind_list", []) or "chaos" in card.get("kind_list", []))
	session.free()


func test_tier_modifiers_apply_by_node_type_powers_and_crystals() -> void:
	var session := _session_with_campaign()
	var c4_seeds := {}
	for seed_value in range(1, 256):
		session.run = {
			"seed": seed_value, "node": 8, "deck": {"monsters": [], "items": []},
			"boons": {}, "tier": 0, "help": {},
		}
		var resolved: Dictionary = session.current_node()
		c4_seeds[str(resolved.get("enemyName", ""))] = seed_value
		if c4_seeds.has("Ember Colossus") and c4_seeds.has("Lazydragon"):
			break
	assert_true(c4_seeds.has("Ember Colossus"), "c4 can resolve Ember Colossus")
	assert_true(c4_seeds.has("Lazydragon"), "c4 can resolve Lazydragon")
	var w5_seeds := {}
	for seed_value in range(1, 256):
		session.run = {
			"seed": seed_value, "node": 4, "deck": {"monsters": [], "items": []},
			"boons": {}, "tier": 0, "help": {},
		}
		var w5_resolved: Dictionary = session.current_node()
		w5_seeds[str(w5_resolved.get("enemyName", ""))] = seed_value
		if w5_seeds.has("Hollow King") and w5_seeds.has("Boarlord Gruff"):
			break
	assert_true(w5_seeds.has("Hollow King"), "w5 can resolve Hollow King")
	assert_true(w5_seeds.has("Boarlord Gruff"), "w5 can resolve Boarlord Gruff")
	session.run = {
		"seed": 42, "node": 3, "deck": {"monsters": [], "items": []},
		"boons": {}, "tier": 0, "help": {},
	}
	var base: Dictionary = session.encounter({})
	assert_eq(int(base.enemy_hp_bonus), 0)
	assert_eq(int(base.player_crystal_penalty), 0)
	session.run["node"] = 8  # c4 elite, seeded choice
	session.run["seed"] = int(c4_seeds["Lazydragon"])
	session.run["tier"] = 1
	var elite_t1: Dictionary = session.encounter({})
	assert_eq(int(elite_t1.enemy_hp_bonus), 1)
	assert_eq(str(elite_t1.enemy_power.get("id", "")), "plunder")
	assert_false(elite_t1.enemy_power.has("round_shift"))
	session.run["seed"] = int(c4_seeds["Ember Colossus"])
	var ember_t1: Dictionary = session.encounter({})
	assert_eq(int(ember_t1.enemy_hp_bonus), 1)
	assert_eq(str(ember_t1.enemy_power.get("id", "")), "flamewave")
	assert_false(ember_t1.enemy_power.has("round_shift"))
	session.run["node"] = 4  # w5 boss, seeded choice
	session.run["seed"] = int(w5_seeds["Hollow King"])
	session.run["tier"] = 2
	var boss_t2: Dictionary = session.encounter({})
	assert_eq(int(boss_t2.enemy_hp_bonus), 1)
	assert_true(boss_t2.enemy_power.is_empty(), "w5 Hollow King has no scripted power at tier 2")
	session.run["tier"] = 3
	var boss_t3: Dictionary = session.encounter({})
	assert_eq(int(boss_t3.enemy_hp_bonus), 1)
	assert_true(boss_t3.enemy_power.is_empty(), "w5 Hollow King stays power-free at tier 3")
	assert_eq(int(boss_t3.player_crystal_penalty), 0)
	session.run["node"] = 0  # w1 skirmish
	var skirmish_t3: Dictionary = session.encounter({})
	assert_eq(int(skirmish_t3.enemy_hp_bonus), 0, "tier 3 skirmishes keep their base HP")
	assert_eq(int(skirmish_t3.player_crystal_penalty), 0)
	session.run["node"] = 3  # w4 elite, fixed vanguard
	session.run["seed"] = 42
	session.run["tier"] = 2
	var w4_t2: Dictionary = session.encounter({})
	assert_eq(int(w4_t2.enemy_hp_bonus), 1, "w4 elite gets elite HP at tier 2")
	assert_eq(str(w4_t2.enemy_power.get("id", "")), "muster", "w4 keeps Muster at tier 2")
	session.run["node"] = 4
	session.run["seed"] = int(w5_seeds["Hollow King"])
	session.run["tier"] = 4
	var boss_t4: Dictionary = session.encounter({})
	assert_eq(int(boss_t4.enemy_hp_bonus), 1)
	assert_true(boss_t4.enemy_power.is_empty(), "w5 Hollow King stays power-free at tier 4")
	assert_eq(int(boss_t4.player_crystal_penalty), 1)
	session.run["node"] = 0
	session.run["tier"] = 5
	var skirmish: Dictionary = session.encounter({})
	assert_eq(int(skirmish.enemy_hp_bonus), 1, "tier 5 gives skirmish creatures +1 HP too")
	assert_eq(int(skirmish.player_crystal_penalty), 1)
	session.run["node"] = 4
	session.run["seed"] = int(w5_seeds["Hollow King"])
	session.run["help"] = {"crystal": true, "rest": false}
	var boss_t5: Dictionary = session.encounter({})
	assert_eq(int(boss_t5.enemy_hp_bonus), 1)
	assert_true(boss_t5.enemy_power.is_empty(), "w5 Hollow King has no scripted power at tier 5")
	assert_eq(int(boss_t5.player_crystal_bonus), 1)
	assert_eq(int(boss_t5.player_crystal_penalty), 1)
	session.run["seed"] = int(w5_seeds["Boarlord Gruff"])
	session.run["tier"] = 2
	var boar_t2: Dictionary = session.encounter({})
	assert_eq(int(boar_t2.enemy_hp_bonus), 1)
	assert_eq(str(boar_t2.enemy_power.get("id", "")), "muster", "w5 Boarlord brings Muster at tier 2")
	assert_false(boar_t2.enemy_power.has("round_shift"), "Muster has no shift at tier 2")
	session.run["tier"] = 5
	var boar_t5: Dictionary = session.encounter({})
	assert_eq(int(boar_t5.enemy_hp_bonus), 1)
	assert_eq(str(boar_t5.enemy_power.get("id", "")), "muster")
	assert_eq(int(boar_t5.enemy_power.get("round_shift", 0)), 1, "Tier 5 shifts Muster")
	assert_eq(int(boar_t5.player_crystal_bonus), 1)
	assert_eq(int(boar_t5.player_crystal_penalty), 1)
	session.run["node"] = 8
	session.run["seed"] = int(c4_seeds["Ember Colossus"])
	var ember_t5: Dictionary = session.encounter({})
	assert_eq(int(ember_t5.enemy_hp_bonus), 1)
	assert_eq(str(ember_t5.enemy_power.get("id", "")), "flamewave")
	assert_eq(int(ember_t5.enemy_power.get("round_shift", 0)), 1)
	session.run["seed"] = int(c4_seeds["Lazydragon"])
	var elite_t5: Dictionary = session.encounter({})
	assert_eq(int(elite_t5.enemy_hp_bonus), 1)
	assert_eq(str(elite_t5.enemy_power.get("id", "")), "plunder")
	assert_eq(int(elite_t5.enemy_power.get("round_shift", 0)), 1)
	session.run["node"] = 17  # s3 elite, passive warding
	var warding_t5: Dictionary = session.encounter({})
	assert_eq(int(warding_t5.enemy_hp_bonus), 1)
	assert_false(warding_t5.enemy_power.has("round_shift"), "passive warding never gains a round shift")
	session.run["node"] = 9  # c5 boss, Verdant Tyrant overgrowth
	var verdant_t5: Dictionary = session.encounter({})
	assert_eq(int(verdant_t5.enemy_hp_bonus), 1)
	assert_eq(str(verdant_t5.enemy_power.get("id", "")), "overgrowth")
	assert_eq(int(verdant_t5.enemy_power.get("round_shift", 0)), 1)
	session.free()


func test_every_encounter_can_attack_from_the_back_row() -> void:
	var session := _session_with_campaign()
	for node in session.nodes():
		var node_id := str(node.get("id", "?"))
		var pool: Dictionary = node.get("pool", {})
		if not pool.is_empty() and pool.has("monsterIds"):
			for raw_id in pool.get("monsterIds", []):
				var entry: Dictionary = session.cards.get(Session.card_id(raw_id), {})
				assert_false(entry.is_empty(), "%s monsterIds entry %s exists" % [node_id, str(raw_id)])
				assert_eq(str(entry.get("type", "")), "monster", "%s monsterIds entry %s is a monster" % [node_id, str(raw_id)])
		var cards := _roster_cards(session, node)
		var back := 0
		for card in cards:
			if _can_attack_from_back(card):
				back += 1
		assert_gte(cards.size(), 1, "%s has a monster roster" % node_id)
		assert_gte(back, 3, "%s needs at least three back-row attackers" % node_id)
		if not pool.is_empty():
			assert_gte(back * 100, cards.size() * 25, "%s needs at least a quarter back-row attackers" % node_id)
		for choice in node.get("bossChoices", []):
			if not choice.has("bossDeck"):
				continue
			var label := "%s/%s" % [node_id, str(choice.get("enemyName", "?"))]
			var resolved := _choice_node(session, node, choice)
			for seed_value in range(8):
				var rng := RandomNumberGenerator.new()
				rng.seed = 4100 + seed_value * 53
				var deck: Dictionary = session.enemy_deck_for(resolved, rng)
				var deck_cards: Array = []
				var deck_back := 0
				for raw_id in deck.monsters:
					var card: Dictionary = session.cards[str(raw_id)]
					deck_cards.append(card)
					if _can_attack_from_back(card):
						deck_back += 1
				assert_gte(deck_cards.size(), 4, "%s fields core plus support" % label)
				assert_gte(deck_back, 2, "%s keeps at least two back-row attackers" % label)
				assert_gte(deck_back * 100, deck_cards.size() * 25, "%s keeps a quarter back-row attackers" % label)
	session.free()


func test_area_rosters_mix_extra_factions() -> void:
	var session := _session_with_campaign()
	var cores := {
		"w4": "nature", "c3": "chaos", "c4": "war",
		"e1": "war", "e2": "war", "e3": "war", "e4": "war",
	}
	for node in session.nodes():
		var node_id := str(node.get("id", "?"))
		if not cores.has(node_id):
			continue
		var core := str(cores[node_id])
		var kinds := {}
		var extra_back := false
		for card in _roster_cards(session, node):
			var back := _can_attack_from_back(card)
			for kind in card.get("kind_list", []):
				kinds[str(kind)] = true
				if str(kind) != core and back:
					extra_back = true
		assert_gte(kinds.keys().size(), 2, "%s mixes monsters from extra factions" % node_id)
		assert_true(kinds.has(core), "%s keeps its %s core" % [node_id, core])
		assert_true(extra_back, "%s has an extra-faction back-row attacker" % node_id)
	var e5: Dictionary = session.nodes()[_node_index(session, "e5")]
	var e5_kinds := {}
	var e5_back_kinds := {}
	for card in _roster_cards(session, e5):
		for kind in card.get("kind_list", []):
			e5_kinds[str(kind)] = true
			if _can_attack_from_back(card):
				e5_back_kinds[str(kind)] = true
	assert_eq(e5_kinds.keys().size(), 4, "e5 mixes monsters from four factions")
	assert_true(e5_kinds.has("balance"), "e5 keeps its Balance boss core")
	assert_true(e5_back_kinds.has("balance"), "e5 back-row attackers are Balance casters")
	session.free()


func test_removed_broken_gear_cards_stay_deleted() -> void:
	var session := _session_with_campaign()
	var removed := [
		"310222", "320222", "330222", "340222", "350222", "360222",
		"310072", "320072", "340072", "350072", "360072",
		"310312", "320312", "330312", "340312", "350312",
		"310272", "320272", "340272", "350272", "360272",
		"310302", "320302", "330302", "340302", "350302", "360302",
		"210281", "210282", "230281", "230282", "240281", "240282", "260281", "260282",
	]
	assert_eq(removed.size(), 35, "the removal list covers all 35 broken cards")
	for card_id in removed:
		assert_false(session.cards.has(str(card_id)), "removed card %s stays out of data" % str(card_id))
	assert_eq(session.cards.size(), 1322, "cards.json holds 1,322 cards after removal")
	session.free()


func test_level_5_to_8_monsters_and_old_boss_cards_are_removed() -> void:
	var session := _session_with_campaign()
	for card in session.cards.values():
		assert_lte(int(card.get("level", 1)), 4, "card %s stays at level 4 or lower" % str(card.get("id", "")))
	for removed_id in ["110095", "120098", "130158", "140155", "150148", "149018"]:
		assert_false(session.cards.has(removed_id), "removed high-level card %s is gone" % removed_id)
	var e5: Dictionary = {}
	for node in session.nodes():
		if str(node.get("id", "")) == "e5":
			e5 = node
	assert_false(e5.is_empty(), "campaign keeps e5 as Shadow Sovereign's node")
	var e5_monsters: Array = []
	for raw_id in e5.get("deckIds", []):
		var id := Session.card_id(raw_id)
		if str(session.cards[id].get("type", "")) == "monster":
			e5_monsters.append(id)
	assert_true("140154" in e5_monsters, "e5 uses the level-4 Kingmushrhum copy")
	assert_false("140155" in e5_monsters, "e5 no longer uses the removed level-5 copy")
	session.free()


# dup-ok: focused encounter test repeats shared pool checks
func test_boss_cards_are_boss_only_and_excluded_from_pools() -> void:
	var session := _session_with_campaign()
	var expected := {
		"110124": "Kamicron", "130064": "Frosty", "130114": "Murble", "130194": "Fishmon",
		"110094": "Red Dragon", "120094": "Lazydragon", "130154": "Archmage", "150144": "Blue Dragon",
	}
	for card_id in expected:
		var card: Dictionary = session.cards.get(str(card_id), {})
		assert_false(card.is_empty(), "boss card %s exists" % str(card_id))
		assert_eq(str(card.get("name", "")), str(expected[card_id]))
		assert_true(bool(card.get("bossOnly", false)), "%s is marked bossOnly" % str(card_id))
		assert_false(EncounterBuilder._is_pool_drawable(card), "%s cannot enter a random pool" % str(card_id))
		assert_false(
			EncounterBuilder._pool_monster_fits(card, {"monsterIds": [int(card_id)]}),
			"%s stays out even when allowlisted" % str(card_id)
		)
	var player_copies := {"Red Dragon": "110091", "Blue Dragon": "150141", "Lazydragon": "120091", "Archmage": "130151"}
	for boss_name in player_copies:
		var enemy_copies := 0
		for card in session.cards.values():
			if str(card.get("pool", "")) != "enemy" or str(card.get("name", "")) != str(boss_name):
				continue
			enemy_copies += 1
			assert_true(bool(card.get("bossOnly", false)), "every enemy %s copy is bossOnly" % str(boss_name))
		assert_eq(enemy_copies, 3, "%s keeps its three enemy copies (levels 2-4)" % str(boss_name))
		var player_copy: Dictionary = session.cards[str(player_copies[boss_name])]
		assert_eq(str(player_copy.get("pool", "")), "player", "%s keeps its player copy" % str(boss_name))
		assert_false(bool(player_copy.get("bossOnly", false)), "%s player copy stays draftable" % str(boss_name))
	session.free()


## Elite-reserved cards stay out of random pools, but authored elite content
## uses them: e4 elites field both L4 eagles, s4 final boss Vex keeps Aeon L4
## and the reserved Fortune equipment, and s3 Blue Dragon fields Staff of Flight.
# dup-ok: focused encounter test repeats shared pool checks
func test_elite_cards_are_reserved_for_elite_encounters() -> void:
	var session := _session_with_campaign()
	var expected := {"110074": "Hexed Admiral", "110194": "Eagle Archer", "150154": "Aeon"}
	for card_id in expected:
		var card: Dictionary = session.cards.get(str(card_id), {})
		assert_false(card.is_empty(), "elite card %s exists" % str(card_id))
		assert_eq(str(card.get("name", "")), str(expected[card_id]))
		assert_true(bool(card.get("elite", false)), "%s is marked elite" % str(card_id))
		assert_eq(int(card.get("level", 0)), 4, "%s is level 4" % str(card_id))
		assert_false(EncounterBuilder._is_pool_drawable(card), "%s cannot enter a random pool" % str(card_id))
		assert_false(
			EncounterBuilder._pool_monster_fits(card, {"monsterIds": [int(card_id)]}),
			"%s stays out even when allowlisted" % str(card_id)
		)
	for normal_id in ["110073", "110193", "150153"]:
		assert_false(bool(session.cards[normal_id].get("elite", false)), "normal L3 %s is not elite" % normal_id)
	var elite_items := ["220172", "220252", "320022", "320242", "320301", "350252"]
	for item_id in elite_items:
		var item: Dictionary = session.cards.get(str(item_id), {})
		assert_false(item.is_empty(), "elite equipment %s exists" % str(item_id))
		assert_true(bool(item.get("elite", false)), "%s is marked elite" % str(item_id))
		assert_false(EncounterBuilder._is_pool_drawable(item), "%s cannot enter a random pool" % str(item_id))
		assert_false(
			EncounterBuilder._pool_item_fits(item, {"kinds": item.get("kind_list", []), "itemMaxLevel": 99, "itemMaxCost": 99}),
			"%s stays out of random item pools" % str(item_id)
		)
	var s4_ids := _elite_id_list(session.nodes()[_node_index(session, "s4")].get("deckIds", []))
	assert_true("150154" in s4_ids, "s4 final boss deck includes Aeon L4")
	for item_id in ["220172", "220252", "320022", "320242", "320301"]:
		assert_true(str(item_id) in s4_ids, "s4 final boss deck includes reserved item %s" % str(item_id))
	var s3: Dictionary = session.nodes()[_node_index(session, "s3")]
	var saw_blue_dragon := false
	for choice in s3.get("bossChoices", []):
		if str(choice.get("enemyName", "")) == "Blue Dragon":
			saw_blue_dragon = true
			var boss_items := _elite_id_list(choice.get("bossDeck", {}).get("items", []))
			assert_true("350252" in boss_items, "s3 Blue Dragon fields Staff of Flight")
	assert_true(saw_blue_dragon, "s3 has its Blue Dragon choice")
	var e4: Dictionary = session.nodes()[_node_index(session, "e4")]
	for choice in e4.get("bossChoices", []):
		if str(choice.get("enemyName", "")) in ["Kamicron", "Red Dragon"]:
			var boss_deck: Dictionary = choice.get("bossDeck", {})
			var ids := _elite_id_list(boss_deck.get("eliteCore", []))
			assert_true("110074" in ids, "%s fields Hexed Admiral L4" % str(choice.get("enemyName", "")))
			assert_true("110194" in ids, "%s fields Eagle Archer L4" % str(choice.get("enemyName", "")))
			if str(choice.get("enemyName", "")) == "Red Dragon":
				assert_eq(int(boss_deck.get("supportValueBudget", 0)), 500, "Red Dragon support budget is 500")
				assert_eq(int(boss_deck.get("maxMonsters", 0)), 7, "Red Dragon fields up to 7 creatures")
				var red_items := _elite_id_list(boss_deck.get("items", []))
				assert_true(red_items.is_empty(), "Red Dragon keeps no items")
				var red_support := _elite_id_list(boss_deck.get("supportMonsterIds", []))
				assert_eq(red_support.size(), 27, "Red Dragon uses the expanded 27-card War support pool")
				for support_id in ["110084", "110154", "110104", "110184"]:
					assert_true(support_id in red_support, "Red Dragon support pool includes L4 %s" % support_id)
				assert_false("110074" in red_support or "110194" in red_support, "Red Dragon support pool keeps elite cards out")
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var support_probe := {
		"id": "elite_support_probe", "type": "elite",
		"bossDeck": {
			"bossId": 110124, "eliteCore": [110193],
			"supportMonsterIds": [150154, 150153], "supportValueBudget": 1000,
			"maxMonsters": 4, "items": [],
		},
	}
	var probe_deck: Dictionary = session.enemy_deck_for(support_probe, rng)
	assert_false("150154" in probe_deck.monsters, "elite card stays out of boss support draws")
	assert_true("150153" in probe_deck.monsters, "non-elite support still draws")
	session.free()


func _elite_id_list(raw_ids: Array) -> Array:
	var ids: Array = []
	for raw_id in raw_ids:
		ids.append(Session.card_id(raw_id))
	return ids


func test_boss_choices_are_seeded_and_cover_each_variant() -> void:
	var session := _session_with_campaign()
	var nodes: Array = session.nodes()
	var wanted := {
		"w5": ["Hollow King", "Boarlord Gruff"],
		"c4": ["Ember Colossus", "Lazydragon"],
		"e4": ["Flamehide Alpha", "Kamicron", "Red Dragon"],
		"s3": ["Vault Sentinel", "Frosty", "Murble", "Fishmon", "Blue Dragon", "Archmage"],
	}
	var choice_counts := {"w5": 2, "c4": 2, "e4": 3, "s3": 6}
	for node_id in ["w5", "c4", "e4", "s3"]:
		var index := _node_index(session, node_id)
		assert_gte(index, 0, "campaign defines %s" % node_id)
		var raw: Dictionary = nodes[index]
		assert_eq(raw.get("bossChoices", []).size(), int(choice_counts[node_id]), "%s authors boss choices" % node_id)
		var seen := {}
		for seed_value in range(64):
			session.run = {"node": index, "seed": seed_value, "phase": "route", "deck": {"monsters": [], "items": []}}
			var first: Dictionary = session.current_node()
			assert_eq(first, session.current_node(), "%s choice is deterministic" % node_id)
			assert_false(first.has("bossChoices"), "%s resolved node hides the choice list" % node_id)
			var enemy_name := str(first.get("enemyName", ""))
			seen[enemy_name] = true
			var enc: Dictionary = session.encounter({})
			assert_eq(str(enc.get("enemy_name", "")), enemy_name, "%s encounter uses the resolved boss" % node_id)
			var preview: Array = session.enemy_preview().get("cards", [])
			var monsters: Array = enc.get("enemy_deck", {}).get("monsters", [])
			assert_gte(monsters.size(), 3, "%s resolved deck has monsters" % node_id)
			assert_eq(str(preview[0].get("id", "")), str(monsters[0]), "%s scout shows the chosen boss first" % node_id)
			var probe_rng := RandomNumberGenerator.new()
			probe_rng.seed = session.battle_seed(int(session.run.seed), index)
			var raw_deck: Dictionary = session.enemy_deck_for(raw, probe_rng)
			assert_eq(str(raw_deck.monsters[0]), str(monsters[0]), "%s raw node resolves to the chosen boss" % node_id)
		for expected_name in wanted[node_id]:
			assert_true(seen.has(str(expected_name)), "%s variant %s appears across seeds" % [node_id, str(expected_name)])
	session.free()


func test_boss_decks_keep_core_and_budgeted_support() -> void:
	var session := _session_with_campaign()
	for node in session.nodes():
		for choice in node.get("bossChoices", []):
			if not choice.has("bossDeck"):
				continue
			var label := "%s/%s" % [str(node.get("id", "")), str(choice.get("enemyName", ""))]
			var resolved := _choice_node(session, node, choice)
			var boss_deck: Dictionary = choice.bossDeck
			var core: Array = [Session.card_id(boss_deck.bossId)]
			for raw_id in boss_deck.get("eliteCore", []):
				core.append(Session.card_id(raw_id))
			assert_true(bool(session.cards[core[0]].get("bossOnly", false)), "%s boss card is bossOnly" % label)
			var expected_items: Array = []
			for raw_id in boss_deck.get("items", []):
				expected_items.append(Session.card_id(raw_id))
			var signatures := {}
			for seed_value in range(24):
				var rng := RandomNumberGenerator.new()
				rng.seed = 7000 + seed_value * 97
				var deck: Dictionary = session.enemy_deck_for(resolved, rng)
				var monsters: Array = deck.get("monsters", [])
				assert_gte(monsters.size(), core.size() + 1, "%s adds support behind its core" % label)
				assert_lte(monsters.size(), int(boss_deck.get("maxMonsters", 0)), "%s stays under the monster cap" % label)
				for i in range(core.size()):
					assert_eq(str(monsters[i]), str(core[i]), "%s core slot %d stays fixed" % [label, i])
				assert_eq(deck.get("items", []), expected_items, "%s keeps its fixed items" % label)
				var seen := {}
				var support_score := 0
				var back := 0
				var all_kinds: Array = []
				for i in range(monsters.size()):
					var card_id := str(monsters[i])
					assert_false(seen.has(card_id), "%s repeats monster %s" % [label, card_id])
					seen[card_id] = true
					var card: Dictionary = session.cards[card_id]
					assert_eq(str(card.get("type", "")), "monster", "%s card %s is a monster" % [label, card_id])
					if _can_attack_from_back(card):
						back += 1
					for kind in card.get("kind_list", []):
						if not all_kinds.has(kind):
							all_kinds.append(kind)
					if i >= core.size():
						assert_true(_in_authored_support(card_id, boss_deck), "%s support %s is authored" % [label, card_id])
						assert_false(bool(card.get("bossOnly", false)), "%s support excludes bosses" % label)
						support_score += int(card.get("score", 0))
				assert_lte(support_score, int(boss_deck.get("supportValueBudget", 0)), "%s respects its value budget" % label)
				assert_gte(back, 2, "%s keeps back-row attackers" % label)
				assert_gte(back * 100, monsters.size() * 25, "%s keeps a quarter back-row attackers" % label)
				for item_id in deck.items:
					assert_true(
						Session.item_fits_kinds(session.cards[str(item_id)], all_kinds),
						"%s item %s fits its monsters" % [label, str(item_id)]
					)
				signatures[str(monsters)] = true
			assert_gt(signatures.size(), 1, "%s support draw is randomized" % label)
	session.free()


func _node_index(session, node_id: String) -> int:
	var all: Array = session.nodes()
	for index in range(all.size()):
		if str(all[index].get("id", "")) == node_id:
			return index
	return -1


func _choice_node(session, raw: Dictionary, choice: Dictionary) -> Dictionary:
	session.run = {"node": 0, "seed": 0, "deck": {"monsters": [], "items": []}}
	var single: Dictionary = raw.duplicate(true)
	single["bossChoices"] = [choice]
	return EncounterBuilder.new(session).resolve_node(single)


func _in_authored_support(card_id: String, boss_deck: Dictionary) -> bool:
	for raw_id in boss_deck.get("supportMonsterIds", []):
		if Session.card_id(raw_id) == card_id:
			return true
	return false


func _roster_cards(session, node: Dictionary) -> Array:
	var cards: Array = []
	var pool: Dictionary = node.get("pool", {})
	if not pool.is_empty():
		for raw_id in session.cards:
			var card: Dictionary = session.cards[raw_id]
			if EncounterBuilder._pool_monster_fits(card, pool):
				cards.append(card)
	else:
		for raw_id in node.get("deckIds", []):
			var card: Dictionary = session.cards[Session.card_id(raw_id)]
			if str(card.get("type", "")) == "monster":
				cards.append(card)
	return cards


func _can_attack_from_back(card: Dictionary) -> bool:
	for power in card.get("power_list", []):
		if str(power.get("name", "")) in ["ranged", "magic", "reach"] and int(power.get("value", 0)) > 0:
			return true
	return false

func test_power_shift_notes_follow_shiftable_powers() -> void:
	assert_false("toll" in EncounterBuilder.SUPPORTED_POWERS, "toll was removed from supported powers")
	assert_true(EncounterBuilder.supports_round_shift("muster"))
	assert_true(EncounterBuilder.supports_round_shift("overgrowth"))
	assert_false(EncounterBuilder.supports_round_shift("warding"))
	assert_false(EncounterBuilder.supports_round_shift("hunger"), "hunger was removed")
	assert_false(EncounterBuilder.supports_round_shift("toll"), "toll was removed")
	assert_false(EncounterBuilder.supports_round_shift("unknown"))
	assert_eq(EncounterBuilder.power_shift_note("warding", 1, 5), "")
	assert_eq(EncounterBuilder.power_shift_note("bloodlust", 0, 5), "")
	assert_eq(EncounterBuilder.power_shift_note("unknown", 1, 5), "")
	assert_eq(EncounterBuilder.power_shift_note("bloodlust", 1, 3), "Tier 3: Bloodlust starts 1 round earlier.")
	assert_eq(EncounterBuilder.power_shift_note("hunger", 1, 3), "", "removed power has no shift note")
	assert_eq(EncounterBuilder.power_shift_note("toll", 1, 3), "", "removed toll has no shift note")
	assert_eq(EncounterBuilder.power_shift_note("overgrowth", 1, 3), "Tier 3: Overgrowth reaches two Saplings 1 round earlier.")
	assert_eq(EncounterBuilder.power_shift_note("flamewave", 1, 5), "Tier 5: Flame Wave starts 1 round earlier.")
	assert_eq(EncounterBuilder.power_shift_note("plunder", 1, 5), "Tier 5: Plunder starts 1 round earlier.")
	assert_eq(EncounterBuilder.power_shift_note("muster", 2, 5), "Tier 5: Muster starts 2 rounds earlier.")


func test_boss_dossier_lists_every_region_boss_power_tip_and_variant() -> void:
	var session := _session_with_campaign()
	var dossier: Array = session.boss_dossier()
	assert_eq(dossier.size(), 4, "dossier covers all four regions")
	var expected := {
		"act1": {"w4": ["Boarlord's Vanguard"], "w5": ["Hollow King", "Boarlord Gruff"]},
		"act2": {"c4": ["Ember Colossus", "Lazydragon"], "c5": ["Verdant Tyrant"]},
		"act3": {"e4": ["Flamehide Alpha", "Kamicron", "Red Dragon"], "e5": ["Shadow Sovereign"]},
		"act4": {"s3": ["Vault Sentinel", "Frosty", "Murble", "Fishmon", "Blue Dragon", "Archmage"], "s4": ["Fangmaster Vex"]},
	}
	for raw_region in dossier:
		assert_true(raw_region is Dictionary, "region entry is a dictionary")
		var region: Dictionary = raw_region
		var rid := str(region.get("id", ""))
		assert_true(expected.has(rid), "region %s is known" % rid)
		assert_false(str(region.get("name", "")).is_empty(), "%s has a name" % rid)
		var bosses: Array = region.get("bosses", [])
		assert_eq(bosses.size(), expected[rid].size(), "%s lists its elite and boss nodes" % rid)
		for raw_boss in bosses:
			var boss: Dictionary = raw_boss
			var node_id := str(boss.get("node_id", ""))
			assert_true(expected[rid].has(node_id), "%s/%s is a covered node" % [rid, node_id])
			var options: Array = boss.get("options", [])
			assert_eq(options.size(), expected[rid][node_id].size(), "%s/%s lists every authored option" % [rid, node_id])
			assert_eq(int(boss.get("random_count", 0)), options.size(), "%s/%s exposes its option count" % [rid, node_id])
			assert_true(str(boss.get("tier", "")) in ["elite", "boss"], "%s/%s has a tier" % [rid, node_id])
			for index in range(options.size()):
				var option: Dictionary = options[index]
				assert_eq(str(option.get("tier", "")), str(boss.get("tier", "")), "%s/%s option shares its node tier" % [rid, node_id])
				assert_eq(str(option.get("entry_label", "")), str(option.get("type_label", "")), "%s/%s option labels match" % [rid, node_id])
				assert_false(str(option.get("boss_title", "")).contains("SUB-BOSS"), "%s/%s has no sub-boss label" % [rid, node_id])
				if str(boss.get("type", "")) == "elite":
					assert_eq(str(option.get("type_label", "")), "ELITE", "%s/%s is Elite" % [rid, node_id])
					assert_true(str(option.get("boss_title", "")).begins_with("ELITE — "), "%s/%s title is Elite" % [rid, node_id])
				else:
					assert_true(str(option.get("type_label", "")) in ["BOSS", "FINAL BOSS"], "%s/%s stays a boss" % [rid, node_id])
				assert_eq(str(option.get("enemy_name", "")), str(expected[rid][node_id][index]), "%s/%s option order is stable" % [rid, node_id])
				assert_false(str(option.get("boss_title", "")).is_empty(), "%s/%s has a title" % [rid, node_id])
				assert_false(str(option.get("desc", "")).is_empty(), "%s/%s has a description" % [rid, node_id])
				assert_false(str(option.get("deck_summary", "")).is_empty(), "%s/%s has a deck summary" % [rid, node_id])
				assert_false(str(option.get("tip", "")).is_empty(), "%s/%s gives a counter tip" % [rid, node_id])
				var signature: Array = option.get("signature_ids", [])
				assert_gte(signature.size(), 1, "%s/%s shows key cards" % [rid, node_id])
				for raw_id in signature:
					assert_true(session.cards.has(str(raw_id)), "%s/%s key card %s exists" % [rid, node_id, str(raw_id)])
	var act1: Dictionary = dossier[0]
	var act1_bosses: Array = act1.get("bosses", [])
	assert_eq(act1_bosses.size(), 2, "Act I lists its elite and boss")
	var act1_w4: Dictionary = act1_bosses[0]
	var act1_w4_options: Array = act1_w4.get("options", [])
	var vanguard: Dictionary = act1_w4_options[0]
	assert_eq(str(vanguard.get("enemy_name", "")), "Boarlord's Vanguard")
	assert_eq(str(vanguard.get("type_label", "")), "ELITE", "w4 vanguard is an Elite")
	assert_eq(str(vanguard.get("boss_title", "")), "ELITE — Boarlord's Vanguard")
	assert_eq(str(vanguard.get("power", {}).get("id", "")), "muster", "w4 vanguard brings Muster")
	assert_eq(str(vanguard.get("tip", "")), "Clear Beast Whelps fast. A full enemy board turns Muster into +1 attack for every enemy creature.")
	assert_eq(str(vanguard.get("deck_summary", "")), "Fixed deck · 8 creatures + 0 items", "w4 fields its fixed deck with no items")
	var act1_w5: Dictionary = act1_bosses[1]
	var act1_options: Array = act1_w5.get("options", [])
	assert_eq(act1_options.size(), 2, "w5 lists two possible bosses")
	var hollow_king: Dictionary = act1_options[0]
	assert_eq(str(hollow_king.get("enemy_name", "")), "Hollow King")
	assert_eq(str(hollow_king.get("type_label", "")), "BOSS")
	assert_eq(str(hollow_king.get("boss_title", "")), "BOSS — His Hunger Unending")
	var hollow_king_power = hollow_king.get("power", {})
	assert_true(hollow_king_power is Dictionary and hollow_king_power.is_empty(), "Hollow King has no scripted power")
	assert_eq(str(hollow_king.get("tip", "")), "No scripted power: trade cleanly and bring back-row attackers.")
	assert_eq(str(hollow_king.get("deck_summary", "")), "Fixed deck · 8 creatures + 1 item", "Hollow King fields his fixed deck and Monk Armor")
	var boarlord_boss: Dictionary = act1_options[1]
	assert_eq(str(boarlord_boss.get("enemy_name", "")), "Boarlord Gruff")
	assert_eq(str(boarlord_boss.get("type_label", "")), "BOSS")
	assert_eq(str(boarlord_boss.get("boss_title", "")), "BOSS — Lord of the War-Camp")
	assert_true(bool(boarlord_boss.get("is_random", false)), "Boarlord is a random w5 option")
	assert_eq(str(boarlord_boss.get("power", {}).get("id", "")), "muster", "Boarlord brings Muster")
	assert_eq(str(boarlord_boss.get("power", {}).get("name", "")), "Muster")
	assert_eq(str(boarlord_boss.get("tip", "")), "Clear Beast Whelps fast. A full enemy board turns Muster into +1 attack for every enemy creature.")
	assert_eq(str(boarlord_boss.get("deck_summary", "")), "Fixed deck · 8 creatures + 1 item", "Boarlord fields his fixed deck and Plain Clothes")
	assert_eq(str(boarlord_boss.get("signature_ids", [])[0]), "140074", "Boarlord lists Polar Lizard first")
	var act2: Dictionary = dossier[1]
	var act2_bosses: Array = act2.get("bosses", [])
	var act2_c4: Dictionary = act2_bosses[0]
	var act2_c4_options: Array = act2_c4.get("options", [])
	var ember: Dictionary = act2_c4_options[0]
	assert_eq(str(act2_c4.get("tier", "")), "elite", "c4 is in the elite tier")
	assert_eq(str(ember.get("tier", "")), "elite", "default c4 option is in the elite tier")
	assert_eq(str(ember.get("entry_label", "")), "ELITE", "default c4 option uses the ELITE roster label")
	assert_eq(str(ember.get("type_label", "")), "ELITE", "default c4 option uses the ELITE detail label")
	assert_eq(str(ember.get("enemy_name", "")), "Ember Colossus", "c4 default option is Ember Colossus")
	assert_eq(str(ember.get("boss_title", "")), "ELITE — Furnace of War", "Ember Colossus title uses the ELITE label")
	var ember_power: Dictionary = ember.get("power", {})
	assert_eq(str(ember_power.get("id", "")), "flamewave", "Ember Colossus brings flamewave")
	assert_eq(str(ember_power.get("name", "")), "Molten Core")
	assert_eq(str(ember.get("tip", "")), "Keep a spare creature in hand. Armor takes the Flame Wave hit first.")
	assert_true(str(ember.get("deck_summary", "")).begins_with("Seeded pool"), "Ember Colossus deck summary names a seeded pool")
	assert_true(str(ember.get("deck_summary", "")).contains("7 creatures + 4 items"), "Ember Colossus fields 7 creatures and 4 items")
	var lazydragon: Dictionary = act2_c4_options[1]
	var lazydragon_power: Dictionary = lazydragon.get("power", {})
	var lazydragon_signature: Array = lazydragon.get("signature_ids", [])
	assert_true(bool(lazydragon.get("is_random", false)), "Lazydragon is a random c4 option")
	assert_eq(str(lazydragon_power.get("id", "")), "plunder", "Lazydragon shares c4 plunder")
	assert_eq(str(lazydragon_power.get("name", "")), "Hoard Toll")
	assert_eq(str(lazydragon.get("tier", "")), "elite", "Lazydragon is in the elite tier")
	assert_eq(str(lazydragon.get("type_label", "")), "ELITE", "Lazydragon uses the ELITE detail label")
	assert_eq(str(lazydragon.get("boss_title", "")), "ELITE — The Sleeping Hoard", "Lazydragon title uses the ELITE label")
	assert_eq(str(lazydragon_signature[0]), "120094", "Lazydragon dossier lists its boss card first")
	assert_true(str(lazydragon.get("deck_summary", "")).begins_with("Elite deck"), "Lazydragon deck summary names an elite deck")
	assert_eq(str(lazydragon.get("deck_summary", "")), "Elite deck · fixed core 3 · max 7 creatures · support budget 800 · 4 items", "Lazydragon matches Ember Colossus with 7 creatures and 4 items")
	assert_true(bool(session.cards["120094"].get("bossOnly", false)), "Lazydragon boss card is bossOnly")
	var act2_c5: Dictionary = act2_bosses[1]
	var act2_c5_options: Array = act2_c5.get("options", [])
	var verdant: Dictionary = act2_c5_options[0]
	assert_eq(str(verdant.get("enemy_name", "")), "Verdant Tyrant")
	assert_eq(str(verdant.get("type_label", "")), "BOSS")
	assert_eq(str(verdant.get("boss_title", "")), "BOSS — Warden of the Woods")
	var verdant_power: Dictionary = verdant.get("power", {})
	assert_eq(str(verdant_power.get("id", "")), "overgrowth")
	assert_eq(str(verdant_power.get("name", "")), "Overgrowth")
	assert_eq(str(verdant.get("tip", "")), "Kill Saplings as they grow. The Tyrant cannot replace them.")
	assert_true(str(verdant.get("deck_summary", "")).contains("8 creatures"), "c5 uses Verdant Tyrant's fixed deck")
	assert_true(str(verdant.get("deck_summary", "")).contains("3 items"), "c5 fields Verdant Tyrant's three items")
	var act3: Dictionary = dossier[2]
	var act3_bosses: Array = act3.get("bosses", [])
	var act3_e4: Dictionary = act3_bosses[0]
	var act3_e4_options: Array = act3_e4.get("options", [])
	var red_dragon: Dictionary = act3_e4_options[2]
	var red_power: Dictionary = red_dragon.get("power", {})
	var red_signature: Array = red_dragon.get("signature_ids", [])
	assert_eq(str(red_dragon.get("enemy_name", "")), "Red Dragon")
	assert_eq(str(red_power.get("name", "")), "Inferno Roar")
	assert_eq(str(red_signature[0]), "110094")
	var act3_e5: Dictionary = act3_bosses[1]
	var act3_e5_options: Array = act3_e5.get("options", [])
	var shadow: Dictionary = act3_e5_options[0]
	assert_eq(str(shadow.get("enemy_name", "")), "Shadow Sovereign")
	assert_eq(str(shadow.get("type_label", "")), "BOSS", "e5 stays a regular boss")
	assert_eq(str(shadow.get("boss_title", "")), "BOSS — The Road Ends")
	var shadow_power: Dictionary = shadow.get("power", {})
	assert_true(shadow_power.is_empty(), "Shadow Sovereign has no scripted power")
	assert_eq(str(shadow.get("tip", "")), "No scripted power: trade cleanly and bring back-row attackers.")
	var shadow_signature: Array = shadow.get("signature_ids", [])
	assert_true("140154" in shadow_signature, "e5 dossier shows the level-4 Kingmushrhum")
	assert_false("140155" in shadow_signature, "removed level-5 card is absent from the dossier")
	assert_true(str(shadow.get("deck_summary", "")).contains("9 creatures"), "e5 uses Shadow Sovereign's fixed deck")
	var act4: Dictionary = dossier[3]
	var act4_bosses: Array = act4.get("bosses", [])
	var act4_s3: Dictionary = act4_bosses[0]
	var s3_options: Array = act4_s3.get("options", [])
	var blue_dragon: Dictionary = s3_options[4]
	var blue_power: Dictionary = blue_dragon.get("power", {})
	var blue_signature: Array = blue_dragon.get("signature_ids", [])
	var archmage: Dictionary = s3_options[5]
	var archmage_power: Dictionary = archmage.get("power", {})
	var archmage_signature: Array = archmage.get("signature_ids", [])
	assert_eq(str(blue_dragon.get("enemy_name", "")), "Blue Dragon")
	assert_eq(str(blue_power.get("name", "")), "Storm Ward")
	assert_eq(str(blue_signature[0]), "150144")
	assert_true(str(blue_dragon.get("deck_summary", "")).contains("1 item"), "Blue Dragon deck summary uses singular item")
	assert_false(str(blue_dragon.get("deck_summary", "")).contains("1 items"), "Blue Dragon deck summary has no broken plural")
	assert_eq(str(archmage.get("enemy_name", "")), "Archmage")
	assert_eq(str(archmage_power.get("name", "")), "Arcane Ward")
	assert_eq(str(archmage_signature[0]), "130154")
	var act4_s4: Dictionary = act4_bosses[1]
	var s4_options: Array = act4_s4.get("options", [])
	var final_option: Dictionary = s4_options[0]
	var final_signature: Array = final_option.get("signature_ids", [])
	assert_eq(str(final_option.get("enemy_name", "")), "Fangmaster Vex")
	assert_eq(str(final_option.get("type_label", "")), "FINAL BOSS", "s4 final option uses the FINAL BOSS label")
	assert_eq(str(final_option.get("boss_title", "")), "FINAL BOSS — The Road Ends")
	var final_power: Dictionary = final_option.get("power", {})
	assert_eq(str(final_power.get("id", "")), "plunder", "Vex final boss keeps Plunder")
	assert_eq(str(final_power.get("name", "")), "Plunder")
	assert_eq(str(final_option.get("tip", "")), "Play on curve before your crystals drain. Cheap cards win the ramp race.")
	assert_true("150154" in final_signature, "final boss dossier shows Aeon L4")
	assert_false("140154" in final_signature, "Shadow Sovereign card is no longer in the final dossier")
	assert_true(str(final_option.get("deck_summary", "")).contains("11 creatures"), "final boss uses Vex's fixed deck")
	assert_true(str(final_option.get("deck_summary", "")).contains("5 items"), "final boss deck summary counts Vex's items")
	session.free()
