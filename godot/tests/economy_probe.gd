extends SceneTree

## Headless crystal-economy probe for the player side.
##
## Run from the godot/ directory:
##   ./tools/Godot_v4.7.1-stable_win64_console.exe --headless --path . \
##     -s res://tests/economy_probe.gd -- --seeds 25
##
## It measures three things with the same AI and engine as balance_sim.gd:
##   1. How many crystals a cheap low-curve deck and a random deck have at the
##      start and end of each preparation phase (all 5 factions x 5 random
##      mono-faction opponents x seeds games each).
##   2. How often Sabershark (the only cost-6 player monster) gets deployed in
##      the cheap Nature deck: no Sabershark, natural draw, forced opening.
##   3. When a 9-HP faction boss body can be deployed at printed costs 5, 6,
##      and 7 when it is forced into the opening hand. Cost 5/7 are probe
##      variants only; the proposals in docs/FINISHER_DESIGN.md use cost 6.
##
## Pools are built from the real player card data before the test bosses are
## injected, so random opposition decks stay clean.

const ContentLoader = preload("res://scripts/core/content_loader.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")

const FACTIONS := ["war", "fortune", "balance", "nature", "chaos"]
const MAX_STEPS := 80
const THRESHOLDS := [4, 5, 6, 7]
const BUCKET_KEYS := ["1", "2", "3", "4", "5", "6-7", "8+"]
const NEUTRAL_CONSUMES := ["40003", "40012"]  # Potion, Dragon'S Tear

const TEST_BOSSES := {
	"war": {"id": "990001", "base": "110031", "name": "Test Warlord", "powers": [["melee", 5], ["trample", 1], ["breaker", 1]]},
	"fortune": {"id": "990002", "base": "120061", "name": "Test Wyrm", "powers": [["ranged", 5], ["drain_crystal", 1], ["stealth", 1]]},
	"balance": {"id": "990003", "base": "130061", "name": "Test Archon", "powers": [["magic", 5], ["antimagic", 1], ["mshield", 1]]},
	"nature": {"id": "990004", "base": "140131", "name": "Test Shark", "powers": [["melee", 5], ["thorns", 2], ["regenerate", 1]]},
	"chaos": {"id": "990005", "base": "150141", "name": "Test Sovereign", "powers": [["magic", 4], ["demoralize", 2], ["disarm", 1]]},
}

var cards: Dictionary = {}
var pools: Dictionary = {}
var errors: Array = []


func _initialize() -> void:
	var loaded: Dictionary = ContentLoader.load_game_content(
		"res://data/cards_player.json",
		"res://data/cards_enemy.json",
		"res://data/battle_setup.json"
	)
	if not bool(loaded.get("ok", false)):
		printerr("Content load failed: %s" % str(loaded.get("error", "unknown")))
		quit(1)
		return
	cards = loaded.cards
	_build_pools()
	_inject_test_bosses()
	var seeds := maxi(1, int(_arg("seeds", "25")))
	var cheap := _cheap_decks()

	print("=== CHEAP FACTION DECKS (10 cheapest distinct monsters, cheapest gear) ===")
	for faction in FACTIONS:
		var deck: Dictionary = cheap[faction]
		var monster_cost := 0
		for id in deck.monsters:
			monster_cost += int(cards[id].cost)
		var item_cost := 0
		for id in deck.items:
			item_cost += int(cards[id].cost)
		print("  %-8s monster avg %.2f, item avg %.2f" % [
			faction,
			float(monster_cost) / float(deck.monsters.size()),
			float(item_cost) / float(deck.items.size()),
		])

	var cheap_total := _fresh()
	for fi in range(FACTIONS.size()):
		for oi in range(FACTIONS.size()):
			for s in range(seeds):
				var game_seed: int = 400000 + fi * 10007 + oi * 1009 + s * 37
				var opp_deck: Dictionary = _random_deck(FACTIONS[oi], game_seed, fi * 1000 + oi * 50 + s)
				_play(cheap[FACTIONS[fi]], opp_deck, game_seed, cheap_total)

	var random_total := _fresh()
	for fi in range(FACTIONS.size()):
		for oi in range(FACTIONS.size()):
			for s in range(seeds):
				var game_seed: int = 600000 + fi * 10007 + oi * 1009 + s * 37
				var own_deck: Dictionary = _random_deck(FACTIONS[fi], game_seed, fi * 500 + oi * 50 + s)
				var opp_deck: Dictionary = _random_deck(FACTIONS[oi], game_seed + 7919, fi * 500 + oi * 50 + s + 1)
				_play(own_deck, opp_deck, game_seed, random_total)

	print("")
	print("=== CRYSTAL BUCKETS BY ROUND (%d cheap games, player side) ===" % int(cheap_total.games))
	_print_buckets(cheap_total)
	print("")
	print("=== CRYSTAL BUCKETS BY ROUND (%d random games, player side) ===" % int(random_total.games))
	_print_buckets(random_total)

	print("")
	print("=== SABERSHARK IN CHEAP NATURE DECK ===")
	_saber_test(cheap, seeds)

	print("")
	print("=== TEST BOSS CASTABILITY (forced opening hand; cost 5/6/7) ===")
	_boss_cast_test(cheap, seeds)

	if not errors.is_empty():
		for line in errors:
			printerr(line)
		quit(1)
		return
	quit(0)


