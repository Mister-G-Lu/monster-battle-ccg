extends SceneTree

## Brute-force probe for the 5M+5I -> 6M+6I ladder step.
##
## Starts from the fixed 5M+5I cut of the max enemy deck. For every legal
## enemy-pool monster (not bossOnly, not token, not flags: 0; elite cards stay
## in this ladder pool for comparison), builds the
## 6M+6I deck with that monster plus the best attachable enemy items under the
## same ranked-item rule as TruePower.build_enemy_deck, then measures True
## Power against the fixed five-deck benchmark with both sides played.
##
## Output: one BASE line plus one RESULT line per candidate. See
## docs/TO_UPDATE_LIST.md for the current results and threshold.
##
## Run from repo root:
##   python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 20
##
## Options:
##   --start N --end N  candidate slice in sorted enemy-monster id order
##   --ids id1,id2      run only these candidate ids
##   --seeds N          seeds per side (default 20 = 200 games per deck)
##   --seed-base N      True Power base seed (default 700000)
##   --info 1           print max/5M/6M decks and benchmark decks, then exit

const Fixture = preload("res://tests/support/support.gd")
const TruePower = preload("res://tests/support/true_power.gd")

var cards: Dictionary = {}
var base_setup: Dictionary = {}
var pools: Dictionary = {}
var benchmark: Array = []
var args: Dictionary = {}
var seeds := 20
var seed_base := 700000
var sorted_items: Array = []


# dup-ok: standard probe bootstrap repeats simulation content load and exit guard
func _initialize() -> void:
	var loaded: Dictionary = Fixture.load_sim_content()
	if loaded.is_empty():
		quit(1)
		return
	cards = loaded.cards
	base_setup = loaded.setup
	args = Fixture.parse_args(OS.get_cmdline_user_args())
	seeds = int(str(args.get("seeds", "20")))
	seed_base = int(str(args.get("seed-base", "700000")))
	pools = TruePower.enemy_pools(cards)
	benchmark = TruePower.benchmark_field(cards, pools)
	sorted_items = pools.items.duplicate()
	sorted_items.sort_custom(func(a, b):
		var rating_a := TruePower.item_combat_rating(cards[str(a)], TruePower.DECK_COST_WEIGHT)
		var rating_b := TruePower.item_combat_rating(cards[str(b)], TruePower.DECK_COST_WEIGHT)
		if not is_equal_approx(rating_a, rating_b):
			return rating_a > rating_b
		return str(a) < str(b)
	)
	var max_deck: Dictionary = TruePower.build_max_enemy_deck(cards, pools)
	max_deck["name"] = "max_enemy"
	var base5: Dictionary = _candidate_deck(max_deck.monsters.slice(0, 5), 5)
	var base6: Dictionary = _candidate_deck(max_deck.monsters.slice(0, 6), 6)
	if str(args.get("info", "0")) == "1":
		print("INFO\tmax_monsters\t%s" % _names(max_deck.monsters))
		print("INFO\tmax_items\t%s" % _names(max_deck.items))
		print("INFO\tbase5_monsters\t%s" % _names(base5.monsters))
		print("INFO\tbase5_items\t%s" % _names(base5.items))
		print("INFO\tbase6_monsters\t%s" % _names(base6.monsters))
		print("INFO\tbase6_items\t%s" % _names(base6.items))
		for entry in benchmark:
			print("INFO\t%s_monsters\t%s" % [str(entry.name), _names(entry.monsters)])
			print("INFO\t%s_items\t%s" % [str(entry.name), _names(entry.items)])
		quit(0)
		return
	var candidates: Array = pools.monsters.duplicate()
	var chosen: Array = []
	var id_arg := str(args.get("ids", ""))
	if not id_arg.is_empty():
		for raw_id in id_arg.split(",", false):
			if str(raw_id) in candidates:
				chosen.append(str(raw_id))
	else:
		var start := clampi(int(str(args.get("start", "0"))), 0, candidates.size())
		var end := clampi(int(str(args.get("end", str(candidates.size())))), 0, candidates.size())
		chosen = candidates.slice(start, end)
	var base_tp: Dictionary = TruePower.measure_true_power(
		cards, base_setup, base5, benchmark, seeds, seed_base
	)
	if not bool(base_tp.get("ok", false)):
		printerr("base5 failed: %s" % str(base_tp.get("error", "?")))
		quit(1)
		return
	print("BASE\t%s\t%5.1f\t%d\t%d\t%d" % [
		_names(base5.monsters), float(base_tp.win_pct), int(base_tp.wins),
		int(base_tp.games), int(base_tp.timeouts),
	])
	var top5: Array = max_deck.monsters.slice(0, 5)
	for raw_chosen in chosen:
		var cid := str(raw_chosen)
		var index := candidates.find(cid)
		var card: Dictionary = cards[cid]
		var monsters: Array = top5.duplicate()
		monsters.append(cid)
		var deck: Dictionary = _candidate_deck(monsters, 6)
		deck["name"] = "candidate_%s" % cid
		var deck_errors: Array = TruePower.validate_enemy_deck(cards, deck, 6, 6)
		if not deck_errors.is_empty():
			print("ERROR\t%d\t%s\t%s" % [index, cid, "; ".join(PackedStringArray(deck_errors))])
			continue
		var tp: Dictionary = TruePower.measure_true_power(
			cards, base_setup, deck, benchmark, seeds, seed_base
		)
		if not bool(tp.get("ok", false)):
			print("ERROR\t%d\t%s\t%s" % [index, cid, str(tp.get("error", "?"))])
			continue
		print("RESULT\t%d\t%s\t%s\t%d\t%s\t%5.1f\t%d\t%d\t%d\t%s" % [
			index, cid, str(card.get("name", "")), int(card.get("level", 0)),
			str(card.get("quality", "")), float(tp.win_pct), int(tp.wins),
			int(tp.games), int(tp.timeouts), _names(deck.items),
		])
	quit(0)


## Same item choice as TruePower.build_enemy_deck, but for a fixed monster list.
func _candidate_deck(monsters: Array, item_count: int) -> Dictionary:
	var items: Array = []
	var counts: Dictionary = {}
	for raw_id in sorted_items:
		if items.size() >= item_count:
			break
		var id := str(raw_id)
		var key := TruePower._copy_key(cards[id])
		if int(counts.get(key, 0)) >= TruePower.MAX_COPIES:
			continue
		var trial: Array = items.duplicate()
		trial.append(id)
		if not TruePower.items_attachable(monsters, trial, cards):
			continue
		items = trial
		counts[key] = int(counts.get(key, 0)) + 1
	return {"name": "candidate", "monsters": monsters.duplicate(), "items": items}


func _names(ids: Array) -> String:
	var parts: Array = []
	for raw_id in ids:
		var id := str(raw_id)
		var card: Dictionary = cards.get(id, {})
		parts.append("%s:%s" % [str(card.get("name", id)), id])
	return ",".join(PackedStringArray(parts))
