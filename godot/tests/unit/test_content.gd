extends "res://tests/support/content_test.gd"

## Content loader + encounter validation coverage.

const BattleContent = preload("res://scripts/core/battle_content.gd")
const ContentLoader = preload("res://scripts/core/content_loader.gd")
const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")

func test_content_loader_rejects_bad_files_shapes_and_ids() -> void:
	assert_false(ContentLoader.read_json("res://missing_test_file.json").ok)
	var path := "user://coverage_bad_json.json"
	_write_file(path, "12")
	assert_false(ContentLoader.read_json(path).ok)
	assert_false(
		ContentLoader.load_game_content(path, "res://data/battle_setup.json").ok
	)
	var bad_payloads := [
		JSON.stringify({"cards": "not-an-array"}),
		JSON.stringify({"cards": [false]}),
		JSON.stringify({"cards": [{"id": ""}]}),
		JSON.stringify({"cards": [
			{"id": "duplicate", "pool": "player"},
			{"id": "duplicate", "pool": "enemy"},
		]}),
		JSON.stringify({"cards": [{"id": "nopool"}]}),
	]
	for payload in bad_payloads:
		_write_file(path, str(payload))
		assert_false(
			ContentLoader.load_game_content(path, "res://data/battle_setup.json").ok,
			str(payload)
		)
	assert_false(
		ContentLoader.load_game_content(
			"res://missing_cards.json", "res://data/battle_setup.json"
		).ok
	)
	assert_false(
		ContentLoader.load_game_content(
			"res://data/cards.json", "res://missing_setup.json"
		).ok
	)
	assert_true(
		ContentLoader.load_game_content(
			"res://data/cards.json", "res://data/battle_setup.json"
		).ok
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_deck_wipeout_encounter_wiring() -> void:
	# The committed encounter must be deck-wipeout shaped: both decks filled
	# with the right card types and a positive round cap.
	assert_eq(str(setup.get("win_condition", "")), "deck_wipeout")
	assert_true(int(setup.get("max_rounds", 0)) > 0)
	for side in ["player_deck", "enemy_deck"]:
		var deck: Dictionary = setup[side]
		assert_true((deck["monsters"] as Array).size() >= 4, "%s needs monsters" % side)
		for card_id in deck["monsters"]:
			assert_eq(str(cards[str(card_id)].type), "monster")
		for card_id in deck["items"]:
			assert_true(str(cards[str(card_id)].type) != "monster")


func test_player_deck_must_use_player_pool() -> void:
	# An enemy-pool card (level > 1 or flags=0) may never fill a player deck.
	var bad_setup = setup.duplicate(true)
	var bad_deck = setup["player_deck"].duplicate(true)
	bad_deck["monsters"] = ["140013"]  # level-3 enemy card
	bad_setup["player_deck"] = bad_deck
	var errors: Array = BattleContent.validate_content(cards, bad_setup)
	assert_true(
		errors.size() >= 1,
		"enemy-pool card in a player deck must fail validation"
	)


func test_scripted_encounter_power_is_declared() -> void:
	var power: Dictionary = setup.get("enemy_power", {})
	assert_false(power.is_empty())
	assert_eq(str(power.get("id", "")), "muster")


func test_card_pool_contains_tokens_and_real_cards() -> void:
	assert_true(cards.has("110011"))  # Triglodite from the card database
	assert_true(cards.has("tok_whelp"))
	var triglodite: Dictionary = cards["110011"]
	assert_eq(str(triglodite.type), "monster")
	assert_true((triglodite.power_list as Array).size() >= 1)
	var whelp_powers := {}
	for power in cards["tok_whelp"].get("power_list", []):
		if power is Dictionary:
			whelp_powers[str(power.get("name", ""))] = int(power.get("value", 0))
	assert_eq(int(whelp_powers.get("melee", 0)), 2, "Beast Whelp has Melee 2")
	assert_true(whelp_powers.has("reach"), "Beast Whelp has Reach")


func test_campaign_token_mirror_matches_card_database() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))
	assert_true(parsed is Dictionary, "campaign.json must load")
	if not (parsed is Dictionary):
		return
	var tokens: Dictionary = parsed.get("tokens", {})
	assert_false(tokens.is_empty(), "campaign.json defines token mirrors")
	for key in tokens:
		var token: Dictionary = tokens[key]
		var card_id := str(token.get("id", ""))
		assert_true(cards.has(card_id), "token mirror %s exists in cards.json" % card_id)
		if not cards.has(card_id):
			continue
		var card: Dictionary = cards[card_id]
		assert_eq(str(token.get("name", "")), str(card.get("name", "")), "%s name matches" % card_id)
		assert_eq(int(token.get("hp", 0)), int(card.get("hp", 0)), "%s hp matches" % card_id)
		var attack := 0
		for power in card.get("power_list", []):
			if power is Dictionary and str(power.get("name", "")) in ["melee", "ranged", "magic"]:
				attack += int(power.get("value", 0))
		assert_eq(int(token.get("attack", 0)), attack, "%s attack matches cards.json attack" % card_id)


func test_chromatic_hydra_and_colored_heads_are_defined() -> void:
	var hydra: Dictionary = cards.get("990001", {})
	assert_false(hydra.is_empty(), "Chromatic Hydra card exists")
	assert_eq(str(hydra.get("name", "")), "Chromatic Hydra")
	assert_eq(int(hydra.get("hp", 0)), 100)
	assert_eq(str(hydra.get("pool", "")), "enemy")
	assert_true("white" in hydra.get("kind_list", []))
	assert_true(bool(hydra.get("bossOnly", false)))
	var powers := {}
	for power in hydra.get("power_list", []):
		if power is Dictionary:
			powers[str(power.get("name", ""))] = int(power.get("value", 0))
	assert_eq(int(powers.get("melee", 0)), 5, "Hydra has Melee 5")
	assert_eq(int(powers.get("rally", 0)), 2, "Hydra has Rally 2")
	assert_true(powers.has("immunity"), "Hydra has Immunity")
	var expected_heads := {
		"tok_hydra_war": ["melee", 2, {"reach": 1}],
		"tok_hydra_nature": ["melee", 1, {"reach": 1, "thorns": 1}],
		"tok_hydra_fortune": ["ranged", 2, {}],
		"tok_hydra_balance": ["magic", 1, {"shield": 1}],
		"tok_hydra_chaos": ["melee", 1, {"reach": 1, "disease": 1}],
	}
	var mirrored: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/campaign.json")
	).get("tokens", {})
	for raw_id in expected_heads:
		var id := str(raw_id)
		var head: Dictionary = cards.get(id, {})
		assert_false(head.is_empty(), id)
		assert_true(bool(head.get("token", false)), id)
		assert_eq(int(head.get("hp", 0)), 2, id)
		assert_eq(str(head.get("pool", "")), "enemy", id)
		var expected: Array = expected_heads[raw_id]
		var head_powers := {}
		for power in head.get("power_list", []):
			if power is Dictionary:
				head_powers[str(power.get("name", ""))] = int(power.get("value", 0))
		assert_eq(int(head_powers.get(str(expected[0]), 0)), int(expected[1]), id)
		for extra_name in expected[2]:
			assert_eq(int(head_powers.get(str(extra_name), 0)), int(expected[2][extra_name]), id)
		var found_mirror := false
		for mirror_key in mirrored:
			if str(mirrored[mirror_key].get("id", "")) == id:
				found_mirror = true
		assert_true(found_mirror, "%s has a campaign.json token mirror" % id)


