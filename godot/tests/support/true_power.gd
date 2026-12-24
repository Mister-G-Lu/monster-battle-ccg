extends RefCounted

## Battle-measured deck strength for the campaign power probes.
##
## True Power is a deck's win percentage against a fixed gauntlet in real
## AI-vs-AI battles, with both side assignments played. It never reads card
## quality, rarity or score. Candidate decks use combat stats and cost only;
## every value shown by the probe still comes from measured battles.
##
## Enemy value 0..100 allows a deck size from 4 monsters + 4 items (lowest) up
## to 10 monsters + 10 items (highest). The ladder rules live here so probes
## and tests share one definition.

const Fixture = preload("res://tests/support/support.gd")
const FACTION_IDS := ["war", "fortune", "balance", "nature", "chaos"]
const MIN_MONSTERS := 4
const MAX_MONSTERS := 10
const MIN_ITEMS := 4
const MAX_ITEMS := 10
const MAX_COPIES := 2
const MAX_STEPS := 80
const DECK_COST_WEIGHT := 0.25
const BENCHMARK_SIZE := 7
const BENCHMARK_COST_WEIGHT := 0.25


## Allowed deck size at an enemy value. Values below 0 or above 100 clamp.
static func enemy_size_for_value(value: int) -> Dictionary:
	var clamped := clampi(value, 0, 100)
	var monster_extra := clampi(roundi(float(clamped) * float(MAX_MONSTERS - MIN_MONSTERS) / 100.0), 0, MAX_MONSTERS - MIN_MONSTERS)
	var item_extra := clampi(roundi(float(clamped) * float(MAX_ITEMS - MIN_ITEMS) / 100.0), 0, MAX_ITEMS - MIN_ITEMS)
	return {
		"monsters": MIN_MONSTERS + monster_extra,
		"items": MIN_ITEMS + item_extra,
	}


## Value label for a ladder rung with equal monster/item counts.
static func value_for_size(size: int) -> int:
	var clamped := clampi(size, MIN_MONSTERS, MAX_MONSTERS)
	return roundi(100.0 * float(clamped - MIN_MONSTERS) / float(MAX_MONSTERS - MIN_MONSTERS))


## Drawable enemy-pool cards: no tokens, boss-only cards or flags=0 cards.
## Campaign-random-pool elite reservations do not filter this balance ladder;
## elite cards stay in the pool so their win rates stay comparable.
static func enemy_pools(cards: Dictionary) -> Dictionary:
	var monsters: Array = []
	var items: Array = []
	var ids: Array = cards.keys()
	ids.sort()
	for raw_id in ids:
		var card: Dictionary = cards[raw_id]
		if str(card.get("pool", "")) != "enemy":
			continue
		if bool(card.get("token", false)) or bool(card.get("bossOnly", false)):
			continue
		if int(card.get("flags", 1)) == 0:
			continue
		var card_type := str(card.get("type", ""))
		if card_type == "monster":
			monsters.append(str(raw_id))
		elif card_type in ["equip", "armor"]:
			items.append(str(raw_id))
	return {"monsters": monsters, "items": items}


## Combat-stat proposal score for a monster. It ignores rarity and score.
static func monster_combat_rating(card: Dictionary, cost_weight: float) -> float:
	var hp := float(card.get("hp", 1))
	var magic := _power_value(card, "magic")
	var melee := _power_value(card, "melee")
	var ranged := _power_value(card, "ranged")
	var reach := _power_value(card, "reach") > 0.0
	var front_role := magic if magic > 0.0 else (melee if melee > 0.0 else -1.5)
	var back_role := magic if magic > 0.0 else (melee if (melee > 0.0 and reach) else (ranged if ranged > 0.0 else -1.5))
	var role := maxf(front_role, back_role)
	var value := 4.0 + hp * 0.45 + role * 1.6
	for power in card.get("power_list", []):
		if not power is Dictionary:
			continue
		var name := str(power.get("name", ""))
		if name in ["melee", "ranged", "magic", "reach"]:
			continue
		match name:
			"fear":
				value += 1.2
			"onslaught":
				value += 1.6
			"spoils":
				value += 0.8
			"rally":
				# Rally buffs every attacker. Higher values snowball the
				# board, so price them superlinearly: Rally 1 = 0.35,
				# Rally 2 = 1.05, Rally 3 = 2.45, Rally 4 = 5.25.
				value += 0.35 * (pow(2.0, float(power.get("value", 0))) - 1.0)
			"hexed", "unhealable":
				# Weakness-only keywords do not raise the proposal score.
				pass
			_:
				value += float(power.get("value", 0)) * 0.35
	var cost := float(card.get("cost", 0))
	return value / (1.0 + cost * cost_weight)


