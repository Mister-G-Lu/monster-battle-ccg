extends SceneTree

## Headless True Power probe: builds one maxed enemy deck (10 monsters + 10
## items), trims it into the value ladder, and measures both sides with real
## AI-vs-AI battles. True Power never reads card rarity or score.
##
## Run from the godot/ directory:
##   godot --headless --path . -s res://tests/simulations/power_probe.gd -- --seeds 12 --battle-seeds 40
##
## Enemy value runs from 0 (4 monsters + 4 items) to 100 (10 + 10). Lower values
## use fewer cards cut from the same maxed deck; value 100 is the full 10 + 10
## deck. The values are 0, 17, 33, 50, 67, 83, 100.
##
## True Power is the win percentage against the fixed benchmark gauntlet: one
## mono-faction 7M+7I enemy deck per faction, built with the same non-rarity
## stats/cost rule. Both side assignments are played so side bias cancels.
## Options:
##   --seeds N        seeds per side for ladder and True Power ratings (default 12)
##   --battle-seeds N seeds per side for Balance vs value deck battles (default 40)
##   --base-seed N    base seed (default 20261223)

const Fixture = preload("res://tests/support/support.gd")
const TruePower = preload("res://tests/support/true_power.gd")
const LADDER_SEED_BASE := 810000
const BALANCE_SEED_BASE := 910000
const FIELD_SEED_BASE := 1010000

var cards: Dictionary = {}
var base_setup: Dictionary = {}
var factions_doc: Dictionary = {}
var pools: Dictionary = {}
var benchmark: Array = []
var balance_starter: Dictionary = {}
var args: Dictionary = {}
var seeds := 12
var battle_seeds := 40
var base_seed := 20261223
var errors: Array = []


func _initialize() -> void:
	var loaded: Dictionary = Fixture.load_sim_content()
	if loaded.is_empty():
		quit(1)
		return
	cards = loaded.cards
	base_setup = loaded.setup
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/factions.json"))
	if not parsed is Dictionary:
		printerr("factions.json is not an object")
		quit(1)
		return
	factions_doc = parsed
	args = Fixture.parse_args(OS.get_cmdline_user_args())
	var seeds_value := _read_positive_int("seeds", seeds)
	var battle_value := _read_positive_int("battle-seeds", battle_seeds)
	if seeds_value < 0 or battle_value < 0:
		_usage_abort()
		return
	seeds = seeds_value
	battle_seeds = battle_value
	var base_seed_raw := str(args.get("base-seed", str(base_seed)))
	if not base_seed_raw.is_valid_int():
		errors.append("--base-seed needs a whole number, got '%s'" % base_seed_raw)
		_usage_abort()
		return
	base_seed = int(base_seed_raw)
	pools = TruePower.enemy_pools(cards)
	benchmark = TruePower.benchmark_field(cards, pools)
	balance_starter = TruePower.balance_starter(factions_doc)
	if benchmark.is_empty() or balance_starter.is_empty() or pools.monsters.is_empty() or pools.items.is_empty():
		errors.append("Missing benchmark, Balance starter or enemy pools")
		_abort()
		return
	for entry in benchmark:
		var field_errors: Array = TruePower.validate_enemy_deck(
			cards, entry, TruePower.BENCHMARK_SIZE, TruePower.BENCHMARK_SIZE
		)
		if not field_errors.is_empty():
			errors.append("Invalid benchmark %s: %s" % [str(entry.get("name", "?")), "; ".join(PackedStringArray(field_errors))])
	if not errors.is_empty():
		_abort()
		return
	_run()