func test_effect_cost_table_and_binary_cost_text() -> void:
	var parsed = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/effect_costs.json")
	)
	assert_true(parsed is Dictionary, "effect_costs.json must load")
	var table: Dictionary = parsed
	var effects: Dictionary = table.get("effects", {})
	var chassis: Dictionary = table.get("chassis", {})
	var legacy: Dictionary = table.get("legacy", {})
	assert_gt(effects.size(), 20, "effect cost table should cover every keyword")
	var tolerance := float(legacy.get("over_tolerance", 1.5))
	var presence: Array = table.get("presence_only", [])
	assert_gt(presence.size(), 0, "table must declare presence_only keywords")
	var presence_cost_violations: Array = []
	var presence_patterns: Dictionary = {}
	for pname in presence:
		if not effects.has(pname) or bool(effects[pname].get("scales", false)):
			presence_cost_violations.append(pname)
		var pattern := RegEx.new()
		pattern.compile(KeywordSymbols.display_name(str(pname)) + " [0-9]")
		presence_patterns[str(pname)] = pattern
	assert_true(
		presence_cost_violations.is_empty(),
		"presence-only keywords must be flat-costed: %s" % str(presence_cost_violations)
	)

	var text_violations: Array = []
	var cost_violations: Array = []
	var under_violations: Array = []
	for id in cards:
		var card: Dictionary = cards[id]
		if str(card.get("pool", "player")) != "player":
			continue
		var card_type := str(card["type"])
		if card_type == "consume":
			continue
		var description := str(card.get("description", ""))
		var effect_cv := 0.0
		for power in card["power_list"]:
			var pname := str(power["name"])
			if pname == "melee" or pname == "ranged" or pname == "magic":
				continue
			var value := int(power["value"])
			assert_true(effects.has(pname), "missing effect cost entry: %s" % pname)
			if not effects.has(pname):
				continue
			var row: Dictionary = effects[pname]
			var amount := value if bool(row.get("scales", false)) else 1
			effect_cv += float(row["cv"]) * amount
			if presence.has(pname):
				var label := KeywordSymbols.display_name(pname)
				var pattern: RegEx = presence_patterns[pname]
				if description.is_empty() or not description.contains(label):
					text_violations.append("%s:%s missing" % [str(id), pname])
				elif pattern.search(description) != null:
					text_violations.append("%s:%s has number" % [str(id), pname])
		var unit_stats := _stats(card)
		var effective := effect_cv
		if card_type == "monster":
			effective += float(chassis["monster_hp"]) * int(unit_stats[0])
			effective += float(chassis["monster_attack"]) * int(unit_stats[1])
			effective -= float(legacy["monster_discount"])
		elif card_type == "armor":
			effective += float(chassis["armor_durability"]) * int(unit_stats[0])
			effective += float(chassis["equip_attack"]) * int(unit_stats[1])
		elif card_type == "equip":
			effective += float(chassis["equip_base"])
			effective += float(chassis["equip_attack"]) * int(unit_stats[1])
		var over := effective - float(int(card["cost"]))
		if over > tolerance + 0.0001:
			cost_violations.append("%s:%+.1f" % [str(id), over])
		if over < -tolerance - 0.0001:
			under_violations.append("%s:%+.1f" % [str(id), over])

	assert_true(
		text_violations.is_empty(),
		"non-scaling keywords must not print a number: %s" % str(text_violations)
	)
	assert_true(
		cost_violations.is_empty(),
		"cards over effect-cost tolerance: %s" % str(cost_violations)
	)
	assert_true(
		under_violations.is_empty(),
		"cards under effect-cost tolerance: %s" % str(under_violations)
	)

	# Worked example from EFFECT_COST_DESIGN.md: a 3/3 body is 3.0 CV.
	var thorns_cv := float(effects["thorns"]["cv"])
	var base_cv := float(chassis["monster_hp"]) * 3.0
	base_cv += float(chassis["monster_attack"]) * 3.0
	assert_almost_eq(base_cv, 3.0, 0.0001)
	assert_eq(int(ceil(base_cv + thorns_cv)), 4)
	assert_eq(int(ceil(base_cv + 2.0 * thorns_cv)), 4)
	assert_eq(int(ceil(base_cv + 3.0 * thorns_cv)), 5)
	# Dynamic upgrade deltas telescope and keep rounding headroom.
	assert_eq(int(ceil(base_cv + thorns_cv)) - int(ceil(base_cv)), 1)
	assert_eq(
		int(ceil(base_cv + 2.0 * thorns_cv)) - int(ceil(base_cv + thorns_cv)), 0
	)
	assert_eq(
		int(ceil(base_cv + 2.0 * thorns_cv)) - int(ceil(base_cv)),
		(int(ceil(base_cv + thorns_cv)) - int(ceil(base_cv)))
			+ (int(ceil(base_cv + 2.0 * thorns_cv)) - int(ceil(base_cv + thorns_cv)))
	)
	# Armor and equipment chassis spot checks. Armor attack powers are priced
	# too: durability 3 with Melee 2 is 1.5 + 1.0 = 2.5 CV.
	assert_almost_eq(float(chassis["armor_durability"]) * 4.0, 2.0, 0.0001)
	var armor_cv := float(chassis["armor_durability"]) * 3.0
	armor_cv += float(chassis["equip_attack"]) * 2.0
	assert_almost_eq(armor_cv, 2.5, 0.0001)
	var equip_cv := float(chassis["equip_base"]) + float(chassis["equip_attack"]) + thorns_cv
	assert_almost_eq(equip_cv, 2.5, 0.0001)
	# Crystal is used by enemy gear and Dragon's Tear: one extra crystal when sacrificed.
	assert_true(effects.has("crystal"), "enemy crystal keyword needs a price")
	assert_true(bool(effects["crystal"]["scales"]))
	assert_almost_eq(float(effects["crystal"]["cv"]), 1.0, 0.0001)