## Combat-stat proposal score for an item. It ignores rarity and score.
## Rally items stay linear in this pass; only monster candidate scoring uses
## the exponential Rally weight in monster_combat_rating.
# dup-ok: monster and item ratings scan the same power cards
static func item_combat_rating(card: Dictionary, cost_weight: float) -> float:
	var armor := float(card.get("hp", 0)) + _power_value(card, "boost")
	var attack := _power_value(card, "melee") + _power_value(card, "ranged") + _power_value(card, "magic")
	var reach := _power_value(card, "reach")
	var value := armor * 0.95 + attack * 1.6 + reach * 1.2
	for power in card.get("power_list", []):
		if not power is Dictionary:
			continue
		var name := str(power.get("name", ""))
		if name in ["melee", "ranged", "magic", "boost", "reach", "decay"]:
			# Decay is a drawback; it does not add item proposal value.
			continue
		value += float(power.get("value", 0)) * 0.7
	var cost := float(card.get("cost", 0))
	return value / (1.0 + cost * cost_weight)


## Copies are counted by name and kind, so level-up copies of the same
## monster count together (no level-2 + level-3 + level-4 stack).
static func _copy_key(card: Dictionary) -> String:
	var kinds: Array = (card.get("kind_list", []) as Array).duplicate()
	kinds.sort()
	return "%s|%s" % [str(card.get("name", "")), ",".join(PackedStringArray(kinds))]


static func _power_value(card: Dictionary, name: String) -> float:
	var total := 0.0
	for power in card.get("power_list", []):
		if power is Dictionary and str(power.get("name", "")) == name:
			total += float(power.get("value", 0))
	return total


