extends SceneTree

## Starter-size probe: plays Act I of real campaign runs with smaller starting
## decks, using the real CampaignSession, encounter builder, battle AI and
## recruit draft. It measures battle speed, round variance, timeouts and how
## often the start survives the first skirmishes.
##
## Run from the godot/ directory:
##   godot --headless --path . -s res://tests/simulations/starter_size_probe.gd
##
## Options:
##   --seeds N        campaigns per faction (default 12)
##   --base-seed N    base run seed (default 20261219, same as campaign_sim)
##   --sizes LIST     comma list MxI (default 5x5,6x6,7x7,8x7,10x7)
##   --duo MODE       cycle or solo (default cycle, same as campaign_sim)
##   --trim RULE      prefix (default: keep the first cards) or score (keep
##                    the highest-score primary/solo cards, original order)
##   --faction F      all or one faction (default all)
##
## Smaller starters keep the same cards from the normal starter. In duo mode
## they keep all 3 partner monsters + 2 partner items (so the mixed-deck crystal
## bonus stays), then fill from the primary core and shared items. This probes
## Act I only; trimmed decks are test subsets, not proposed live starters.

const Session = preload("res://scripts/core/campaign_session.gd")
const RunLog = preload("res://scripts/core/campaign_run_log.gd")
const Fixture = preload("res://tests/support/support.gd")

const SAVE_PATH := "user://starter_size_probe.json"
const LOG_PATH := "user://starter_size_probe_log.json"
const PROFILE_PATH := "user://starter_size_probe_profile.json"
const MAX_STEPS := 80
const ACT_NODES := 5
const MAX_MONSTER_CAP := 10
const MAX_ITEM_CAP := 7
const DEFAULT_SIZES := "5x5,6x6,7x7,8x7,10x7"

var session: Session = null
var cards: Dictionary = {}
var base_setup: Dictionary = {}
var args: Dictionary = {}
var sizes: Array = []
var errors: Array = []
var seeds := 12
var base_seed := 20261219
var duo_mode := "cycle"
var trim_mode := "prefix"
var faction_arg := "all"
var factions: Array = []
var results: Array = []


func _initialize() -> void:
	args = Fixture.parse_args(OS.get_cmdline_user_args())
	var loaded: Dictionary = Fixture.load_sim_content()
	if loaded == null or loaded.is_empty():
		_abort(1, "Starter probe cannot start without content")
		return
	cards = loaded.cards
	base_setup = loaded.setup
	if not _parse_options():
		return
	_run.call_deferred()


func _parse_options() -> bool:
	seeds = _read_int("seeds", seeds, 1, 200)
	base_seed = _read_int("base-seed", base_seed, 0, 2147483000)
	duo_mode = str(args.get("duo", duo_mode))
	if duo_mode not in ["cycle", "solo"]:
		_abort(2, "Unknown --duo '%s' (use cycle or solo)" % duo_mode)
		return false
	trim_mode = str(args.get("trim", trim_mode))
	if trim_mode not in ["prefix", "score"]:
		_abort(2, "Unknown --trim '%s' (use prefix or score)" % trim_mode)
		return false
	faction_arg = str(args.get("faction", faction_arg))
	factions = Fixture.FACTIONS.duplicate()
	if faction_arg != "all":
		if not Fixture.FACTIONS.has(faction_arg):
			_abort(2, "Unknown --faction '%s'" % faction_arg)
			return false
		factions = [faction_arg]
	if not errors.is_empty():
		for message in errors:
			printerr(str(message))
		quit(2)
		return false
	sizes = _parse_sizes(str(args.get("sizes", DEFAULT_SIZES)))
	if sizes.is_empty():
		return false
	return true


func _parse_sizes(raw: String) -> Array:
	var parsed: Array = []
	for token in raw.split(",", false):
		var parts := token.strip_edges().to_lower().split("x", false)
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			_abort(2, "Bad --sizes token '%s' (use MxI, e.g. 5x5)" % token)
			return []
		var monsters := int(parts[0])
		var items := int(parts[1])
		if monsters < 1 or monsters > MAX_MONSTER_CAP or items < 1 or items > MAX_ITEM_CAP:
			_abort(2, "Size '%s' must be 1..10 monsters and 1..7 items" % token)
			return []
		if duo_mode == "cycle" and (monsters < 5 or items < 5):
			_abort(2, "Duo starters need at least 5M+5I to keep the 5 partner cards")
			return []
		parsed.append({"label": "%dM+%dI" % [monsters, items], "monsters": monsters, "items": items})
	return parsed