## Every non-consume card carries only keywords the engine can resolve for its
## card type. Consume-only keywords belong on consume cards.
func test_all_non_consume_cards_use_active_keywords() -> void:
	var violations: Array = []
	var dead_labels: Array = []
	for keyword in KeywordSymbols.CONSUME_ONLY:
		dead_labels.append(KeywordSymbols.display_name(str(keyword)))
	for id in cards:
		var card: Dictionary = cards[id]
		var card_type := str(card.get("type", ""))
		if card_type == "consume":
			continue
		var powers: Array = card.get("power_list", [])
		for power in powers:
			if not power is Dictionary:
				continue
			var pname := str(power.get("name", ""))
			if not KeywordSymbols.is_active(pname, card_type):
				violations.append("%s:%s" % [str(id), pname])
		if card_type == "equip":
			assert_false(powers.is_empty(), "equip %s must have a usable power" % str(id))
		if card_type == "armor" and powers.is_empty():
			assert_true(int(card.get("hp", 0)) > 0, "armor %s needs durability" % str(id))
		for token in str(card.get("description", "")).split(" · ", false):
			var token_text := str(token).strip_edges()
			for label in dead_labels:
				if token_text == label or token_text.begins_with(str(label) + " "):
					violations.append("%s:text:%s" % [str(id), label])
	assert_true(
		violations.is_empty(),
		"non-consume cards carry unusable keywords: %s" % str(violations)
	)


## Every power the content validator accepts is used by at least one card.
## Retired powers have no metadata and must not come back without new cards.
func test_every_known_power_is_used_by_a_card() -> void:
	var used: Array = []
	for id in cards:
		for power in cards[id].get("power_list", []):
			if power is Dictionary:
				var pname := str(power.get("name", ""))
				if not pname.is_empty() and pname not in used:
					used.append(pname)
	used.sort()
	var known: Array = []
	for pname in BattleContent.KNOWN_POWERS:
		known.append(str(pname))
	known.sort()
	assert_eq(known, used, "every known power must be used by a card; archive unused powers")
	for retired in ["cleave", "flying", "draft", "chance", "entangle", "swap"]:
		assert_false(retired in BattleContent.KNOWN_POWERS, "%s is retired" % retired)
		assert_false(KeywordSymbols.KEYWORDS.has(retired), "%s metadata removed" % retired)
		assert_false(KeywordSymbols.has_keyword(retired), "%s is not a keyword or status" % retired)


## The committed player pool must obey the design rules documented in
## godot/docs/CARD_DESIGN.md:
## no strict dominance on enforced pairs (same faction, or either side
## neutral), no clones, rarity = complexity (floor of 2 effects), and
## chassis bands inside each cost.
func test_player_pool_design_rules() -> void:
	# dup-ok: mirrors card design rules (REAL_PASSIVES whitelist in docs/CARD_DESIGN.md)
	var player: Dictionary = {}
	for id in cards:
		var card: Dictionary = cards[id]
		if str(card.get("pool", "player")) == "player":
			player[id] = card
	assert_true(player.size() >= 400, "expected the full level-1 player pool")
	# flags=0 tutorial/boss cards (the original balance audit) stay enemy-side.
	assert_false(player.has("119001"), "Triglodite Brute is a boss card")
	assert_false(player.has("149018"), "Gerbip king stays out of the player pool")
	assert_false(player.has("21901"), "Vibranium Armor is a boss card")
	for group in ["monsters", "items"]:
		for card_id in setup.player_deck[group]:
			assert_true(
				player.has(str(card_id)),
				"starter card %s must live in the player pool" % str(card_id)
			)

	var ids: Array = player.keys()
	ids.sort()
	var eff_cache: Dictionary = {}
	var stat_cache: Dictionary = {}
	for id in ids:
		eff_cache[id] = _effect_map(player[id])
		stat_cache[id] = _stats(player[id])

	var dominance_violations: Array = []
	for i in range(ids.size()):
		var a_id := str(ids[i])
		var a: Dictionary = player[a_id]
		for j in range(i + 1, ids.size()):
			var b_id := str(ids[j])
			var b: Dictionary = player[b_id]
			if str(a["type"]) != str(b["type"]) or not _pair_enforced(a, b):
				continue
			var a_stats: Array = stat_cache[a_id]
			var b_stats: Array = stat_cache[b_id]
			var a_eff: Dictionary = eff_cache[a_id]
			var b_eff: Dictionary = eff_cache[b_id]
			if _dominates_sig(
				a_stats, a_eff, int(a["cost"]), b_stats, b_eff, int(b["cost"])
			):
				dominance_violations.append("%s > %s" % [a_id, b_id])
			elif _dominates_sig(
				b_stats, b_eff, int(b["cost"]), a_stats, a_eff, int(a["cost"])
			):
				dominance_violations.append("%s > %s" % [b_id, a_id])
	assert_true(
		dominance_violations.is_empty(),
		"strict dominance found: %s" % str(dominance_violations)
	)

	var clone_violations: Array = []
	var seen: Dictionary = {}
	for id in ids:
		var card: Dictionary = player[id]
		var key := _clone_key(
			card, eff_cache[str(id)], stat_cache[str(id)]
		)
		if seen.has(key):
			clone_violations.append("%s == %s" % [str(seen[key]), str(id)])
		else:
			seen[key] = id
	assert_true(
		clone_violations.is_empty(), "clones found: %s" % str(clone_violations)
	)

	var floor_violations: Array = []
	for id in ids:
		var card: Dictionary = player[id]
		var card_type := str(card["type"])
		if card_type == "consume":
			continue
		var quality := str(card["quality"])
		if quality != "rarity" and quality != "epic":
			continue
		var count := 0
		for power in card["power_list"]:
			var pname := str(power["name"])
			if pname != "melee" and pname != "ranged" and pname != "magic":
				count += 1
		if count < 2:
			floor_violations.append(str(id))
	assert_true(
		floor_violations.is_empty(),
		"rarity/epic cards need >= 2 effects: %s" % str(floor_violations)
	)

	# every player non-consume card only carries keywords the engine reads
	# for units/items (REAL_PASSIVES in docs/CARD_DESIGN.md); heal, silence,
	# destroy and the other consume-only keywords stay on consume cards.
	var real_passives := [
		"aggro", "antimagic", "boost", "breaker", "cautious", "charge",
		"counter", "demoralize", "disarm", "disease", "drain_crystal",
		"immunity", "mshield", "rally", "reach", "reflect", "regenerate",
		"shield", "stealth", "thorns", "thrash", "trample",
		"fear", "spoils", "onslaught",
	]
	var avoid_violations: Array = []
	for id in ids:
		var card: Dictionary = player[id]
		if str(card["type"]) == "consume":
			continue
		for power in card["power_list"]:
			var pname := str(power["name"])
			if pname == "melee" or pname == "ranged" or pname == "magic":
				continue
			if not real_passives.has(pname):
				avoid_violations.append("%s:%s" % [str(id), pname])
	assert_true(
		avoid_violations.is_empty(),
		"keywords the engine would ignore: %s" % str(avoid_violations)
	)

	var hp_bands := {1: [4, 4], 2: [3, 4], 3: [5, 5], 4: [6, 6], 5: [7, 7], 6: [8, 10]}
	var atk_max := {1: 1, 2: 3, 3: 2, 4: 3, 5: 2, 6: 5}
	var band_violations: Array = []
	for id in ids:
		var card: Dictionary = player[id]
		var card_type := str(card["type"])
		var cost := int(card["cost"])
		var unit_stats: Array = stat_cache[str(id)]
		if card_type == "monster":
			var band = hp_bands.get(cost)
			if band != null:
				var hp := int(card["hp"])
				if hp < int(band[0]) or hp > int(band[1]):
					band_violations.append("%s hp %d" % [str(id), hp])
			var atk_cap = atk_max.get(cost)
			if atk_cap != null:
				var atk := int(unit_stats[1])
				if atk < 1 or atk > int(atk_cap):
					band_violations.append("%s atk %d" % [str(id), atk])
		elif card_type == "armor":
			var durability := int(card["hp"])
			if durability < 1 or durability > 6:
				band_violations.append("%s durability %d" % [str(id), durability])
		elif card_type == "equip":
			var atk := int(unit_stats[1])
			if atk < 0 or atk > 3:
				band_violations.append("%s atk %d" % [str(id), atk])
		if card_type != "consume":
			var eff: Dictionary = eff_cache[str(id)]
			var total := 0
			for value in eff.values():
				total += int(value)
			var cap := cost + 2
			if cap < 4:
				cap = 4
			if total > cap:
				band_violations.append("%s effect value %d > %d" % [str(id), total, cap])
	assert_true(
		band_violations.is_empty(),
		"chassis/effect bands violated: %s" % str(band_violations)
	)