func _arg(key: String, fallback: String) -> String:
	var raw: Array = OS.get_cmdline_user_args()
	for i in range(raw.size() - 1):
		if str(raw[i]) == "--" + key:
			return str(raw[i + 1])
	return fallback


func _has_kind(card: Dictionary, faction: String) -> bool:
	for kind in card.get("kind_list", []):
		if str(kind) == faction:
			return true
	return false


func _build_pools() -> void:
	for faction in FACTIONS:
		pools[faction] = {"monsters": [], "equips": [], "armors": []}
	for card in cards.values():
		if str(card.get("pool", "")) != "player":
			continue
		var card_type := str(card.get("type", ""))
		for faction in FACTIONS:
			if not _has_kind(card, faction):
				continue
			match card_type:
				"monster":
					pools[faction].monsters.append(str(card.id))
				"equip":
					pools[faction].equips.append(str(card.id))
				"armor":
					pools[faction].armors.append(str(card.id))


func _inject_test_bosses() -> void:
	for faction in FACTIONS:
		var spec: Dictionary = TEST_BOSSES[faction]
		var template: Dictionary = cards[str(spec.base)].duplicate(true)
		var powers: Array = []
		for power in spec.powers:
			powers.append({"name": str(power[0]), "value": int(power[1]), "target_type": "enemy", "type": "active"})
		template["id"] = str(spec.id)
		template["name"] = str(spec.name)
		template["cost"] = 6
		template["hp"] = 9
		template["quality"] = "rarity"
		template["pool"] = "player"
		template["level"] = 1
		template["power_list"] = powers
		template["description"] = str(spec.name)
		cards[str(spec.id)] = template


func _cheap_decks() -> Dictionary:
	var out: Dictionary = {}
	for faction in FACTIONS:
		var pool: Dictionary = pools[faction]
		var monsters: Array = pool.monsters.duplicate()
		monsters.sort_custom(func(a, b): return _cheaper(a, b))
		var equips: Array = pool.equips.duplicate()
		equips.sort_custom(func(a, b): return _cheaper(a, b))
		var armors: Array = pool.armors.duplicate()
		armors.sort_custom(func(a, b): return _cheaper(a, b))
		out[faction] = {
			"monsters": monsters.slice(0, 10),
			"items": equips.slice(0, 3) + armors.slice(0, 2) + NEUTRAL_CONSUMES,
		}
	return out


func _cheaper(a: String, b: String) -> bool:
	var cost_a := int(cards[a].cost)
	var cost_b := int(cards[b].cost)
	if cost_a != cost_b:
		return cost_a < cost_b
	return a < b