func _run() -> void:
	print("=== True Power probe ===")
	print("True Power = measured win%% vs the %d-deck benchmark gauntlet (%dM+%dI mono enemy decks), both sides, never rarity/score." % [
		benchmark.size(), TruePower.BENCHMARK_SIZE, TruePower.BENCHMARK_SIZE,
	])
	print("Ladder and True Power seeds per side: %d | Balance battle seeds per side: %d | base seed: %d" % [
		seeds, battle_seeds, base_seed,
	])
	print("")
	var max_deck: Dictionary = TruePower.build_max_enemy_deck(cards, pools)
	var max_errors: Array = TruePower.validate_enemy_deck(
		cards, max_deck, TruePower.MAX_MONSTERS, TruePower.MAX_ITEMS
	)
	if not max_errors.is_empty():
		errors.append("max enemy deck: %s" % "; ".join(PackedStringArray(max_errors)))
		_abort()
		return
	max_deck["name"] = "max_enemy"
	print("=== Max enemy deck (10M+10I, full, balanced cost weight %.2f) ===" % TruePower.DECK_COST_WEIGHT)
	print("  monsters: %s" % _deck_names(max_deck.monsters))
	print("  items:    %s" % _deck_names(max_deck.items))
	print("")
	var ladder: Array = _build_ladder(max_deck)
	if ladder.size() != TruePower.MAX_MONSTERS - TruePower.MIN_MONSTERS + 1:
		_abort()
		return
	print("=== Enemy value ladder (nested cuts of the max enemy; value 100 = 10M+10I) ===")
	for entry in ladder:
		print("  value=%3d  deck=%2dM+%2dI  True Power=%5.1f%% (%d/%d)  timeouts=%d  avg rounds=%.1f" % [
			int(entry.value), entry.deck.monsters.size(), entry.deck.items.size(),
			float(entry.true_power.win_pct), int(entry.true_power.wins), int(entry.true_power.games),
			int(entry.true_power.timeouts), float(entry.true_power.rounds),
		])
		print("    monsters: %s" % _deck_names(entry.deck.monsters))
		print("    items:    %s" % _deck_names(entry.deck.items))
	print("")
	var starter_power := TruePower.measure_true_power(
		cards, base_setup, balance_starter, benchmark, seeds, base_seed + FIELD_SEED_BASE
	)
	if not bool(starter_power.get("ok", false)):
		errors.append("Balance starter True Power: %s" % str(starter_power.get("error", "?")))
		_abort()
		return
	print("=== Balance starter (10M+7I) ===")
	print("  True Power = %.1f%% (%d/%d), timeouts=%d, avg rounds=%.1f vs the fixed benchmark gauntlet" % [
		float(starter_power.win_pct), int(starter_power.wins), int(starter_power.games),
		int(starter_power.timeouts), float(starter_power.rounds),
	])
	print("  Direct battles vs each enemy value (both sides, %d seed(s) per side):" % battle_seeds)
	var direct_rows: Array = []
	var direct_timeouts := 0
	for entry in ladder:
		var result := TruePower.duel(
			cards, base_setup, balance_starter, entry.deck, battle_seeds,
			base_seed + BALANCE_SEED_BASE + int(entry.value) * 37
		)
		if not bool(result.get("ok", false)):
			errors.append("Balance vs value %d: %s" % [int(entry.value), str(result.get("error", "?"))])
			continue
		direct_timeouts += int(result.timeouts)
		direct_rows.append({
			"value": int(entry.value),
			"win_pct": float(result.win_pct),
		})
		print("    value=%3d (%2dM+%2dI): Balance wins %5.1f%% (%d/%d)  timeouts=%d  avg rounds=%.1f" % [
			int(entry.value), entry.deck.monsters.size(), entry.deck.items.size(),
			float(result.win_pct), int(result.wins), int(result.games),
			int(result.timeouts), float(result.rounds),
		])
	var ladder_timeouts := 0
	for entry in ladder:
		ladder_timeouts += int(entry.true_power.timeouts)
	if ladder_timeouts > 0 or int(starter_power.timeouts) > 0 or direct_timeouts > 0:
		print("  Note: timeouts are counted in win rates (ladder=%d, Balance True Power=%d, direct=%d)." % [
			ladder_timeouts, int(starter_power.timeouts), direct_timeouts,
		])
	if direct_rows.size() != ladder.size():
		_abort()
		return
	var even_value = _interpolate_value(direct_rows, 50.0, "win_pct")
	var power_value = _interpolate_value(ladder, float(starter_power.win_pct), "tp")
	print("")
	print("Equivalent enemy value for Balance starter:")
	if even_value == null:
		print("  Even-odds value: not bracketed by this ladder")
	else:
		print("  Even-odds value (Balance 50%% direct win rate): %.1f / 100" % float(even_value))
	if power_value == null:
		print("  True-Power-matched value: not bracketed by this ladder")
	else:
		print("  True-Power-matched value (same True Power as Balance starter, %.1f%%): %.1f / 100" % [
			float(starter_power.win_pct), float(power_value),
		])
	if not errors.is_empty():
		_abort()
		return
	quit(0)