## Aeon copies scale with level: +1 HP each level, Mshield stays 1 on L1-L3
## (L4 has none), Demoralize scales 1/1/1/2, and L4 moves to cost 3 (L1-L3
## stay 2) and gains Unhealable.
func test_aeon_level_progression_scales_demoralize_without_l4_mshield() -> void:
	var expected := {
		"150151": {"level": 1, "cost": 2, "hp": 4, "mshield": 1, "demoralize": 1, "unhealable": 0},
		"150152": {"level": 2, "cost": 2, "hp": 5, "mshield": 1, "demoralize": 1, "unhealable": 0},
		"150153": {"level": 3, "cost": 2, "hp": 6, "mshield": 1, "demoralize": 1, "unhealable": 0},
		"150154": {"level": 4, "cost": 3, "hp": 7, "mshield": 0, "demoralize": 2, "unhealable": 1},
	}
	for id in expected:
		assert_true(cards.has(id), "Aeon card %s missing" % id)
		if not cards.has(id):
			continue
		var card: Dictionary = cards[id]
		var spec: Dictionary = expected[id]
		assert_eq(str(card["name"]), "Aeon", "%s name" % id)
		assert_eq(str(card["type"]), "monster", "%s type" % id)
		assert_eq(int(card["level"]), int(spec["level"]), "%s level" % id)
		assert_eq(int(card["cost"]), int(spec["cost"]), "%s cost" % id)
		assert_eq(int(card["hp"]), int(spec["hp"]), "%s HP" % id)
		var powers: Dictionary = {}
		for power in card["power_list"]:
			powers[str(power["name"])] = int(power["value"])
		var mshield := int(spec["mshield"])
		var demoralize := int(spec["demoralize"])
		var expected_powers := {"magic": 2, "demoralize": demoralize}
		var expected_description := "Magic 2"
		if mshield > 0:
			expected_powers["mshield"] = mshield
			expected_description += " · Mshield %d" % mshield
		expected_description += " · Demoralize %d" % demoralize
		if int(spec["unhealable"]) > 0:
			expected_powers["unhealable"] = int(spec["unhealable"])
			expected_description += " · Unhealable"
		assert_eq(powers, expected_powers, "%s powers" % id)
		assert_eq(str(card["description"]), expected_description, "%s description" % id)


## Top-10 outlier pass caps low-cost auras and reflect values.
func test_top_outlier_nerfs_cap_effects() -> void:
	var expected := {
		"150153": {"powers": {"magic": 2, "mshield": 1, "demoralize": 1}, "description": "Magic 2 · Mshield 1 · Demoralize 1"},
		"120023": {"powers": {"magic": 2, "reflect": 1}, "description": "Magic 2 · Reflect 1"},
		"120024": {"powers": {"magic": 2, "reflect": 1}, "description": "Magic 2 · Reflect 1"},
		"150074": {"powers": {"magic": 2, "demoralize": 2, "disease": 2}, "description": "Magic 2 · Demoralize 2 · Disease 2"},
		"150084": {"powers": {"magic": 2, "demoralize": 2, "disease": 2}, "description": "Magic 2 · Demoralize 2 · Disease 2"},
		"150163": {"powers": {"magic": 2, "demoralize": 1}, "description": "Magic 2 · Demoralize 1"},
		"150164": {"powers": {"magic": 2, "demoralize": 1}, "description": "Magic 2 · Demoralize 1"},
		"140074": {"powers": {"magic": 2, "mshield": 4, "thorns": 2}, "description": "Magic 2 · Mshield 4 · Thorns 2"},
	}
	for id in expected:
		assert_true(cards.has(id), "card %s missing" % id)
		if not cards.has(id):
			continue
		var card: Dictionary = cards[id]
		var powers: Dictionary = {}
		for power in card["power_list"]:
			powers[str(power["name"])] = int(power["value"])
		var spec: Dictionary = expected[id]
		assert_eq(powers, spec["powers"], "%s powers" % id)
		assert_eq(str(card["description"]), str(spec["description"]), "%s description" % id)


## Every Eagle Archer and Admiral Eagle copy (including the Hexed Admiral L4
## commander) caps Rally at 2 so the War aura cannot scale past 2. Scans by name
## so future copies are covered too.
func test_eagle_family_caps_rally_at_two() -> void:
	var family_copies := {"Eagle Archer": 0, "Admiral Eagle": 0, "Hexed Admiral": 0}
	for raw_id in cards:
		var card: Dictionary = cards[raw_id]
		var card_name := str(card.get("name", ""))
		if not family_copies.has(card_name):
			continue
		family_copies[card_name] = int(family_copies[card_name]) + 1
		assert_eq(str(card.get("type", "")), "monster", "%s is a monster" % str(raw_id))
		var rally := 0
		var rally_powers := 0
		for power in card["power_list"]:
			if str(power["name"]) == "rally":
				rally_powers += 1
				rally += int(power["value"])
		assert_eq(rally_powers, 1, "%s has one Rally power" % str(raw_id))
		assert_eq(rally, 2, "%s caps Rally at 2" % str(raw_id))
		var description := str(card.get("description", ""))
		assert_true(description.contains("Rally 2"), "%s text shows Rally 2" % str(raw_id))
		assert_false(
			description.contains("Rally 3") or description.contains("Rally 4"),
			"%s text has no stale higher Rally" % str(raw_id)
		)
	assert_eq(family_copies, {"Eagle Archer": 4, "Admiral Eagle": 3, "Hexed Admiral": 1}, "four levels per eagle family")