## Build a deterministic enemy deck from the supplied pools. No rarity or
## score is read. Faction filter "" allows all kinds.
# dup-ok: allowed and neutral item pools share the same rating comparator
static func build_enemy_deck(
	cards: Dictionary,
	monster_pool: Array,
	item_pool: Array,
	monster_count: int,
	item_count: int,
	monster_cost_weight: float,
	item_cost_weight: float,
	faction_filter: String = ""
) -> Dictionary:
	var allowed_monsters: Array = []
	for raw_id in monster_pool:
		var card: Dictionary = cards[str(raw_id)]
		if not faction_filter.is_empty() and not (faction_filter in card.get("kind_list", [])):
			continue
		allowed_monsters.append(str(raw_id))
	allowed_monsters.sort_custom(func(a, b):
		var rating_a := monster_combat_rating(cards[str(a)], monster_cost_weight)
		var rating_b := monster_combat_rating(cards[str(b)], monster_cost_weight)
		if not is_equal_approx(rating_a, rating_b):
			return rating_a > rating_b
		return str(a) < str(b)
	)
	var monsters: Array = []
	var monster_counts: Dictionary = {}
	for id in allowed_monsters:
		if monsters.size() >= monster_count:
			break
		var monster_key := _copy_key(cards[str(id)])
		if int(monster_counts.get(monster_key, 0)) >= MAX_COPIES:
			continue
		monsters.append(str(id))
		monster_counts[monster_key] = int(monster_counts.get(monster_key, 0)) + 1
	var allowed_items: Array = []
	var neutral_items: Array = []
	for raw_id in item_pool:
		var item: Dictionary = cards[str(raw_id)]
		var kinds: Array = item.get("kind_list", [])
		var is_neutral := "all" in kinds
		if is_neutral:
			neutral_items.append(str(raw_id))
		if faction_filter.is_empty() or is_neutral or faction_filter in kinds:
			allowed_items.append(str(raw_id))
	allowed_items.sort_custom(func(a, b):
		var rating_a := item_combat_rating(cards[str(a)], item_cost_weight)
		var rating_b := item_combat_rating(cards[str(b)], item_cost_weight)
		if not is_equal_approx(rating_a, rating_b):
			return rating_a > rating_b
		return str(a) < str(b)
	)
	neutral_items.sort_custom(func(a, b):
		var rating_a := item_combat_rating(cards[str(a)], item_cost_weight)
		var rating_b := item_combat_rating(cards[str(b)], item_cost_weight)
		if not is_equal_approx(rating_a, rating_b):
			return rating_a > rating_b
		return str(a) < str(b)
	)
	var items: Array = []
	var item_counts: Dictionary = {}
	for pass_items in [allowed_items, neutral_items]:
		for raw_id in pass_items:
			if items.size() >= item_count:
				break
			var id := str(raw_id)
			var item_key := _copy_key(cards[id])
			if int(item_counts.get(item_key, 0)) >= MAX_COPIES:
				continue
			var trial: Array = items.duplicate()
			trial.append(id)
			if not items_attachable(monsters, trial, cards):
				continue
			items.append(id)
			item_counts[item_key] = int(item_counts.get(item_key, 0)) + 1
		if items.size() >= item_count:
			break
	return {
		"name": "enemy",
		"monsters": monsters,
		"items": items,
	}


## Fixed True Power gauntlet: one mono-faction 7M+7I enemy deck per faction,
## built with the same non-rarity stats/cost proposal rule. The five decks are
## similar in size and strength, so a deck cannot farm one weak faction.
static func benchmark_field(cards: Dictionary, pools: Dictionary) -> Array:
	var field: Array = []
	for raw_faction in FACTION_IDS:
		var faction := str(raw_faction)
		var deck := build_enemy_deck(
			cards, pools.monsters, pools.items, BENCHMARK_SIZE, BENCHMARK_SIZE,
			BENCHMARK_COST_WEIGHT, BENCHMARK_COST_WEIGHT, faction
		)
		deck["name"] = "benchmark_%s" % faction
		field.append(deck)
	return field


## Maxed enemy deck: fills all 10 monster slots and all 10 item slots with the
## best balanced combat-stat cards (cost budget weight 0.25). No rarity/score.
static func build_max_enemy_deck(cards: Dictionary, pools: Dictionary) -> Dictionary:
	return build_enemy_deck(
		cards, pools.monsters, pools.items, MAX_MONSTERS, MAX_ITEMS,
		DECK_COST_WEIGHT, DECK_COST_WEIGHT, ""
	)


## Trim the max enemy deck to a smaller rung. Lower values use fewer cards
## from the same maxed deck; the size-10 prefix is the full deck.
static func nested_enemy_deck(cards: Dictionary, max_deck: Dictionary, size: int) -> Dictionary:
	var clamped := clampi(size, MIN_MONSTERS, MAX_MONSTERS)
	var all_monsters: Array = max_deck.get("monsters", [])
	var all_items: Array = max_deck.get("items", [])
	var monsters: Array = all_monsters.slice(0, mini(clamped, all_monsters.size()))
	var items: Array = []
	for raw_id in all_items:
		if items.size() >= clamped:
			break
		var trial: Array = items.duplicate()
		trial.append(str(raw_id))
		if items_attachable(monsters, trial, cards):
			items = trial
	return {
		"name": "nested_%dx%d" % [clamped, clamped],
		"monsters": monsters,
		"items": items,
	}