func _random_deck(faction: String, seed_value: int, salt: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + salt * 131 + FACTIONS.find(faction) * 17 + 1
	var pool: Dictionary = pools[faction]
	var monsters: Array = []
	var items: Array = []
	_take_random(pool.monsters, 10, rng, monsters)
	_take_random(pool.equips, 3, rng, items)
	_take_random(pool.armors, 2, rng, items)
	items.append_array(NEUTRAL_CONSUMES)
	return {"monsters": monsters, "items": items}


func _take_random(source: Array, count: int, rng: RandomNumberGenerator, out: Array) -> void:
	var copy := source.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	for i in range(mini(count, copy.size())):
		out.append(copy[i])


func _fresh() -> Dictionary:
	var buckets := {}
	for label in BUCKET_KEYS:
		buckets[label] = {"turns": 0, "start_sum": 0, "end_sum": 0, "start_ge6": 0, "end_ge6": 0, "end_ge7": 0}
	return {
		"games": 0, "wins": 0, "rounds": 0, "turns": 0,
		"start_sum": 0, "end_sum": 0, "spent": 0, "sac_gain": 0,
		"buckets": buckets,
	}


func _fresh_extra() -> Dictionary:
	return {"seen_in_hand": 0, "seen_afford": 0, "seen_afford_slot": 0, "played": 0, "rounds": []}


func _bucket_for_round(round_number: int) -> String:
	if round_number <= 5:
		return str(round_number)
	if round_number <= 7:
		return "6-7"
	return "8+"


func _play(
	own_deck: Dictionary, opp_deck: Dictionary, seed_value: int, stats: Dictionary,
	extra: Dictionary = {}, track_id: String = "", force_opening := false
) -> void:
	var setup := {
		"battle_id": "economy_probe",
		"title": "Economy Probe",
		"max_rounds": 50,
		"player_deck": own_deck,
		"enemy_deck": opp_deck,
		"own_user_id": "player",
		"enemy_name": "Enemy",
	}
	if force_opening and not track_id.is_empty():
		setup["opening_hand"] = {"monsters": [track_id], "items": []}
	var engine = BattleEngine.new(cards, setup, seed_value)
	engine.start()
	engine.take_commands()
	var steps := 0
	var played := false
	while not engine.is_over and steps < MAX_STEPS:
		var before := int(engine.own.cur_crystal)
		if not track_id.is_empty() and _hand_has_monster(engine, track_id):
			extra.seen_in_hand += 1
			if before >= int(cards[track_id].cost):
				extra.seen_afford += 1
				if engine.own.get_cur_monster_slot_pos() >= 0:
					extra.seen_afford_slot += 1
		engine.ai_prep_for(engine.own, engine.enemy)
		var cmds: Array = engine.take_commands()
		var after := int(engine.own.cur_crystal)
		var prev := before
		for command in cmds:
			var cmd_name := str(command.get("cmd", ""))
			var data: Dictionary = command.get("data", {})
			if not data.has("sync_crystal"):
				continue
			var sync := int(data.sync_crystal)
			if cmd_name == "cmd_battle_move":
				stats.spent += maxi(0, prev - sync)
			elif cmd_name == "cmd_battle_discard":
				stats.sac_gain += maxi(0, sync - prev)
			prev = sync
		stats.turns += 1
		stats.start_sum += before
		stats.end_sum += after
		var bucket: Dictionary = stats.buckets[_bucket_for_round(engine.round)]
		bucket.turns += 1
		bucket.start_sum += before
		bucket.end_sum += after
		if before >= 6:
			bucket.start_ge6 += 1
		if after >= 6:
			bucket.end_ge6 += 1
		if after >= 7:
			bucket.end_ge7 += 1
		if not track_id.is_empty() and not played and _board_has_monster(engine, track_id):
			played = true
			extra.played += 1
			extra.rounds.append(engine.round)
		if engine.is_over:
			break
		var move_error: String = engine.handle_attack()
		if not move_error.is_empty():
			errors.append("seed %d: handle_attack returned %s" % [seed_value, move_error])
			return
		engine.take_commands()
		steps += 1
	if not engine.is_over:
		errors.append("seed %d did not finish in %d steps" % [seed_value, MAX_STEPS])
		return
	stats.games += 1
	stats.rounds += engine.round
	if str(engine.win_user_id) == "player":
		stats.wins += 1


func _hand_has_monster(engine, id: String) -> bool:
	for card in engine.own.hand_card:
		if card is Dictionary and str(card.get("id", "")) == id:
			return true
	return false


func _board_has_monster(engine, id: String) -> bool:
	for slot in engine.own.battle_slot:
		if slot != null and slot.monster != null and str(slot.monster.get("id", "")) == id:
			return true
	return false


func _pct(numerator: int, denominator: int) -> String:
	if denominator <= 0:
		return "n/a"
	return "%.1f%%" % (100.0 * float(numerator) / float(denominator))


func _print_buckets(stats: Dictionary) -> void:
	var turns := int(stats.turns)
	print("  rounds1-3 end_avg %.2f; spent per turn %.2f; sacrifice gain per turn %.2f" % [
		(float(stats.buckets["1"].end_sum) + float(stats.buckets["2"].end_sum) + float(stats.buckets["3"].end_sum)) / maxf(1.0, float(stats.buckets["1"].turns + stats.buckets["2"].turns + stats.buckets["3"].turns)),
		float(stats.spent) / maxf(1.0, float(turns)),
		float(stats.sac_gain) / maxf(1.0, float(turns)),
	])
	for label in BUCKET_KEYS:
		var bucket: Dictionary = stats.buckets[label]
		var n := int(bucket.turns)
		print("  round %-4s turns %4d start_avg %5.2f end_avg %5.2f start>=6 %5s end>=6 %5s end>=7 %5s" % [
			label, n,
			float(bucket.start_sum) / maxf(1.0, float(n)),
			float(bucket.end_sum) / maxf(1.0, float(n)),
			_pct(int(bucket.start_ge6), n), _pct(int(bucket.end_ge6), n), _pct(int(bucket.end_ge7), n),
		])


func _median_round(rounds: Array) -> int:
	if rounds.is_empty():
		return 0
	var values: Array = rounds.duplicate()
	values.sort()
	return int(values[values.size() / 2])


func _saber_test(cheap: Dictionary, seeds: int) -> void:
	for variant in ["no_saber", "saber_draw", "saber_opening"]:
		var stats := _fresh()
		var extra := _fresh_extra()
		for oi in range(FACTIONS.size()):
			for s in range(seeds):
				var game_seed: int = 700000 + oi * 1009 + s * 37
				var deck: Dictionary = cheap["nature"].duplicate(true)
				if variant != "no_saber":
					deck.monsters[deck.monsters.size() - 1] = "140131"
				var opp_deck: Dictionary = _random_deck(FACTIONS[oi], game_seed, oi * 100 + s)
				_play(deck, opp_deck, game_seed, stats, extra,
					"" if variant == "no_saber" else "140131", variant == "saber_opening")
		print("  %-14s games %3d win %5s played %3d/%3d median_first_round %2d" % [
			variant, stats.games, _pct(int(stats.wins), int(stats.games)),
			int(extra.played), int(stats.games), _median_round(extra.rounds),
		])


func _boss_cast_test(cheap: Dictionary, seeds: int) -> void:
	for faction in FACTIONS:
		var boss_id := str(TEST_BOSSES[faction].id)
		for cost in [5, 6, 7]:
			cards[boss_id]["cost"] = cost
			var stats := _fresh()
			var extra := _fresh_extra()
			for oi in range(FACTIONS.size()):
				for s in range(seeds):
					var game_seed: int = 800000 + oi * 1009 + s * 37
					var deck: Dictionary = cheap[faction].duplicate(true)
					deck.monsters[deck.monsters.size() - 1] = boss_id
					var opp_deck: Dictionary = _random_deck(FACTIONS[oi], game_seed, oi * 100 + s)
					_play(deck, opp_deck, game_seed, stats, extra, boss_id, true)
			print("  %-8s c%d win %5s deployed %3d/%3d median_first_round %2d" % [
				faction, cost, _pct(int(stats.wins), int(stats.games)),
				int(extra.played), int(stats.games), _median_round(extra.rounds),
			])