## Follow-up pass: Admiral Eagle L4 drops Charge 3 -> 2, so L3 and L4 cap
## Charge at 2 and L1/L2 keep no Charge. L4 is now the Hexed Admiral commander.
func test_admiral_eagle_caps_charge_at_two() -> void:
	var expected := {
		"110071": {"charge": 0, "description": "Ranged 2 · Rally 2 · Shield 1"},
		"110072": {"charge": 0, "description": "Ranged 2 · Rally 2"},
		"110073": {"charge": 2, "description": "Ranged 2 · Rally 2 · Charge 2"},
		"110074": {"charge": 2, "description": "Ranged 2 · Rally 2 · Charge 2 · Hexed"},
	}
	for id in expected:
		assert_true(cards.has(id), "Admiral Eagle card %s missing" % id)
		if not cards.has(id):
			continue
		var card: Dictionary = cards[id]
		var charge := 0
		for power in card["power_list"]:
			if str(power["name"]) == "charge":
				charge += int(power["value"])
		assert_eq(charge, int(expected[id]["charge"]), "%s Charge" % id)
		assert_eq(str(card["description"]), str(expected[id]["description"]), "%s description" % id)
		if id == "110074":
			assert_eq(str(card.get("name", "")), "Hexed Admiral", "L4 admiral is the Hexed Admiral")

## Elite reservation marks exactly three L4 enemy monsters and six enemy
## equipment cards. The equipment marks come from the equal-cost 5M+5I swap
## pass (four win-rate outliers and two timeout outliers).
func test_elite_cards_are_reserved_monsters_and_equipment() -> void:
	var expected := {"110074": "Hexed Admiral", "110194": "Eagle Archer", "150154": "Aeon"}
	var expected_items := {
		"220172": "Shield",
		"220252": "Rock Armor",
		"320022": "Short Bow",
		"320242": "Crossbow",
		"320301": "Molten Crossbow",
		"350252": "Staff Of Flight",
	}
	var marked_monsters: Array = []
	var marked_items: Array = []
	for raw_id in cards:
		var card: Dictionary = cards[raw_id]
		if not bool(card.get("elite", false)):
			continue
		assert_eq(str(card.get("pool", "")), "enemy", "%s elite is enemy-pool" % str(raw_id))
		assert_false(bool(card.get("bossOnly", false)), "%s elite is not bossOnly" % str(raw_id))
		assert_false(bool(card.get("token", false)), "%s elite is not a token" % str(raw_id))
		var card_type := str(card.get("type", ""))
		if card_type == "monster":
			marked_monsters.append(str(raw_id))
			assert_eq(int(card.get("level", 0)), 4, "%s elite is level 4" % str(raw_id))
		else:
			marked_items.append(str(raw_id))
			assert_true(card_type in ["equip", "armor"], "%s elite is equipment" % str(raw_id))
	marked_monsters.sort()
	marked_items.sort()
	assert_eq(marked_monsters, ["110074", "110194", "150154"], "only the three reserved monsters carry elite")
	assert_eq(marked_items, ["220172", "220252", "320022", "320242", "320301", "350252"], "only the six reserved equipment cards carry elite")
	for id in expected:
		assert_eq(str(cards[id].get("name", "")), str(expected[id]))
	for id in expected_items:
		assert_eq(str(cards[id].get("name", "")), str(expected_items[id]), "%s name" % str(id))
		assert_true(str(cards[id].get("type", "")) in ["equip", "armor"], "%s is equipment" % str(id))
	for normal_id in ["110073", "110193", "150153"]:
		assert_false(bool(cards[normal_id].get("elite", false)), "normal %s stays non-elite" % normal_id)
	for normal_item in ["220082", "320021", "350251"]:
		assert_false(bool(cards[normal_item].get("elite", false)), "normal item %s stays non-elite" % normal_item)


## Elite keyword pass: only Hexed Admiral L4 carries Hexed and only Aeon L4
## carries Unhealable. Both are presence-only unit keywords.
func test_elite_commander_and_aeon_carry_new_weakness_keywords() -> void:
	var hexed_ids: Array = []
	var unhealable_ids: Array = []
	for raw_id in cards:
		var card: Dictionary = cards[raw_id]
		for power in card.get("power_list", []):
			if not power is Dictionary:
				continue
			if str(power.get("name", "")) == "hexed":
				hexed_ids.append(str(raw_id))
				assert_eq(int(power.get("value", 0)), 1, "Hexed is presence-only")
			if str(power.get("name", "")) == "unhealable":
				unhealable_ids.append(str(raw_id))
				assert_eq(int(power.get("value", 0)), 1, "Unhealable is presence-only")
	hexed_ids.sort()
	unhealable_ids.sort()
	assert_eq(hexed_ids, ["110074"], "only Hexed Admiral L4 carries Hexed")
	assert_eq(unhealable_ids, ["150154"], "only Aeon L4 carries Unhealable")
	assert_eq(str(cards["110074"]["description"]), "Ranged 2 · Rally 2 · Charge 2 · Hexed")
	assert_eq(str(cards["150154"]["description"]), "Magic 2 · Demoralize 2 · Unhealable")


## Shield and Rock Armor trade durability for Decay 1: no hp field, the same
## Shield 2 + Mshield 1 defenses, and removal at the next controller turn.
func test_shield_and_rock_armor_have_no_durability_and_decay_one() -> void:
	var expected := {"220172": "Shield", "220252": "Rock Armor"}
	for id in expected:
		var card: Dictionary = cards[id]
		assert_eq(str(card.get("name", "")), str(expected[id]))
		assert_eq(str(card.get("type", "")), "armor")
		assert_false(card.has("hp"), "%s has no durability field" % id)
		assert_eq(str(card.get("description", "")), "Shield 2 · Mshield 1 · Decay 1")
		var powers := {}
		for power in card.get("power_list", []):
			if not power is Dictionary:
				continue
			var pname := str(power.get("name", ""))
			powers[pname] = int(power.get("value", 0))
			if pname == "decay":
				assert_eq(int(power.get("value", 0)), 1, "%s Decay 1" % id)
				assert_eq(str(power.get("type", "")), "passive", "%s Decay is passive" % id)
				assert_eq(str(power.get("target_type", "")), "", "%s Decay has no target" % id)
		assert_eq(powers, {"shield": 2, "mshield": 1, "decay": 1}, "%s powers" % id)
	var decay_cards: Array = []
	for raw_id in cards:
		for power in cards[raw_id].get("power_list", []):
			if power is Dictionary and str(power.get("name", "")) == "decay":
				decay_cards.append(str(raw_id))
	decay_cards.sort()
	assert_eq(decay_cards, ["220172", "220252"], "only Shield and Rock Armor carry Decay")