## Five solo starter decks in canonical faction order.
static func starter_field(factions_doc: Dictionary) -> Array:
	var by_id: Dictionary = {}
	for entry in factions_doc.get("factions", []):
		if entry is Dictionary:
			by_id[str(entry.get("id", ""))] = entry
	var field: Array = []
	for faction in FACTION_IDS:
		if not by_id.has(str(faction)):
			continue
		var starter: Dictionary = by_id[str(faction)].get("starter", {})
		field.append({
			"name": str(faction),
			"monsters": (starter.get("monsters", []) as Array).duplicate(),
			"items": (starter.get("items", []) as Array).duplicate(),
		})
	return field


static func balance_starter(factions_doc: Dictionary) -> Dictionary:
	for deck in starter_field(factions_doc):
		if str(deck.name) == "balance":
			return deck
	return {}


static func _item_fits_monster(item: Dictionary, monster: Dictionary) -> bool:
	var item_kinds: Array = item.get("kind_list", [])
	if "all" in item_kinds:
		return true
	for kind in item_kinds:
		if kind in monster.get("kind_list", []):
			return true
	return false


## True when every item can attach to a different selected monster.
static func items_attachable(monsters: Array, items: Array, cards: Dictionary) -> bool:
	if items.size() > monsters.size():
		return false
	var match_for_monster: Dictionary = {}
	for item_index in range(items.size()):
		var seen: Dictionary = {}
		if not _augment_match(item_index, monsters, items, cards, seen, match_for_monster):
			return false
	return true


static func _augment_match(
	item_index: int,
	monsters: Array,
	items: Array,
	cards: Dictionary,
	seen: Dictionary,
	match_for_monster: Dictionary
) -> bool:
	var item: Dictionary = cards[str(items[item_index])]
	for monster_index in range(monsters.size()):
		if seen.has(monster_index):
			continue
		var monster: Dictionary = cards[str(monsters[monster_index])]
		if not _item_fits_monster(item, monster):
			continue
		seen[monster_index] = true
		var previous: int = int(match_for_monster.get(monster_index, -1))
		if previous == -1 or _augment_match(previous, monsters, items, cards, seen, match_for_monster):
			match_for_monster[monster_index] = item_index
			return true
	return false


## Check one ladder deck's shape and legality.
static func validate_enemy_deck(cards: Dictionary, deck: Dictionary, expected_monsters: int, expected_items: int) -> Array:
	var errors: Array = []
	var monsters: Array = deck.get("monsters", [])
	var items: Array = deck.get("items", [])
	if monsters.size() != expected_monsters:
		errors.append("expected %d monsters, got %d" % [expected_monsters, monsters.size()])
	if items.size() != expected_items:
		errors.append("expected %d items, got %d" % [expected_items, items.size()])
	var counts: Dictionary = {}
	for raw_id in monsters + items:
		var id := str(raw_id)
		if not cards.has(id):
			errors.append("unknown card %s" % id)
			continue
		var card: Dictionary = cards[id]
		var key := _copy_key(card)
		counts[key] = int(counts.get(key, 0)) + 1
		if int(counts[key]) > MAX_COPIES:
			errors.append("card %s has %d copies (max %d)" % [key, int(counts[key]), MAX_COPIES])
		if str(card.get("pool", "")) != "enemy":
			errors.append("card %s is not in the enemy pool" % id)
		if bool(card.get("token", false)) or bool(card.get("bossOnly", false)) or int(card.get("flags", 1)) == 0:
			errors.append("card %s is not drawable" % id)
	for raw_id in monsters:
		if cards.has(str(raw_id)) and str(cards[str(raw_id)].get("type", "")) != "monster":
			errors.append("card %s is not a monster" % str(raw_id))
	for raw_id in items:
		if cards.has(str(raw_id)) and str(cards[str(raw_id)].get("type", "")) not in ["equip", "armor"]:
			errors.append("card %s is not an equip or armor" % str(raw_id))
	if errors.is_empty() and not items_attachable(monsters, items, cards):
		errors.append("items cannot all attach to different monsters")
	return errors