func _read_int(key: String, fallback: int, minimum: int, maximum: int) -> int:
	if not args.has(key):
		return fallback
	var raw := str(args[key])
	if not raw.is_valid_int() or int(raw) < minimum or int(raw) > maximum:
		errors.append("--%s needs a whole number from %d to %d, got '%s'" % [key, minimum, maximum, raw])
		return fallback
	return int(raw)


func _run() -> void:
	_delete_probe_files()
	session = Session.new()
	session.profile_path = PROFILE_PATH
	session.save_path = SAVE_PATH
	session.run_log_path = LOG_PATH
	root.add_child(session)
	if session.campaign.is_empty() or session.factions.is_empty():
		_abort(1, "Campaign data failed to load")
		return
	print("=== Starter size probe (Act I: %d nodes) ===" % ACT_NODES)
	print("campaigns per faction: %d | factions: %s | duo: %s | trim: %s | base seed: %d" % [
		seeds, faction_arg, duo_mode, trim_mode, base_seed,
	])
	print("sizes: %s | Act I clear = beat w1..w5 without a loss; first3 clean = beat w1..w3" % _size_labels())
	print("")
	for size in sizes:
		var row: Dictionary = _measure_size(size)
		if not errors.is_empty():
			for message in errors:
				printerr(str(message))
			_cleanup()
			quit(1)
			return
		results.append(row)
	print("=== Summary (same seeds for every size) ===")
	print("size    | runs | ActI clr | first3 cln | win%  | rounds mean  sd  p90 | timeouts | w1%  w2%  w3%  w4%  w5% | cln3 rds | ActI clr rds")
	for row in results:
		print("%-7s | %4d | %6.1f%% | %8.1f%% | %5.1f | %9.2f %4.2f %4.0f | %7.1f%% | %4.0f %4.0f %4.0f %4.0f %4.0f | %7.1f | %9.1f" % [
			row.label, int(row.campaigns), float(row.act1_pct), float(row.first3_pct),
			float(row.win_pct), float(row.rounds_mean), float(row.rounds_sd), float(row.rounds_p90),
			float(row.timeout_pct), float(row.node_win_pct[0]), float(row.node_win_pct[1]),
			float(row.node_win_pct[2]), float(row.node_win_pct[3]), float(row.node_win_pct[4]),
			float(row.first3_clear_rounds), float(row.act1_rounds),
		])
	_cleanup()
	quit(0)


func _size_labels() -> String:
	var labels: Array = []
	for size in sizes:
		labels.append(str(size.label))
	return ", ".join(PackedStringArray(labels))