## War stays melee-first with a small back-row Reach package: Headless and
## Red Dragon strike from the back, Long Spear and other War gear equip Reach,
## and Lost Explorer and Twinaxe stay pure melee after the balance pass.
# dup-ok: data audit repeats shared card-scan loop
func test_war_pool_mixes_melee_with_back_row_roles() -> void:
	var war_monsters: Array = []
	for id in cards:
		var card: Dictionary = cards[id]
		if str(card.get("pool", "")) != "player" or str(card.get("type", "")) != "monster":
			continue
		if "war" in card.get("kind_list", []):
			war_monsters.append(card)
	assert_gte(war_monsters.size(), 18, "expected the full War monster kit")
	var melee_count := 0
	var reach_melee := 0
	for card in war_monsters:
		var has_melee := false
		var has_reach := false
		for power in card["power_list"]:
			match str(power["name"]):
				"melee": has_melee = true
				"reach": has_reach = true
		if has_melee:
			melee_count += 1
		if has_melee and has_reach:
			reach_melee += 1
	assert_gte(melee_count * 5, war_monsters.size() * 4, "War should stay a melee-first faction")
	assert_gte(reach_melee, 2, "War needs a small melee Reach package for the back row")
	for id in ["110061", "110091"]:
		var card: Dictionary = cards[id]
		var has_melee := false
		var has_reach := false
		for power in card["power_list"]:
			if str(power["name"]) == "melee":
				has_melee = true
			if str(power["name"]) == "reach":
				has_reach = true
		assert_true(has_melee and has_reach, "%s should be a Reach melee unit" % str(card["name"]))
	for id in ["110041", "110101"]:
		var card: Dictionary = cards[id]
		var melee_value := 0
		var has_reach := false
		for power in card["power_list"]:
			if str(power["name"]) == "melee":
				melee_value = int(power["value"])
			if str(power["name"]) == "reach":
				has_reach = true
		assert_eq(melee_value, 2, "%s keeps its full melee attack" % str(card["name"]))
		assert_false(has_reach, "%s trades back-row Reach for melee" % str(card["name"]))
	var spear_reach := false
	for power in cards["31019"]["power_list"]:
		if str(power["name"]) == "reach":
			spear_reach = true
	assert_true(spear_reach, "Long Spear should carry Reach")


func test_war_formation_package_cards_and_keywords() -> void:
	var expected := {
		"110211": {"name": "Dread Vanguard", "type": "monster", "cost": 3, "hp": 5, "attack": 2,
			"effects": {"fear": 1, "demoralize": 1}, "quality": "rare", "art": "dread_vanguard"},
		"110221": {"name": "Shieldwall Veteran", "type": "monster", "cost": 3, "hp": 5, "attack": 2,
			"effects": {"shield": 1, "aggro": 1}, "quality": "rare", "art": "shieldwall_veteran"},
		"110231": {"name": "Bloodied Champion", "type": "monster", "cost": 4, "hp": 6, "attack": 2,
			"effects": {"thrash": 1, "onslaught": 1}, "quality": "rare", "art": "bloodied_champion"},
		"21030": {"name": "Trophy Plate", "type": "armor", "cost": 3, "hp": 4, "attack": 0,
			"effects": {"spoils": 1, "rally": 1}, "quality": "rare", "art": "trophy_plate"},
	}
	for id in expected:
		var spec: Dictionary = expected[id]
		assert_true(cards.has(id), "War package card %s missing" % id)
		var card: Dictionary = cards[id]
		assert_eq(str(card["pool"]), "player")
		assert_eq(str(card["type"]), str(spec["type"]))
		assert_eq(str(card["name"]), str(spec["name"]))
		assert_eq(str(card["quality"]), str(spec["quality"]))
		assert_eq(str(card["art_key"]), str(spec["art"]))
		assert_eq(int(card["cost"]), int(spec["cost"]))
		assert_true("war" in card["kind_list"])
		var stats := _stats(card)
		assert_eq(int(stats[0]), int(spec["hp"]), "%s HP" % id)
		assert_eq(int(stats[1]), int(spec["attack"]), "%s attack" % id)
		assert_eq(_effect_map(card), spec["effects"], "%s effects" % id)
	for keyword in ["fear", "spoils", "onslaught"]:
		assert_true(KeywordSymbols.KEYWORDS.has(keyword), "%s metadata missing" % keyword)
		assert_true(keyword in KeywordSymbols.UNIT_ONLY)
		assert_true(keyword in KeywordSymbols.NON_SCALING)
		assert_false(KeywordSymbols.uses_value(keyword), "%s is presence-only" % keyword)


## The 2026-12-21 balance pass leaves Rally 2 on only four War cards:
## the two starter eagles, Spiked Helmet (traded Magic 2 -> 1) and Captains Shield.
func test_war_rally_pass_leaves_four_rally_two_cards() -> void:
	var rally_two: Array = []
	for id in cards:
		var card: Dictionary = cards[id]
		if str(card.get("pool", "")) != "player" or not ("war" in card.get("kind_list", [])):
			continue
		for power in card["power_list"]:
			if str(power["name"]) == "rally" and int(power["value"]) >= 2:
				rally_two.append(str(id))
	rally_two.sort()
	assert_eq(rally_two, ["110071", "110191", "21015", "21021"], "only the two eagles and two armors keep Rally 2")