func _build_ladder(max_deck: Dictionary) -> Array:
	var ladder: Array = []
	for size in range(TruePower.MIN_MONSTERS, TruePower.MAX_MONSTERS + 1):
		var value := TruePower.value_for_size(size)
		var deck := TruePower.nested_enemy_deck(cards, max_deck, size)
		deck["name"] = "value_%d" % value
		var deck_errors: Array = TruePower.validate_enemy_deck(cards, deck, size, size)
		if not deck_errors.is_empty():
			errors.append("value %d deck: %s" % [value, "; ".join(PackedStringArray(deck_errors))])
			continue
		var true_power := TruePower.measure_true_power(
			cards, base_setup, deck, benchmark, seeds,
			base_seed + LADDER_SEED_BASE + value * 37
		)
		if not bool(true_power.get("ok", false)):
			errors.append("value %d True Power: %s" % [value, str(true_power.get("error", "?"))])
			continue
		ladder.append({
			"value": value,
			"deck": deck,
			"true_power": true_power,
			"tp": float(true_power.win_pct),
		})
	return ladder


## Linear value at a target rating. Averages all adjacent crossings when a
## curve crosses the target more than once; null when it never does.
func _interpolate_value(rows: Array, target: float, key: String) -> Variant:
	if rows.is_empty():
		return null
	var crossings: Array = []
	for row in rows:
		if absf(float(row.get(key, 0.0)) - target) < 0.0001:
			crossings.append(float(row.value))
	for index in range(rows.size() - 1):
		var a: Dictionary = rows[index]
		var b: Dictionary = rows[index + 1]
		var pa := float(a.get(key, 0.0))
		var pb := float(b.get(key, 0.0))
		if is_equal_approx(pa, pb):
			continue
		if (pa - target) * (pb - target) < 0.0:
			var t := (target - pa) / (pb - pa)
			crossings.append(lerpf(float(a.value), float(b.value), clampf(t, 0.0, 1.0)))
	if crossings.is_empty():
		return null
	var total := 0.0
	for value in crossings:
		total += float(value)
	return total / float(crossings.size())


func _read_positive_int(key: String, fallback: int) -> int:
	if not args.has(key):
		return fallback
	var raw := str(args[key])
	if not raw.is_valid_int() or int(raw) < 1:
		errors.append("--%s needs a positive whole number, got '%s'" % [key, raw])
		return -1
	return int(raw)


func _deck_names(ids: Array) -> String:
	var counts: Dictionary = {}
	var order: Array = []
	for raw_id in ids:
		var id := str(raw_id)
		if not counts.has(id):
			order.append(id)
		counts[id] = int(counts.get(id, 0)) + 1
	var parts: Array = []
	for id in order:
		var card: Dictionary = cards[id]
		var label := "%s %s" % [str(card.get("name", id)), id]
		parts.append("%dx %s" % [int(counts[id]), label] if int(counts[id]) > 1 else label)
	return ", ".join(PackedStringArray(parts))


func _usage_abort() -> void:
	for line in errors:
		printerr("power_probe error: %s" % str(line))
	quit(2)


func _abort() -> void:
	for line in errors:
		printerr("power_probe error: %s" % str(line))
	quit(1)
