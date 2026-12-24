extends SceneTree

## Brute-force probe for equal-cost enemy equipment swaps in the fixed 5M+5I
## deck.
##
## Starts from the fixed 5M+5I cut of the max enemy deck. For every item in
## its five-item set, replaces that slot with every other legal enemy
## equipment card (equip or armor; not token, bossOnly or flags: 0; elite
## items stay in this ladder pool for comparison) with the same cost. The
## swapped deck must pass TruePower.validate_enemy_deck (copy cap and
## attachable items). Measures True Power against the fixed five-deck
## benchmark with both sides played.
##
## Output: one BASE line plus one RESULT line per valid swap. See
## docs/TO_UPDATE_LIST.md for the current results.
##
## Run from repo root:
##   python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/equipment_swap_probe.gd -- --seeds 20
##
## Options:
##   --seeds N          seeds per side (default 20 = 200 games per deck)
##   --seed-base N      True Power base seed (default 700000)
##   --slots 0,1,2      only swap these base item slot indexes (0-4)
##   --ids id1,id2      only use these candidate equipment ids
##   --pairs 0:123,3:456  only test these exact slot:candidate pairs
##   --info 1           print the max and 5M+5I decks, then exit

const SimFixture = preload("res://tests/support/support.gd")
const TruePower = preload("res://tests/support/true_power.gd")

var card_db: Dictionary = {}
var base_setup: Dictionary = {}
var pools: Dictionary = {}
var benchmark: Array = []
var cli_args: Dictionary = {}
var seeds := 20
var seed_base := 700000
var sorted_items: Array = []


# dup-ok: standard probe bootstrap repeats simulation content load and exit guard
func _initialize() -> void:
	var loaded: Dictionary = SimFixture.load_sim_content()
	if loaded.is_empty():
		quit(1)
		return
	card_db = loaded.cards
	base_setup = loaded.setup
	cli_args = SimFixture.parse_args(OS.get_cmdline_user_args())
	seeds = int(str(cli_args.get("seeds", "20")))
	seed_base = int(str(cli_args.get("seed-base", "700000")))
	pools = TruePower.enemy_pools(card_db)
	benchmark = TruePower.benchmark_field(card_db, pools)
	sorted_items = pools.items.duplicate()
	sorted_items.sort_custom(func(a, b):
		var rating_a := TruePower.item_combat_rating(card_db[str(a)], TruePower.DECK_COST_WEIGHT)
		var rating_b := TruePower.item_combat_rating(card_db[str(b)], TruePower.DECK_COST_WEIGHT)
		if not is_equal_approx(rating_a, rating_b):
			return rating_a > rating_b
		return str(a) < str(b)
	)
	var max_deck: Dictionary = TruePower.build_max_enemy_deck(card_db, pools)
	max_deck["name"] = "max_enemy"
	var base5: Dictionary = TruePower.nested_enemy_deck(card_db, max_deck, 5)
	base5["name"] = "base5"
	if str(cli_args.get("info", "0")) == "1":
		print("INFO\tmax_monsters\t%s" % _card_labels(max_deck.monsters))
		print("INFO\tmax_items\t%s" % _card_labels(max_deck.items))
		print("INFO\tbase5_monsters\t%s" % _card_labels(base5.monsters))
		print("INFO\tbase5_items\t%s" % _card_labels(base5.items))
		for entry in benchmark:
			print("INFO\t%s_monsters\t%s" % [str(entry.name), _card_labels(entry.monsters)])
			print("INFO\t%s_items\t%s" % [str(entry.name), _card_labels(entry.items)])
		quit(0)
		return
	var base_errors: Array = TruePower.validate_enemy_deck(card_db, base5, 5, 5)
	if not base_errors.is_empty():
		printerr("base5 invalid: %s" % "; ".join(PackedStringArray(base_errors)))
		quit(1)
		return
	var base_tp: Dictionary = TruePower.measure_true_power(
		card_db, base_setup, base5, benchmark, seeds, seed_base
	)
	if not bool(base_tp.get("ok", false)):
		printerr("base5 failed: %s" % str(base_tp.get("error", "?")))
		quit(1)
		return
	print("BASE\t%s\t%5.1f\t%d\t%d\t%d\t%s" % [
		_card_labels(base5.monsters), float(base_tp.win_pct), int(base_tp.wins),
		int(base_tp.games), int(base_tp.timeouts), _card_labels(base5.items),
	])
	var pairs: Array = _pairs_to_test(base5)
	var tested := 0
	var skipped := 0
	for raw_pair in pairs:
		var slot := int(raw_pair.slot)
		var cid := str(raw_pair.candidate)
		if slot < 0 or slot >= base5.items.size():
			print("SKIP\t%d\t?\t%s\tinvalid slot" % [slot, cid])
			skipped += 1
			continue
		var base_id := str(base5.items[slot])
		var trial_items: Array = base5.items.duplicate()
		trial_items[slot] = cid
		var deck := {
			"name": "swap_%d_%s" % [slot, cid],
			"monsters": base5.monsters.duplicate(),
			"items": trial_items,
		}
		var deck_errors: Array = TruePower.validate_enemy_deck(card_db, deck, 5, 5)
		if not deck_errors.is_empty():
			print("SKIP\t%d\t%s\t%s\t%s" % [slot, base_id, cid, "; ".join(PackedStringArray(deck_errors))])
			skipped += 1
			continue
		var tp: Dictionary = TruePower.measure_true_power(
			card_db, base_setup, deck, benchmark, seeds, seed_base
		)
		if not bool(tp.get("ok", false)):
			print("ERROR\t%d\t%s\t%s\t%s" % [slot, base_id, cid, str(tp.get("error", "?"))])
			skipped += 1
			continue
		var card: Dictionary = card_db[cid]
		var base_card: Dictionary = card_db[base_id]
		print("RESULT\t%d\t%s\t%s\t%s\t%s\t%d\t%s\t%5.1f\t%+5.1f\t%d\t%d\t%d\t%s" % [
			slot, base_id, str(base_card.get("name", "")), cid,
			str(card.get("name", "")), int(card.get("cost", 0)),
			str(card.get("type", "")), float(tp.win_pct),
			float(tp.win_pct) - float(base_tp.win_pct), int(tp.wins),
			int(tp.games), int(tp.timeouts), _card_labels(trial_items),
		])
		tested += 1
	print("COUNT\ttested\t%d\tskipped\t%d" % [tested, skipped])
	quit(0)