## Each faction has one cost-6 finisher. Their stat spreads differ so each
## card reads as its own style instead of five copies of a 9/5 body.
func test_each_faction_has_unique_cost_six_finisher() -> void:
	var expected := {
		"war": {"id": "110201", "name": "Ironbound Warlord", "stats": [10, 4], "attack": "melee"},
		"fortune": {"id": "120201", "name": "Midas Wyrm", "stats": [8, 5], "attack": "ranged"},
		"balance": {"id": "130201", "name": "Astral Archon", "stats": [9, 3], "attack": "magic"},
		"nature": {"id": "140131", "name": "Sabershark", "stats": [9, 5], "attack": "melee"},
		"chaos": {"id": "150201", "name": "Abyss Sovereign", "stats": [10, 3], "attack": "magic"},
	}
	var spreads := {}
	var hp_values := {}
	var attack_values := {}
	for faction in expected:
		var spec: Dictionary = expected[faction]
		var id := str(spec["id"])
		assert_true(cards.has(id), "%s finisher %s missing" % [faction, id])
		var card: Dictionary = cards[id]
		assert_eq(str(card["pool"]), "player")
		assert_eq(str(card["type"]), "monster")
		assert_eq(int(card["cost"]), 6)
		assert_true(faction in card["kind_list"])
		assert_eq(str(card["name"]), str(spec["name"]))
		var unit := _stats(card)
		assert_eq(int(unit[0]), int(spec["stats"][0]), "%s HP" % id)
		assert_eq(int(unit[1]), int(spec["stats"][1]), "%s attack" % id)
		var attack_names: Array = []
		var effects := 0
		for power in card["power_list"]:
			var pname := str(power["name"])
			if pname in ["melee", "ranged", "magic"]:
				attack_names.append(pname)
			else:
				effects += 1
		assert_eq(attack_names, [str(spec["attack"])], "%s attack style" % id)
		assert_gte(effects, 2, "%s needs two real effects" % id)
		var key := "%d/%d" % [int(unit[0]), int(unit[1])]
		assert_false(spreads.has(key), "duplicate finisher spread %s" % key)
		spreads[key] = faction
		hp_values[int(unit[0])] = true
		attack_values[int(unit[1])] = true
	assert_eq(spreads.size(), 5, "each finisher needs its own stat spread")
	assert_gte(hp_values.size(), 3, "finishers should vary HP, not all use 9")
	assert_gte(attack_values.size(), 3, "finishers should vary attack, not all use 5")


## The ten cost-5 dual-faction bridges cover every faction pair: each keyword
## comes from a parent faction, and the lore says why the combined role is
## worth saving five crystals for.
# dup-ok: data audit repeats shared card-scan loop
func test_two_faction_cards_form_cost_five_bridge_cycle() -> void:
	var expected := {
		"190101": {"name": "Briar Oathkeeper", "kinds": ["war", "nature"], "mask": 18, "attack": "melee", "effects": {"reach": 1, "thorns": 1, "regenerate": 1}},
		"190102": {"name": "Thornwrit Oracle", "kinds": ["nature", "balance"], "mask": 24, "attack": "magic", "effects": {"antimagic": 1, "thorns": 1, "regenerate": 1}},
		"190103": {"name": "Ledger Sphinx", "kinds": ["balance", "fortune"], "mask": 12, "attack": "magic", "effects": {"reflect": 2, "mshield": 1, "antimagic": 1}},
		"190104": {"name": "Mirage Corsair", "kinds": ["fortune", "chaos"], "mask": 36, "attack": "ranged", "effects": {"stealth": 1, "drain_crystal": 1, "demoralize": 1}},
		"190105": {"name": "Cinderbrand Reaver", "kinds": ["chaos", "war"], "mask": 34, "attack": "melee", "effects": {"demoralize": 2, "charge": 1, "rally": 1}},
		"190106": {"name": "Spoils Bombardier", "kinds": ["war", "fortune"], "mask": 6, "attack": "ranged", "effects": {"breaker": 1, "charge": 1, "drain_crystal": 1}},
		"190107": {"name": "Bastion Justicar", "kinds": ["war", "balance"], "mask": 10, "attack": "melee", "effects": {"shield": 1, "counter": 1, "antimagic": 1}},
		"190108": {"name": "Gilded Thornseer", "kinds": ["nature", "fortune"], "mask": 20, "attack": "magic", "effects": {"reflect": 1, "regenerate": 1, "stealth": 1}},
		"190109": {"name": "Blightroot Behemoth", "kinds": ["nature", "chaos"], "mask": 48, "attack": "melee", "effects": {"disease": 1, "thorns": 1, "regenerate": 1}},
		"190110": {"name": "Entropy Magister", "kinds": ["balance", "chaos"], "mask": 40, "attack": "magic", "effects": {"disarm": 1, "disease": 1, "mshield": 1}},
	}
	var coverage := {"war": 0, "fortune": 0, "balance": 0, "nature": 0, "chaos": 0}
	var single_kits := {}
	var dual_count := 0
	for id in cards:
		var card: Dictionary = cards[id]
		if str(card.get("pool", "")) != "player" or str(card.get("type", "")) != "monster":
			continue
		var kinds: Array = card.get("kind_list", [])
		if kinds.size() > 1:
			dual_count += 1
			continue
		var fid := str(kinds[0])
		if not single_kits.has(fid):
			single_kits[fid] = {}
		for power in card["power_list"]:
			var pname := str(power["name"])
			if pname not in ["melee", "ranged", "magic"]:
				single_kits[fid][pname] = true
	assert_eq(dual_count, 10, "expected one bridge card for every faction pair")
	var pairs := {}
	for id in expected:
		var spec: Dictionary = expected[id]
		assert_true(cards.has(id), id)
		var card: Dictionary = cards[id]
		assert_eq(str(card["pool"]), "player")
		assert_eq(str(card["type"]), "monster")
		assert_eq(str(card["quality"]), "epic")
		assert_eq(str(card["name"]), str(spec["name"]))
		assert_eq(int(card["cost"]), 5)
		assert_eq(int(card["hp"]), 7)
		assert_eq(int(card["level"]), 1)
		assert_eq(card["kind_list"], spec["kinds"])
		var mask := 0
		for fid in spec["kinds"]:
			mask += int({"war": 2, "fortune": 4, "balance": 8, "nature": 16, "chaos": 32}[str(fid)])
			coverage[str(fid)] = int(coverage[str(fid)]) + 1
		assert_eq(int(card["kind"]), int(spec["mask"]), "%s bitmask" % id)
		assert_eq(int(card["kind"]), mask, "%s bitmask matches kind_list" % id)
		var unit := _stats(card)
		assert_eq(int(unit[0]), 7)
		assert_eq(int(unit[1]), 2)
		assert_eq(_effect_map(card), spec["effects"])
		var attack := ""
		for power in card["power_list"]:
			var pname := str(power["name"])
			if pname in ["melee", "ranged", "magic"]:
				attack = pname
			else:
				var in_kit := false
				for fid in spec["kinds"]:
					if single_kits.get(str(fid), {}).has(pname):
						in_kit = true
				assert_true(in_kit, "%s keyword %s must come from a parent faction" % [id, pname])
		assert_eq(attack, str(spec["attack"]), "%s attack type" % id)
		var lore := str(card.get("lore", ""))
		assert_gte(lore.length(), 80, "%s needs lore" % id)
		assert_true(lore.contains("five crystals"), "%s lore must explain the heavier cost" % id)
		assert_eq(str(card.get("art_key", "")), str(spec["name"]).to_lower().replace(" ", "_"))
		var pair_kinds: Array = spec["kinds"].duplicate()
		pair_kinds.sort()
		var pair_key := "%s|%s" % [str(pair_kinds[0]), str(pair_kinds[1])]
		assert_false(pairs.has(pair_key), "duplicate bridge pair %s" % pair_key)
		pairs[pair_key] = true
	for fid in coverage:
		assert_eq(int(coverage[fid]), 4, "%s should pair with all four other factions" % str(fid))
	assert_eq(pairs.size(), 10, "all ten faction pairs need one bridge card")