func _measure_size(size: Dictionary) -> Dictionary:
	var node_stats: Array = []
	for index in range(ACT_NODES):
		node_stats.append({"battles": 0, "wins": 0, "rounds": [], "timeouts": 0})
	var all_rounds: Array = []
	var first3_rounds: Array = []
	var first3_clear_totals: Array = []
	var act1_clear_totals: Array = []
	var campaigns := 0
	var first3_clears := 0
	var act1_clears := 0
	var timeouts := 0
	var losses := 0
	var wins := 0
	var faction_clears: Array = []
	for index in range(factions.size()):
		faction_clears.append(0)
	for selected_index in range(factions.size()):
		var faction := str(factions[selected_index])
		var faction_index := Fixture.FACTIONS.find(faction)
		if faction_index < 0:
			faction_index = 0
		for run_index in range(seeds):
			var partner := _partner_for(faction, run_index)
			var seed_value := base_seed + faction_index * 10007 + run_index * 37
			var run_result := _play_run(faction, partner, seed_value, size)
			if not str(run_result.get("error", "")).is_empty():
				errors.append("%s %s: %s" % [str(size.label), faction, str(run_result.error)])
				return {}
			campaigns += 1
			if bool(run_result.get("first3_clean", false)):
				first3_clears += 1
				first3_clear_totals.append(int(run_result.get("first3_rounds", 0)))
			if bool(run_result.get("act1_clear", false)):
				act1_clears += 1
				faction_clears[selected_index] = int(faction_clears[selected_index]) + 1
				act1_clear_totals.append(int(run_result.get("act1_rounds", 0)))
			for event in run_result.get("battles", []):
				var node_index := int(event.node)
				var battle_rounds := int(event.rounds)
				var entry: Dictionary = node_stats[node_index]
				entry.battles = int(entry.battles) + 1
				entry.rounds.append(battle_rounds)
				all_rounds.append(battle_rounds)
				if node_index < 3:
					first3_rounds.append(battle_rounds)
				if bool(event.won):
					wins += 1
					entry.wins = int(entry.wins) + 1
				else:
					losses += 1
				if bool(event.timeout):
					timeouts += 1
					entry.timeouts = int(entry.timeouts) + 1
	var node_win_pct: Array = []
	for index in range(ACT_NODES):
		var entry: Dictionary = node_stats[index]
		var battles := int(entry.battles)
		node_win_pct.append(0.0 if battles == 0 else 100.0 * float(entry.wins) / float(battles))
	var battles_total := wins + losses
	var act1_pct := 0.0 if campaigns == 0 else 100.0 * float(act1_clears) / float(campaigns)
	var first3_pct := 0.0 if campaigns == 0 else 100.0 * float(first3_clears) / float(campaigns)
	var win_pct := 0.0 if battles_total == 0 else 100.0 * float(wins) / float(battles_total)
	var rounds_mean := _mean(all_rounds)
	var rounds_sd := _stddev(all_rounds)
	var rounds_p90 := _percentile(all_rounds, 90.0)
	var timeout_pct := 0.0 if battles_total == 0 else 100.0 * float(timeouts) / float(battles_total)
	var first3_clear_rounds := _mean(first3_clear_totals)
	var act1_rounds := _mean(act1_clear_totals)
	var row := {
		"label": str(size.label),
		"campaigns": campaigns,
		"act1_pct": act1_pct,
		"first3_pct": first3_pct,
		"win_pct": win_pct,
		"rounds_mean": rounds_mean,
		"rounds_sd": rounds_sd,
		"rounds_p90": rounds_p90,
		"timeout_pct": timeout_pct,
		"node_win_pct": node_win_pct,
		"first3_clear_rounds": first3_clear_rounds,
		"act1_rounds": act1_rounds,
	}
	var faction_parts: Array = []
	for index in range(factions.size()):
		var faction_pct := 0.0 if seeds == 0 else 100.0 * float(faction_clears[index]) / float(seeds)
		faction_parts.append("%s %.1f%%" % [str(factions[index]), faction_pct])
	print("=== %s ===" % str(size.label))
	print("  campaigns %d | Act I clear %d (%.1f%%) | first3 clean %d (%.1f%%) | total %dW-%dL (%d timeouts)" % [
		campaigns, act1_clears, act1_pct, first3_clears, first3_pct, wins, losses, timeouts,
	])
	print("  per-faction Act I clear: %s" % " | ".join(PackedStringArray(faction_parts)))
	print("  all battles: mean %.2f, median %.1f, sd %.2f, p90 %.0f rounds | first3 battles: mean %.2f, sd %.2f, p90 %.0f" % [
		rounds_mean, _median(all_rounds), rounds_sd, rounds_p90,
		_mean(first3_rounds), _stddev(first3_rounds), _percentile(first3_rounds, 90.0),
	])
	print("  clean first3: %d runs, mean %.1f rounds (sd %.2f) | Act I clears: %d runs, mean %.1f rounds (sd %.2f, p90 %.0f)" % [
		first3_clears, first3_clear_rounds, _stddev(first3_clear_totals),
		act1_clears, act1_rounds, _stddev(act1_clear_totals), _percentile(act1_clear_totals, 90.0),
	])
	for index in range(ACT_NODES):
		var entry: Dictionary = node_stats[index]
		var node_label := "w%d" % (index + 1)
		var node_title := str(session.nodes()[index].get("enemyName", ""))
		print("    %s %-18s battles=%3d wins=%3d (%.1f%%) mean=%.2f sd=%.2f p90=%.0f timeouts=%d" % [
			node_label, node_title, int(entry.battles), int(entry.wins),
			float(node_win_pct[index]), _mean(entry.rounds), _stddev(entry.rounds),
			_percentile(entry.rounds, 90.0), int(entry.timeouts),
		])
	print("")
	return row