## Build the slot/candidate pair list from CLI filters. Default is every base
## item slot against every other legal enemy equipment with the same cost.
func _pairs_to_test(base5: Dictionary) -> Array:
	var pairs: Array = []
	var pair_arg := str(cli_args.get("pairs", ""))
	if not pair_arg.is_empty():
		for raw_pair in pair_arg.split(",", false):
			var parts := str(raw_pair).split(":", false)
			if parts.size() == 2:
				pairs.append({"slot": int(parts[0]), "candidate": parts[1]})
		return pairs
	var allowed_slots: Array = []
	var slot_arg := str(cli_args.get("slots", ""))
	if slot_arg.is_empty():
		for slot in range(base5.items.size()):
			allowed_slots.append(slot)
	else:
		for raw_slot in slot_arg.split(",", false):
			allowed_slots.append(int(raw_slot))
	var allowed_ids: Array = []
	var id_arg := str(cli_args.get("ids", ""))
	if not id_arg.is_empty():
		for raw_id in id_arg.split(",", false):
			allowed_ids.append(str(raw_id))
	for raw_slot in allowed_slots:
		var slot := int(raw_slot)
		if slot < 0 or slot >= base5.items.size():
			continue
		var base_card: Dictionary = card_db[str(base5.items[slot])]
		var cost := int(base_card.get("cost", 0))
		for raw_id in sorted_items:
			var cid := str(raw_id)
			if cid == str(base5.items[slot]):
				continue
			if not allowed_ids.is_empty() and not (cid in allowed_ids):
				continue
			var item: Dictionary = card_db[cid]
			if int(item.get("cost", 0)) != cost:
				continue
			pairs.append({"slot": slot, "candidate": cid})
	return pairs


func _card_labels(ids: Array) -> String:
	var parts := PackedStringArray()
	for raw_id in ids:
		var id := str(raw_id)
		parts.append("%s:%s" % [str(card_db.get(id, {}).get("name", id)), id])
	return ",".join(parts)