func _validate_bad_power_content(bad: Dictionary) -> String:
	var errors := BattleContent.validate_content(bad, setup)
	return " | ".join(PackedStringArray(errors))


func test_validate_content_rejects_unknown_or_malformed_power_entries() -> void:
	var committed_errors := BattleContent.validate_content(cards, setup)
	assert_true(committed_errors.is_empty(), "committed content must pass strict validation: %s" % str(committed_errors))
	var bad: Dictionary = cards.duplicate(true)
	bad["110011"]["power_list"].append({"name": "not_a_real_power", "value": 1})
	bad["110012"] = {
		"id": "110012", "type": "monster", "hp": 3, "cost": 1, "pool": "player",
		"power_list": ["melee", {"name": ""}],
	}
	bad["110013"] = {
		"id": "110013", "type": "monster", "hp": 3, "cost": 1, "pool": "player",
		"power_list": "not-an-array",
	}
	var joined := _validate_bad_power_content(bad)
	var expected_errors := ["110011 has unknown power not_a_real_power", "110012 has a non-object power entry", "110012 has a power without a name", "110013 power_list must be an array"]
	for expected in expected_errors:
		assert_true(joined.contains(expected), joined)


func test_validate_content_checks_power_fields_and_keyword_parity() -> void:
	var keyword_names: Array = KeywordSymbols.KEYWORDS.keys()
	assert_eq(BattleContent.KNOWN_POWERS.size(), keyword_names.size(), "power whitelist matches keyword metadata")
	for raw_key in keyword_names:
		assert_true(str(raw_key) in BattleContent.KNOWN_POWERS, "missing keyword %s" % str(raw_key))
	var bad: Dictionary = cards.duplicate(true)
	bad["110011"]["power_list"].append({"name": "melee", "value": 2, "target_type": "sideways", "type": "active"})
	bad["110012"] = {
		"id": "110012", "type": "monster", "hp": 3, "cost": 1, "pool": "player",
		"power_list": [{"name": "melee", "value": "two", "target_type": "enemy", "type": "passive"}],
	}
	bad["110013"] = {
		"id": "110013", "type": "monster", "hp": 3, "cost": 1, "pool": "player",
		"power_list": [{"name": "melee", "value": 2, "target_type": "enemy", "type": "typo"}],
	}
	bad["110014"] = {
		"id": "110014", "type": "monster", "hp": 3, "cost": 1, "pool": "player",
		"power_list": [{"name": "melee", "value": 2, "type": "active"}],
	}
	bad["110015"] = {
		"id": "110015", "type": "monster", "hp": 3, "cost": 1, "pool": "player",
		"power_list": [{"name": "melee", "value": 2, "target_type": "enemy", "type": "active", "bonus": 1}],
	}
	var joined := _validate_bad_power_content(bad)
	var expected_errors := ["110011 power melee has unknown target_type sideways", "110012 power melee needs a nonnegative integer value", "110013 power melee has unknown type typo", "110014 power melee has unknown target_type", "110015 power has unknown field bonus"]
	for expected in expected_errors:
		assert_true(joined.contains(expected), joined)


## Every script in the project must parse and load: the headless CI run does
## not instantiate the main scene, so this test is what keeps the UI and boot
## scripts honest (Godot parse/type errors fail here).
func test_all_project_scripts_load() -> void:
	var scripts: Array[String] = []
	_collect_scripts("res://scripts", scripts)
	assert_true(scripts.size() >= 10, "expected the full script tree")
	for path in scripts:
		var script = load(path)
		assert_not_null(script, path)
		if script is GDScript:
			assert_true(script.can_instantiate(), path)


func _collect_scripts(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			_collect_scripts(full, out)
		elif entry.ends_with(".gd"):
			out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()


func _write_file(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(content)
	file.close()


func _pair_enforced(a: Dictionary, b: Dictionary) -> bool:
	var fa: Array = a["kind_list"]
	var fb: Array = b["kind_list"]
	if fa.has("all") or fb.has("all"):
		return true
	for kind in fa:
		if kind in fb:
			return true
	return false


func _effect_map(card: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for power in card["power_list"]:
		var pname := str(power["name"])
		if pname == "melee" or pname == "ranged" or pname == "magic":
			continue
		var value := int(power["value"])
		if value < 1:
			value = 1  # value-0 passives are binary flags, not no-ops
		if not out.has(pname) or int(out[pname]) < value:
			out[pname] = value
	return out


func _stats(card: Dictionary) -> Array:
	var attack := 0
	for power in card["power_list"]:
		var pname := str(power["name"])
		if pname == "melee" or pname == "ranged" or pname == "magic":
			attack += int(power["value"])
	return [int(card["hp"]), attack]


func _dominates_sig(
	stats_a: Array,
	eff_a: Dictionary,
	cost_a: int,
	stats_b: Array,
	eff_b: Dictionary,
	cost_b: int
) -> bool:
	if cost_a > cost_b:
		return false
	if int(stats_a[0]) < int(stats_b[0]) or int(stats_a[1]) < int(stats_b[1]):
		return false
	for key in eff_b:
		if int(eff_a.get(key, 0)) < int(eff_b[key]):
			return false
	var strict := (
		int(stats_a[0]) != int(stats_b[0]) or int(stats_a[1]) != int(stats_b[1])
	)
	if not strict and eff_a.size() > eff_b.size():
		strict = true
	if not strict:
		for key in eff_b:
			if int(eff_a[key]) > int(eff_b[key]):
				strict = true
				break
	if not strict and cost_a < cost_b:
		strict = true
	return strict


func _clone_key(card: Dictionary, eff: Dictionary, stats: Array) -> String:
	var eff_names: Array = eff.keys()
	eff_names.sort()
	var eff_parts: Array = []
	for name in eff_names:
		eff_parts.append("%s=%d" % [str(name), int(eff[name])])
	var atk_parts: Array = []
	for power in card["power_list"]:
		var pname := str(power["name"])
		if pname == "melee" or pname == "ranged" or pname == "magic":
			atk_parts.append("%s=%d" % [pname, int(power["value"])])
	atk_parts.sort()
	return "%s|%s|%d|%d,%d|%s|%s" % [
		str(card["type"]),
		str(card["kind_list"]),
		int(card["cost"]),
		int(stats[0]),
		int(stats[1]),
		", ".join(atk_parts),
		", ".join(eff_parts),
	]