func _play_run(faction: String, partner: String, seed_value: int, size: Dictionary) -> Dictionary:
	seed(seed_value)
	session.new_run(Session.OPENING_STARTER)
	if session.phase() != "faction":
		return {"error": "new_run phase is '%s'" % session.phase()}
	if not partner.is_empty():
		session.choose_primary_faction(faction)
		session.choose_secondary_faction(partner)
	else:
		session.choose_faction(faction)
	if session.phase() != "route":
		return {"error": "faction pick did not reach route"}
	var trimmed_error := _apply_starter_size(size, partner)
	if not trimmed_error.is_empty():
		return {"error": trimmed_error}
	var battles: Array = []
	var run_total := 0
	for node_index in range(ACT_NODES):
		if int(session.node_index()) != node_index:
			return {"error": "expected node %d, got %d" % [node_index, int(session.node_index())]}
		var enc: Dictionary = session.encounter(base_setup)
		var battle_seed := Session.battle_seed(session.run_seed(), session.node_index())
		var result: Dictionary = Fixture.auto_battle(cards, enc, battle_seed, MAX_STEPS)
		if not bool(result.get("ok", false)):
			return {
				"battles": battles,
				"error": "node %d battle error: %s" % [node_index, str(result.get("error", "?"))],
			}
		var won := str(result.winner) == "player"
		var rounds := int(result.rounds)
		var timeout := bool(result.get("timeout", false)) or rounds >= int(base_setup.get("max_rounds", 50))
		battles.append({"node": node_index, "won": won, "rounds": rounds, "timeout": timeout})
		run_total += rounds
		if not won:
			session.finish_battle(false, rounds)
			break
		if node_index >= ACT_NODES - 1:
			session.finish_battle(true, rounds)
			break
		session.finish_battle(true, rounds)
		if session.phase() != "draft":
			return {"battles": battles, "error": "win at node %d did not open draft (phase %s)" % [node_index, session.phase()]}
		var draft_error := _pick_best_draft(seed_value, node_index)
		if not draft_error.is_empty():
			return {"battles": battles, "error": draft_error}
		if session.phase() != "route":
			return {"battles": battles, "error": "draft left phase %s" % session.phase()}
	var cleared3 := battles.size() >= 3 and bool(battles[0].won) and bool(battles[1].won) and bool(battles[2].won)
	var cleared5 := battles.size() == ACT_NODES and bool(battles[ACT_NODES - 1].won)
	var first3_rounds := 0
	for index in range(mini(3, battles.size())):
		first3_rounds += int(battles[index].rounds)
	return {
		"battles": battles,
		"first3_clean": cleared3,
		"first3_rounds": first3_rounds,
		"act1_clear": cleared5,
		"act1_rounds": run_total,
	}


func _apply_starter_size(size: Dictionary, partner: String) -> String:
	var target_m := int(size.monsters)
	var target_i := int(size.items)
	var monsters: Array = []
	var items: Array = []
	if partner.is_empty():
		var deck: Dictionary = session.run.deck
		monsters = _select_cards(deck.get("monsters", []), target_m)
		items = _select_cards(deck.get("items", []), target_i)
	else:
		var primary := session.faction_id()
		var primary_duo = session.faction_info(primary).get("duo", {})
		var partner_duo = session.faction_info(partner).get("duo", {})
		var core: Dictionary = primary_duo.get("core", {}) if primary_duo is Dictionary else {}
		var add: Dictionary = partner_duo.get("partner", {}) if partner_duo is Dictionary else {}
		var partner_m: Array = add.get("monsters", [])
		var partner_i: Array = add.get("items", [])
		var core_m: Array = core.get("monsters", [])
		var core_i: Array = core.get("items", [])
		var starter_items: Array = session.faction_info(primary).get("starter", {}).get("items", [])
		var shared_i: Array = []
		for raw_id in starter_items:
			var id: String = session.card_id(raw_id)
			var card: Dictionary = session.cards.get(id, {})
			if primary not in card.get("kind_list", []):
				shared_i.append(id)
		var take_primary_m := target_m - partner_m.size()
		var take_primary_i := target_i - partner_i.size() - shared_i.size()
		if take_primary_m < 0 or take_primary_i < 0 or take_primary_m > core_m.size() or take_primary_i > core_i.size():
			return "cannot build %s for %s+%s" % [str(size.label), primary, partner]
		monsters = _select_cards(core_m, take_primary_m) + partner_m
		items = _select_cards(core_i, take_primary_i) + partner_i + shared_i
	if monsters.size() != target_m or items.size() != target_i:
		return "%s built %dM+%dI" % [str(size.label), monsters.size(), items.size()]
	session.run.deck = {"monsters": monsters.duplicate(), "items": items.duplicate()}
	session.run.opening_hand = {
		"monsters": monsters.slice(0, Session.OPENING_HAND_MONSTERS),
		"items": items.slice(0, Session.OPENING_HAND_ITEMS),
	}
	session._save()
	return ""