## Play one seeded duel with both side assignments. a_wins counts deck_a wins.
static func duel(
	cards: Dictionary,
	base_setup: Dictionary,
	deck_a: Dictionary,
	deck_b: Dictionary,
	seeds: int,
	seed_base: int
) -> Dictionary:
	var rounds := 0
	var timeouts := 0
	var errors: Array = []
	var wins := 0
	var games := 0
	var pair_seeds := maxi(1, seeds)
	for side in range(2):
		var player_deck: Dictionary = deck_a if side == 0 else deck_b
		var enemy_deck: Dictionary = deck_b if side == 0 else deck_a
		for seed_index in range(pair_seeds):
			var setup: Dictionary = base_setup.duplicate(true)
			setup["battle_id"] = "true_power_probe"
			setup["title"] = "True Power Probe"
			setup["own_user_id"] = "player"
			setup["enemy_name"] = str(enemy_deck.get("name", "enemy"))
			setup["player_deck"] = {
				"name": str(player_deck.get("name", "player")),
				"monsters": (player_deck.get("monsters", []) as Array).duplicate(),
				"items": (player_deck.get("items", []) as Array).duplicate(),
			}
			setup["enemy_deck"] = {
				"name": str(enemy_deck.get("name", "enemy")),
				"monsters": (enemy_deck.get("monsters", []) as Array).duplicate(),
				"items": (enemy_deck.get("items", []) as Array).duplicate(),
			}
			setup.erase("enemy_power")
			setup.erase("opening_hand")
			setup.erase("enemy_opening_deploy_limit")
			setup["enemy_hp_bonus"] = 0
			setup["player_crystal_bonus"] = 0
			setup["player_crystal_penalty"] = 0
			var game_seed := seed_base + side * 100003 + seed_index * 37
			var result: Dictionary = Fixture.auto_battle(cards, setup, game_seed, MAX_STEPS)
			if not bool(result.get("ok", false)):
				errors.append(str(result.get("error", "unknown battle error")))
				continue
			games += 1
			rounds += int(result.get("rounds", 0))
			if bool(result.get("timeout", false)):
				timeouts += 1
			var a_won := str(result.get("winner", "")) == ("player" if side == 0 else "enemy")
			if a_won:
				wins += 1
	return {
		"ok": errors.is_empty(),
		"error": "; ".join(PackedStringArray(errors)),
		"wins": wins,
		"games": games,
		"win_pct": 0.0 if games == 0 else 100.0 * float(wins) / float(games),
		"rounds": 0.0 if games == 0 else float(rounds) / float(games),
		"timeouts": timeouts,
	}


## True Power: win percentage against every deck in the gauntlet, both sides.
# dup-ok: duel and true-power summaries return the same result fields
static func measure_true_power(
	cards: Dictionary,
	base_setup: Dictionary,
	deck: Dictionary,
	gauntlet: Array,
	seeds: int,
	seed_base: int
) -> Dictionary:
	var wins := 0
	var games := 0
	var rounds := 0.0
	var timeouts := 0
	var errors: Array = []
	for opponent_index in range(gauntlet.size()):
		var result := duel(
			cards, base_setup, deck, gauntlet[opponent_index], seeds,
			seed_base + opponent_index * 1009
		)
		if not bool(result.get("ok", false)):
			errors.append(str(result.get("error", "unknown battle error")))
			continue
		wins += int(result.get("wins", 0))
		games += int(result.get("games", 0))
		rounds += float(result.get("rounds", 0.0)) * float(result.get("games", 0))
		timeouts += int(result.get("timeouts", 0))
	return {
		"ok": errors.is_empty(),
		"error": "; ".join(PackedStringArray(errors)),
		"wins": wins,
		"games": games,
		"win_pct": 0.0 if games == 0 else 100.0 * float(wins) / float(games),
		"rounds": 0.0 if games == 0 else rounds / float(games),
		"timeouts": timeouts,
	}