## Keep `count` cards in original order. Prefix keeps the first cards; score
## keeps the highest card score (ties keep original order) so weaker cards are
## dropped first.
func _select_cards(ids: Array, count: int) -> Array:
	if count >= ids.size():
		return ids.duplicate()
	if trim_mode == "prefix":
		return ids.slice(0, count)
	var ranked: Array = []
	for index in range(ids.size()):
		var id := str(ids[index])
		ranked.append({
			"id": id,
			"index": index,
			"score": int(cards.get(id, {}).get("score", 0)),
		})
	ranked.sort_custom(_score_before)
	var keep: Dictionary = {}
	for index in range(count):
		keep[str(ranked[index].id)] = true
	var kept: Array = []
	for raw_id in ids:
		if keep.has(str(raw_id)):
			kept.append(raw_id)
	return kept


func _score_before(a: Dictionary, b: Dictionary) -> bool:
	if int(a.score) != int(b.score):
		return int(a.score) > int(b.score)
	return int(a.index) < int(b.index)


func _pick_best_draft(seed_value: int, node_index: int) -> String:
	var best_score := -1
	var tied: Array = []
	var tied_ids := {}
	for raw_faction in Fixture.FACTIONS:
		var faction_id := str(raw_faction)
		for raw_id in session.draft_offers_for(faction_id):
			var card_id := str(raw_id)
			if not session.can_add_recruit(card_id):
				continue
			var score := int(session.cards.get(card_id, {}).get("score", 0))
			if score > best_score:
				best_score = score
				tied = []
				tied_ids = {}
			if score == best_score and not tied_ids.has(card_id):
				tied_ids[card_id] = true
				tied.append({"faction": faction_id, "card": card_id})
	if best_score < 0 or tied.is_empty():
		session.skip_recruit()
		return ""
	var chosen: Dictionary = tied[0]
	if tied.size() > 1:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + node_index * 7919 + best_score * 131
		chosen = tied[rng.randi_range(0, tied.size() - 1)]
	session.choose_draft_faction(str(chosen.faction))
	session.choose_recruit(str(chosen.card))
	return ""


func _partner_for(faction: String, run_index: int) -> String:
	if duo_mode == "solo":
		return ""
	var partners: Array = []
	for info in session.factions:
		var fid := str(info.get("id", ""))
		if fid != "" and fid != faction:
			partners.append(fid)
	if partners.is_empty():
		return ""
	var partner_index := run_index % partners.size()
	return str(partners[partner_index])


func _mean(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += float(value)
	return total / float(values.size())


func _stddev(values: Array) -> float:
	if values.size() < 2:
		return 0.0
	var avg := _mean(values)
	var total := 0.0
	for value in values:
		var delta := float(value) - avg
		total += delta * delta
	return sqrt(total / float(values.size() - 1))


func _percentile(values: Array, pct: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array = values.duplicate()
	sorted.sort()
	var index := clampi(int(ceil(pct / 100.0 * float(sorted.size()))) - 1, 0, sorted.size() - 1)
	return float(sorted[index])


func _median(values: Array) -> float:
	return _percentile(values, 50.0)


func _delete_probe_files() -> void:
	for path in [SAVE_PATH, LOG_PATH, RunLog.text_path_for(LOG_PATH), PROFILE_PATH]:
		Fixture.delete_user_file(str(path))


func _cleanup() -> void:
	if session != null:
		if session.get_parent() == root:
			root.remove_child(session)
		session.free()
	session = null
	_delete_probe_files()


func _abort(exit_code: int, message: String) -> void:
	printerr(message)
	_cleanup()
	quit(exit_code)
