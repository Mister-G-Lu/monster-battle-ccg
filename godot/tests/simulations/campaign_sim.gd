extends SceneTree

## Headless campaign bot: plays real campaign runs with no scenes, window or
## animations, so campaign logic can be smoke-tested in seconds.
##
## Run from the godot/ directory:
##   godot --headless --path . \
##     -s res://tests/simulations/campaign_sim.gd -- --faction all --runs 1
##
## Each run starts a real CampaignSession, picks a starter faction, builds each
## encounter from the current node, auto-plays the battle with the engine AI on
## both sides, finishes or retries the battle, and handles the recruit draft.
##
## Options:
##   --faction all|war|fortune|balance|nature|chaos  campaigns to run (default all)
##   --runs N         campaigns per faction (default 1)
##   --seed N         base seed for run seeds (default 20261219)
##   --mode smoke|full  smoke shortens enemy decks to 1 monster, no items and no
##                    scripted power so every campaign clears quickly for logic
##                    checks (default); full uses the real encounter and fails on a loss
##   --draft pick|skip|random  take the strongest offer, decline the recruit
##                    without changing the deck, or pick a seeded random card
##                    from your starter factions (primary only with --probe
##                    mono-draft; declines only when no legal card fits)
##   --bonus N        extra recruit picks after every rewarded victory (default 0)
##   --elite-extra N  extra recruit picks after elite/boss victories (default 0)
##   --reward-every N grant the victory reward only on every Nth win (default 1)
##   --camp MODE      camp reward policy: rest, recruit, crystal, forge, or cycle
##                    (cycle picks forge, crystal, recruit in order; default cycle)
##   --route MODE     route fork policy: first (main path, default), seeded (pick a
##                    fork from the run seed) or alternate (always take the branch)
##   --tier N         difficulty tier to run; writes a temporary unlocked profile
##                    (default 0 = Standard; tiers 1-5 exist)
##   --help MODE      optional run help: none, crystal, rest, or both (default none).
##                    crystal = +1 starting crystal; rest = camp Rest removes +1 card
##   --duo MODE       starter opening: cycle or solo (default cycle). cycle picks
##                    a partner for each run (all pairs evened out); solo uses
##                    the old mono-faction starter.
##   --opening MODE   opening mode: starter, pack, or both (default starter).
##                    pack opens faction packs, builds 10M+10I, then auto-builds
##                    the 12M+12I deck in the editor after every reward; both
##                    compares modes with the same seeds.
##   --probe MODE     balance probe (default none): no-reach (remove Reach from War
##                    player cards), no-rally (remove Rally from War player items),
##                    no-rally-all (remove Rally from all War cards), no-rally-counter
##                    (remove Rally from War items that also have Counter), no-fear
##                    (remove Fear from War cards), no-fear-rally (both), mono-draft
##                    (only starter faction offers), or legacy-ties (War-first score
##                    ties, for reproducing older reports).
##   --min-clear N    balance gate: require at least N percent of campaigns to
##                    clear without a loss (default -1 = off). With this option,
##                    lost campaigns count toward the rate instead of exiting 1.
##   --verbose        print one line per battle with its resolved variant name
##   --stats          print a per-node variant win/loss summary at the end
##
## With --min-clear, lost campaigns count toward the rate instead of exiting 1;
## exits 0 only when the clear percentage reaches the gate and there are no errors.
## Otherwise exits 0 only when every campaign reaches the complete phase.

const BattleContent = preload("res://scripts/core/battle_content.gd")
const Session = preload("res://scripts/core/campaign_session.gd")
const RunLog = preload("res://scripts/core/campaign_run_log.gd")
const Fixture = preload("res://tests/support/support.gd")

const SAVE_PATH := "user://campaign_sim.json"
const LOG_PATH := "user://campaign_sim_log.json"
const PROFILE_PATH := "user://campaign_sim_profile.json"
const MAX_STEPS := 80
const SMOKE_ENEMY_MONSTERS := 1
const DRAFT_MODES := ["pick", "skip", "random"]
const RUN_MODES := ["smoke", "full"]
const CAMP_MODES := ["rest", "recruit", "crystal", "forge", "cycle"]
const ROUTE_MODES := ["first", "seeded", "alternate"]
const OPENING_MODES := ["starter", "pack", "both"]
const DUO_MODES := ["cycle", "solo"]
const CAMP_CYCLE := ["forge", "crystal", "recruit"]
const HELP_MODES := ["none", "crystal", "rest", "both"]
const PROBE_MODES := [
	"none", "no-reach", "no-rally", "no-rally-all", "no-rally-counter",
	"no-fear", "no-fear-rally", "mono-draft", "legacy-ties",
]

var cards: Dictionary = {}
var base_setup: Dictionary = {}
var args: Dictionary = {}
var errors: Array = []
var draft_mode := "pick"
var mode := "smoke"
var bonus_picks := 0
var elite_bonus_picks := 0
var reward_every := 1
var camp_mode := "cycle"
var route_mode := "first"
var min_clear_percent := -1
var opening_arg := "starter"
var duo_mode := "cycle"
var camp_counts: Dictionary = {}
var variant_stats: Dictionary = {}
var verbose := false
var stats_mode := false
var session: Session = null
var failed_runs := 0
var cleared_runs := 0
var total_battles := 0
var total_wins := 0
var total_losses := 0
var total_rounds := 0
var gate_cleared := 0
var gate_runs := 0
var faction_stats: Dictionary = {}
var factions_to_run: Array = []
var runs_per_faction := 1
var base_seed := 20261219
var faction_arg := "all"
var tier_arg := 0
var help_mode := "none"
var probe_mode := "none"


func _initialize() -> void:
	var loaded: Dictionary = Fixture.load_sim_content()
	args = Fixture.parse_args(OS.get_cmdline_user_args())
	if loaded.is_empty():
		_usage_error(1, "Campaign sim cannot start without content")
		return
	cards = loaded.cards
	base_setup = loaded.setup
	if not _parse_options():
		return
	# Wait one deferred step so root is inside the tree and Session._ready runs.
	_run.call_deferred()


func _usage_error(exit_code: int, message: String) -> void:
	printerr(message)
	quit(exit_code)


func _parse_options() -> bool:
	draft_mode = str(args.get("draft", "pick"))
	if draft_mode not in DRAFT_MODES:
		_usage_error(2, "Unknown --draft '%s' (use pick, skip or random)" % draft_mode)
		return false
	mode = str(args.get("mode", "smoke"))
	if mode not in RUN_MODES:
		_usage_error(2, "Unknown --mode '%s' (use smoke or full)" % mode)
		return false
	camp_mode = str(args.get("camp", "cycle"))
	if camp_mode not in CAMP_MODES:
		_usage_error(2, "Unknown --camp '%s' (use rest, recruit, crystal, forge or cycle)" % camp_mode)
		return false
	route_mode = str(args.get("route", "first"))
	if route_mode not in ROUTE_MODES:
		_usage_error(2, "Unknown --route '%s' (use first, seeded or alternate)" % route_mode)
		return false
	duo_mode = str(args.get("duo", "cycle"))
	if duo_mode not in DUO_MODES:
		_usage_error(2, "Unknown --duo '%s' (use cycle or solo)" % duo_mode)
		return false
	opening_arg = str(args.get("opening", "starter"))
	if opening_arg not in OPENING_MODES:
		_usage_error(2, "Unknown --opening '%s' (use starter, pack or both)" % opening_arg)
		return false
	help_mode = str(args.get("help", "none"))
	if help_mode not in HELP_MODES:
		_usage_error(2, "Unknown --help '%s' (use none, crystal, rest or both)" % help_mode)
		return false
	probe_mode = str(args.get("probe", "none"))
	if probe_mode not in PROBE_MODES:
		_usage_error(2, "Unknown --probe '%s' (use %s)" % [
			probe_mode, ", ".join(PackedStringArray(PROBE_MODES)),
		])
		return false
	verbose = str(args.get("verbose", "0")) != "0"
	stats_mode = str(args.get("stats", "0")) != "0"
	faction_arg = str(args.get("faction", "all"))
	var factions: Array = Fixture.FACTIONS.duplicate()
	if faction_arg != "all":
		if not Fixture.FACTIONS.has(faction_arg):
			_usage_error(2, "Unknown --faction '%s' (use all or one of: %s)" % [
				faction_arg, ", ".join(PackedStringArray(Fixture.FACTIONS)),
			])
			return false
		factions = [faction_arg]
	factions_to_run = factions
	var option_errors: Array = []
	runs_per_faction = _read_int_arg("runs", 1, 1, option_errors)
	base_seed = _read_int_arg("seed", 20261219, 0, option_errors)
	bonus_picks = _read_int_arg("bonus", 0, 0, option_errors)
	elite_bonus_picks = _read_int_arg("elite-extra", 0, 0, option_errors)
	reward_every = _read_int_arg("reward-every", 1, 1, option_errors)
	tier_arg = _read_int_arg("tier", 0, 0, option_errors)
	min_clear_percent = _read_int_arg("min-clear", -1, 0, option_errors)
	if min_clear_percent > 100:
		option_errors.append("--min-clear must be between 0 and 100, got %d" % min_clear_percent)
	if not option_errors.is_empty():
		for message in option_errors:
			printerr(str(message))
		quit(2)
		return false
	return true


func _apply_help_options() -> bool:
	var wants_crystal := help_mode == "crystal" or help_mode == "both"
	var wants_rest := help_mode == "rest" or help_mode == "both"
	if not session.set_help_option(Session.HELP_OPTION_CRYSTAL, wants_crystal):
		return false
	return session.set_help_option(Session.HELP_OPTION_REST, wants_rest)


func _read_int_arg(key: String, fallback: int, minimum: int, out_errors: Array) -> int:
	if not args.has(key):
		return fallback
	var raw := str(args[key])
	if not raw.is_valid_int():
		out_errors.append("--%s needs a whole number, got '%s'" % [key, raw])
		return fallback
	var value := int(raw)
	if value < minimum:
		out_errors.append("--%s must be at least %d, got %d" % [key, minimum, value])
		return fallback
	return value


func _write_sim_profile(unlocked: int) -> void:
	var file := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({
		"version": Session.PROFILE_VERSION, "clears": 0,
		"best_tier_cleared": -1, "highest_tier_unlocked": unlocked,
	}))
	file.close()


func _delete_test_files() -> void:
	Fixture.delete_user_file(SAVE_PATH)
	Fixture.delete_user_file(LOG_PATH)
	Fixture.delete_user_file(RunLog.text_path_for(LOG_PATH))
	Fixture.delete_user_file(PROFILE_PATH)


func _run() -> void:
	_delete_test_files()
	if tier_arg > 0:
		_write_sim_profile(tier_arg)
	session = Session.new()
	session.save_path = SAVE_PATH
	session.run_log_path = LOG_PATH
	session.profile_path = PROFILE_PATH
	root.add_child(session)
	if probe_mode != "none" and probe_mode not in ["mono-draft", "legacy-ties"]:
		_apply_card_probe()
	if session.campaign.is_empty() or session.factions.is_empty():
		printerr("Campaign data failed to load")
		root.remove_child(session)
		session.free()
		Fixture.delete_user_file(PROFILE_PATH)
		quit(1)
		return
	if tier_arg > session.tier_count():
		printerr("--tier %d is too high; campaign has %d difficulty tiers" % [tier_arg, session.tier_count()])
		root.remove_child(session)
		session.free()
		Fixture.delete_user_file(PROFILE_PATH)
		quit(2)
		return
	print("=== Headless campaign simulation ===")
	print("factions: %s | campaigns per faction: %d | base seed: %d | mode: %s | opening: %s | duo: %s | draft: %s | camp: %s | route: %s | tier: %d | help: %s | rewards: +%d all, +%d elite/boss, every %d win" % [
		faction_arg, runs_per_faction, base_seed, mode, opening_arg, duo_mode, draft_mode, camp_mode,
		route_mode, tier_arg, help_mode, bonus_picks, elite_bonus_picks, reward_every,
	])
	if probe_mode != "none":
		print("probe: %s" % probe_mode)
	var openings: Array = ["starter", "pack"] if opening_arg == "both" else [opening_arg]
	var total_failed_runs := 0
	for opening_mode in openings:
		cleared_runs = 0
		failed_runs = 0
		total_battles = 0
		total_wins = 0
		total_losses = 0
		total_rounds = 0
		camp_counts = {}
		faction_stats = {}
		variant_stats = {}
		if openings.size() > 1:
			print("")
			print("--- opening: %s ---" % str(opening_mode))
		var started := Time.get_ticks_msec()
		for faction_index in range(factions_to_run.size()):
			var faction := str(factions_to_run[faction_index])
			for run_index in range(runs_per_faction):
				var seed_value := base_seed + faction_index * 10007 + run_index * 37
				var partner := _partner_for(faction, run_index) if str(opening_mode) == "starter" else ""
				_play_campaign(faction, seed_value, str(opening_mode), partner)
		var elapsed := Time.get_ticks_msec() - started
		print("Summary%s: %d/%d campaigns cleared, %d/%d battles won, %d losses, %d rounds, %.2fs total" % [
			"" if openings.size() == 1 else " [%s]" % str(opening_mode),
			cleared_runs, cleared_runs + failed_runs, total_wins, total_battles,
			total_losses, total_rounds, float(elapsed) / 1000.0,
		])
		if not camp_counts.is_empty():
			print("Camp choices%s: rest %d, recruit %d, crystal %d, forge %d" % [
				"" if openings.size() == 1 else " [%s]" % str(opening_mode),
				int(camp_counts.get("rest", 0)), int(camp_counts.get("recruit", 0)),
				int(camp_counts.get("crystal", 0)), int(camp_counts.get("forge", 0)),
			])
		_print_faction_stats("" if openings.size() == 1 else " [%s]" % str(opening_mode))
		if stats_mode:
			_print_variant_stats()
		total_failed_runs += failed_runs
		gate_cleared += cleared_runs
		gate_runs += cleared_runs + failed_runs
	if min_clear_percent >= 0:
		var clear_pct := 100.0 * float(gate_cleared) / float(maxi(1, gate_runs))
		var gate_line := "Balance gate: %d/%d campaigns cleared (%.1f%%, need %d%%)" % [
			gate_cleared, gate_runs, clear_pct, min_clear_percent,
		]
		print(gate_line)
		if clear_pct + 0.0001 < float(min_clear_percent):
			errors.append(gate_line)
	for line in errors:
		printerr("  %s" % str(line))
	root.remove_child(session)
	session.free()
	_delete_test_files()
	var allow_losses := min_clear_percent >= 0
	quit(0 if errors.is_empty() and (total_failed_runs == 0 or allow_losses) else 1)


func _partner_for(faction: String, run_index: int) -> String:
	if duo_mode != "cycle":
		return ""
	var partners: Array = []
	for info in session.factions:
		var fid := str(info.get("id", ""))
		if not fid.is_empty() and fid != faction:
			partners.append(fid)
	if partners.is_empty():
		return ""
	return str(partners[run_index % partners.size()])


func _play_campaign(faction: String, seed_value: int, opening_mode: String, partner: String = "") -> void:
	var started := Time.get_ticks_msec()
	seed(seed_value)
	session.new_run(opening_mode)
	if tier_arg > 0 and not session.set_tier(tier_arg):
		errors.append("could not set difficulty tier %d" % tier_arg)
		failed_runs += 1
		return
	if not _apply_help_options():
		errors.append("could not set help options '%s'" % help_mode)
		failed_runs += 1
		return
	var run_seed := session.run_seed()
	var run_label := faction if partner.is_empty() else "%s+%s" % [faction, partner]
	var label := "%s %s seed %d" % [opening_mode, run_label, run_seed]
	if session.phase() != "faction":
		errors.append("%s: new_run phase is '%s', expected faction" % [label, session.phase()])
		failed_runs += 1
		return
	if partner.is_empty():
		session.choose_faction(faction)
	else:
		session.choose_primary_faction(faction)
		session.choose_secondary_faction(partner)
	if opening_mode == Session.OPENING_PACK and session.phase() == "build":
		if not session.auto_build_deck():
			errors.append("%s: pack auto-build failed" % label)
			failed_runs += 1
			return
		if not session.finish_build():
			errors.append("%s: pack build could not finish" % label)
			failed_runs += 1
			return
	if session.phase() != "route":
		errors.append("%s: faction pick did not reach route" % label)
		print("%s: FAILED (opening did not reach route)" % label)
		failed_runs += 1
		return
	var stats := {"battles": 0, "wins": 0, "losses": 0, "rounds": 0}
	var failure := _run_campaign(stats)
	if session.phase() == "complete" and failure.is_empty():
		failure = _check_save()
	_finish_campaign(run_label, label, stats, failure, started)


func _run_campaign(stats: Dictionary) -> String:
	var camp_index := 0
	while true:
		var phase: String = session.phase()
		if phase == "complete" or phase == "failed":
			return ""
		if phase == "camp":
			var camp_problem := _resolve_camp(camp_index)
			camp_index += 1
			if not camp_problem.is_empty():
				return camp_problem
			continue
		if phase != "route":
			return "unexpected run phase '%s'" % phase
		var edit_problem := _auto_edit_pack_deck()
		if not edit_problem.is_empty():
			return edit_problem
		var route_problem := _apply_route_choice()
		if not route_problem.is_empty():
			return route_problem
		var node: Dictionary = session.current_node()
		if node.is_empty():
			return "route phase has no current node"
		var problem := _play_node(node, stats)
		if not problem.is_empty():
			return problem
	return ""


## Resolve this step's route fork according to --route.
func _apply_route_choice() -> String:
	if route_mode == "first":
		return ""
	var options: Array = session.node_options()
	if options.size() <= 1:
		return ""
	var choice := 0
	if route_mode == "alternate":
		choice = options.size() - 1
	else:
		var key := "%d:%d" % [session.run_seed(), session.node_index()]
		choice = absi(str(key).hash()) % options.size()
	var target_id := str((options[choice] as Dictionary).get("id", ""))
	if not session.choose_route_node(target_id):
		return "route choice '%s' failed at node %d" % [target_id, session.node_index()]
	return ""


func _auto_edit_pack_deck() -> String:
	if session.opening_mode() != Session.OPENING_PACK:
		return ""
	if not session.open_deck_editor():
		return "pack deck editor could not open from phase '%s'" % session.phase()
	var edited := session.auto_build_deck()
	session.close_deck_editor()
	if not edited:
		return "pack auto-build failed"
	if session.phase() != "route":
		return "closing the deck editor left phase '%s'" % session.phase()
	return ""


func _play_node(node: Dictionary, stats: Dictionary) -> String:
	var node_id := str(node.get("id", "?"))
	var enc: Dictionary = session.encounter(base_setup)
	var content_errors: Array = BattleContent.validate_content(cards, enc)
	if not content_errors.is_empty():
		return "%s encounter invalid: %s" % [node_id, "; ".join(PackedStringArray(content_errors))]
	if mode == "smoke":
		_shrink_smoke_encounter(enc)
	var battle_seed := Session.battle_seed(session.run_seed(), session.node_index())
	var result: Dictionary = Fixture.auto_battle(cards, enc, battle_seed, MAX_STEPS)
	if not bool(result.get("ok", false)):
		return "%s battle error: %s" % [node_id, str(result.get("error", "unknown"))]
	var won := str(result.winner) == "player"
	var enemy_name := str(node.get("enemyName", "?"))
	var battle_rounds := int(result.rounds)
	stats["battles"] = int(stats.get("battles", 0)) + 1
	stats["rounds"] = int(stats.get("rounds", 0)) + battle_rounds
	if stats_mode:
		var key := "%s\t%s" % [node_id, enemy_name]
		if not variant_stats.has(key):
			variant_stats[key] = {"node": node_id, "variant": enemy_name, "battles": 0, "losses": 0}
		variant_stats[key]["battles"] = int(variant_stats[key]["battles"]) + 1
		if not won:
			variant_stats[key]["losses"] = int(variant_stats[key]["losses"]) + 1
	if verbose:
		print("  %s [%s] %s: %s in %d rounds" % [
			node_id, enemy_name, str(node.get("name", "?")), "WIN" if won else "LOSS", battle_rounds,
		])
	if not won:
		return _handle_loss(node_id, node, battle_rounds, stats)
	stats["wins"] = int(stats.get("wins", 0)) + 1
	session.finish_battle(true, battle_rounds)
	if session.phase() == "complete":
		return ""
	if int(stats["wins"]) % reward_every != 0:
		session.decline_reward()
		if session.phase() not in ["route", "camp"]:
			return "declining the reward left phase '%s'" % session.phase()
		return ""
	var node_type := str(node.get("type", ""))
	var extra_picks := bonus_picks + (elite_bonus_picks if node_type in ["elite", "boss"] else 0)
	return _auto_draft(extra_picks)


func _handle_loss(node_id: String, node: Dictionary, battle_rounds: int, stats: Dictionary) -> String:
	stats["losses"] = int(stats.get("losses", 0)) + 1
	session.finish_battle(false, battle_rounds)
	if session.phase() != "failed":
		return "lost battle did not open the failed phase"
	session.retry_current()
	if session.phase() != "route":
		return "retry did not return to route"
	return "%s (%s) lost after %d rounds" % [node_id, str(node.get("name", "?")), battle_rounds]


func _shrink_smoke_encounter(enc: Dictionary) -> void:
	# Logic-check assist: shorten the enemy deck and drop its scripted power
	# so battles end quickly and every node is reached in seconds.
	var enemy_deck: Dictionary = enc.enemy_deck
	enc["enemy_deck"] = {
		"name": str(enemy_deck.get("name", "Enemy")),
		"monsters": enemy_deck.get("monsters", []).slice(0, SMOKE_ENEMY_MONSTERS),
		"items": [],
	}
	enc.erase("enemy_power")


func _print_faction_stats(suffix: String) -> void:
	if faction_stats.is_empty():
		return
	var parts: Array = []
	var keys: Array = faction_stats.keys()
	keys.sort()
	for key in keys:
		var entry: Dictionary = faction_stats[key]
		parts.append("%s %d/%d" % [str(key), int(entry.get("cleared", 0)), int(entry.get("runs", 0))])
	print("Faction clears%s: %s" % [suffix, ", ".join(PackedStringArray(parts))])


func _print_variant_stats() -> void:
	if variant_stats.is_empty():
		return
	print("Variant stats: losses/battles (loss rate):")
	var keys: Array = variant_stats.keys()
	keys.sort()
	for raw_key in keys:
		var entry: Dictionary = variant_stats[raw_key]
		var battles := int(entry.get("battles", 0))
		var losses := int(entry.get("losses", 0))
		print("  %s\t%s\t%d/%d\t%.1f%%" % [
			str(entry.get("node", "")), str(entry.get("variant", "")), losses, battles,
			100.0 * float(losses) / float(maxi(1, battles)),
		])


func _finish_campaign(
	faction: String, label: String, stats: Dictionary, failure: String, started: int
) -> void:
	var battles := int(stats.get("battles", 0))
	var rounds := int(stats.get("rounds", 0))
	var deck_sizes: Dictionary = session.deck_pile_sizes()
	var deck_monsters := int(deck_sizes.get("monsters", 0))
	var deck_items := int(deck_sizes.get("items", 0))
	var deck_note := "deck %dM/%dI" % [deck_monsters, deck_items]
	if session.opening_mode() == Session.OPENING_PACK:
		var reserve_sizes: Dictionary = session.reserve_pile_sizes()
		deck_note += ", reserve %dM/%dI" % [
			int(reserve_sizes.get("monsters", 0)), int(reserve_sizes.get("items", 0)),
		]
	var elapsed := Time.get_ticks_msec() - started
	total_battles += battles
	total_wins += int(stats.get("wins", 0))
	total_losses += int(stats.get("losses", 0))
	total_rounds += rounds
	if not faction_stats.has(faction):
		faction_stats[faction] = {"runs": 0, "cleared": 0, "losses": 0}
	faction_stats[faction]["runs"] = int(faction_stats[faction]["runs"]) + 1
	faction_stats[faction]["losses"] = int(faction_stats[faction]["losses"]) + int(stats.get("losses", 0))
	if failure.is_empty():
		faction_stats[faction]["cleared"] = int(faction_stats[faction]["cleared"]) + 1
		cleared_runs += 1
		print("%s: CLEARED in %.2fs — %d battles, %d rounds, %s" % [
			faction, float(elapsed) / 1000.0, battles, rounds, deck_note,
		])
	else:
		failed_runs += 1
		errors.append("%s: %s" % [label, failure])
		print("%s: FAILED at %s — %d battles, %d rounds" % [faction, failure, battles, rounds])


func _next_camp_option(index: int) -> String:
	if camp_mode != "cycle":
		return camp_mode
	return str(CAMP_CYCLE[index % CAMP_CYCLE.size()])


func _thin_one_card() -> bool:
	var ids: Array = session.deck_card_ids()
	if session.opening_mode() == Session.OPENING_PACK:
		ids = session.collection_card_ids()
	if ids.is_empty():
		return false
	session.remove_card(str(ids.back()))
	return true


# dup-ok: forge and draft camp fallbacks both use the crystal boon
func _resolve_camp(choice_index: int) -> String:
	if session.phase() != "camp":
		return "camp resolver called outside the camp phase"
	var option := _next_camp_option(choice_index)
	session.choose_camp_option(option)
	if option == "forge" and session.phase() == "route":
		option = "crystal"
	camp_counts[option] = int(camp_counts.get(option, 0)) + 1
	var phase: String = session.phase()
	if verbose:
		print("  camp: %s" % option)
	match phase:
		"route":
			return ""
		"forge":
			var forge_ids: Array = session.forge_card_ids()
			if not forge_ids.is_empty():
				var forge_target := str(forge_ids[0])
				var forge_score := -1
				for raw_id in forge_ids:
					var forge_card: Dictionary = session.cards.get(str(raw_id), {})
					var score := int(forge_card.get("cost", 0)) * 100 + int(forge_card.get("hp", 0))
					if score > forge_score:
						forge_score = score
						forge_target = str(raw_id)
				if not session.upgrade_card(forge_target):
					return "forge upgrade failed"
			else:
				session.cancel_forge()
				if session.phase() != "camp":
					return "empty forge fallback left phase '%s'" % session.phase()
				session.choose_camp_option("crystal")
				camp_counts["crystal"] = int(camp_counts.get("crystal", 0)) + 1
			if session.phase() != "route":
				return "camp forge did not finish (phase '%s')" % session.phase()
			return ""
		"draft":
			var draft_problem := _auto_draft(0, true)
			if not draft_problem.is_empty():
				return draft_problem
			if session.phase() == "camp":
				# No offer fits the starter cap; fall back to the crystal boon.
				session.choose_camp_option("crystal")
				camp_counts["crystal"] = int(camp_counts.get("crystal", 0)) + 1
				if session.phase() != "route":
					return "camp fallback left phase '%s'" % session.phase()
			return ""
		"remove":
			for _i in range(4):
				if session.phase() != "remove":
					break
				if not _thin_one_card():
					session.cancel_remove()
					break
			if session.phase() != "route":
				return "camp rest did not finish (phase '%s')" % session.phase()
			return ""
	return "camp option %s left unexpected phase '%s'" % [option, phase]


func _apply_card_probe() -> void:
	var stripped := 0
	for store in [cards, session.cards]:
		for raw_id in store:
			var card: Dictionary = store[raw_id]
			if str(card.get("pool", "")) != "player" or not ("war" in card.get("kind_list", [])):
				continue
			if _strip_probe_powers(card):
				stripped += 1
	print("probe %s: stripped powers from %d War cards" % [probe_mode, stripped / 2])


func _strip_probe_powers(card: Dictionary) -> bool:
	var is_monster := str(card.get("type", "")) == "monster"
	var names: Array = []
	match probe_mode:
		"no-reach":
			names = ["reach"]
		"no-rally":
			if not is_monster:
				names = ["rally"]
		"no-rally-all":
			names = ["rally"]
		"no-rally-counter":
			for power in card.get("power_list", []):
				if not is_monster and str(power.get("name", "")) == "counter":
					names = ["rally"]
					break
		"no-fear":
			names = ["fear"]
		"no-fear-rally":
			names = ["fear"]
			if not is_monster:
				names.append("rally")
	if names.is_empty():
		return false
	var kept: Array = []
	var removed := false
	for power in card.get("power_list", []):
		if str(power.get("name", "")) in names:
			removed = true
		else:
			kept.append(power)
	if removed:
		card["power_list"] = kept
	return removed


func _best_offer() -> Dictionary:
	var factions: Array = Fixture.FACTIONS
	if probe_mode == "mono-draft":
		factions = [session.faction_id()]
	var fair_ties := probe_mode != "legacy-ties"
	var best_score := -1
	var tied: Array = []
	var tied_ids := {}
	var legacy_pick := ""
	var legacy_faction := ""
	for faction_id in factions:
		for raw_id in session.draft_offers_for(str(faction_id)):
			var card_id := str(raw_id)
			if not session.can_add_recruit(card_id):
				continue
			var card: Dictionary = session.cards.get(card_id, {})
			var score := int(card.get("score", 0))
			if score > best_score:
				best_score = score
				tied = []
				tied_ids = {}
				legacy_pick = card_id
				legacy_faction = str(faction_id)
			if fair_ties and score == best_score and not tied_ids.has(card_id):
				tied_ids[card_id] = true
				tied.append({"faction": str(faction_id), "card": card_id})
	if best_score < 0:
		return {"problem": "", "faction": "", "card": ""}
	if not fair_ties:
		return {"problem": "", "faction": legacy_faction, "card": legacy_pick}
	# Break score ties with a seeded pick so no faction is favored by list order.
	var chosen: Dictionary = tied[0]
	if tied.size() > 1:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(session.run.get("seed", 0)) + int(session.run.get("node", 0)) * 7919 + best_score * 131
		chosen = tied[rng.randi_range(0, tied.size() - 1)]
	return {"problem": "", "faction": str(chosen.get("faction", "")), "card": str(chosen.get("card", ""))}


func _random_offer() -> Dictionary:
	# "Same faction" strategy: pick uniformly from legal offers on the tabs of
	# the factions already in the starter (primary, plus partner for duo).
	var factions: Array = [session.faction_id()]
	var partner := session.secondary_faction_id()
	if probe_mode != "mono-draft" and not partner.is_empty() and partner != session.faction_id():
		factions.append(partner)
	var seen := {}
	var candidates: Array = []
	for raw_faction in factions:
		var faction_id := str(raw_faction)
		if faction_id.is_empty():
			continue
		for raw_id in session.draft_offers_for(faction_id):
			var card_id := str(raw_id)
			if seen.has(card_id) or not session.can_add_recruit(card_id):
				continue
			seen[card_id] = true
			candidates.append({"faction": faction_id, "card": card_id})
	if candidates.is_empty():
		return {"problem": "", "faction": "", "card": ""}
	candidates.sort_custom(func(a, b): return str(a["card"]) < str(b["card"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(session.run.get("seed", 0)) + int(session.run.get("node", 0)) * 7919 + 424242
	var chosen: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
	return {"problem": "", "faction": str(chosen.get("faction", "")), "card": str(chosen.get("card", ""))}


func _bonus_draft_pick() -> String:
	if not session.open_bonus_draft():
		# dup-ok: repeated draft offer validation
		return "bonus draft could not open from phase '%s'" % session.phase()
	var best := _random_offer() if draft_mode == "random" else _best_offer()
	if not str(best.problem).is_empty():
		return str(best.problem)
	if str(best.card).is_empty() or str(best.faction).is_empty():
		session.decline_reward()
		return ""
	session.choose_draft_faction(str(best.faction))
	session.choose_recruit(str(best.card))
	if session.phase() not in ["route", "camp"]:
		return "bonus draft step did not return to route (phase '%s')" % session.phase()
	return ""


func _auto_draft(extra_picks: int = 0, force_pick: bool = false) -> String:
	if session.phase() != "draft":
		return "winning battle did not open the draft phase (phase '%s')" % session.phase()
	var best := _random_offer() if draft_mode == "random" else _best_offer()
	if not str(best.problem).is_empty():
		return str(best.problem)
	if (draft_mode == "skip" and not force_pick) or str(best.card).is_empty() or str(best.faction).is_empty():
		session.skip_recruit()
		if session.phase() == "remove":
			if not _thin_one_card():
				session.cancel_remove()
		elif session.phase() not in ["route", "camp"]:
			return "skipping recruit left unexpected phase '%s'" % session.phase()
	else:
		session.choose_draft_faction(str(best.faction))
		session.choose_recruit(str(best.card))
		for _i in range(extra_picks):
			var bonus_problem := _bonus_draft_pick()
			if not bonus_problem.is_empty():
				return bonus_problem
	if session.phase() not in ["route", "camp"]:
		return "draft step did not return to route (phase '%s')" % session.phase()
	return ""


func _check_save() -> String:
	if not FileAccess.file_exists(SAVE_PATH):
		return "campaign save file is missing"
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (saved is Dictionary):
		return "campaign save file is not valid JSON"
	var reloaded = Session.new()
	reloaded.save_path = SAVE_PATH
	reloaded.run_log_path = LOG_PATH
	reloaded.profile_path = PROFILE_PATH
	root.add_child(reloaded)
	var problem := ""
	if reloaded.run.is_empty():
		problem = "campaign save did not reload into a fresh session"
	elif reloaded.phase() != session.phase():
		problem = "reloaded phase '%s' does not match run phase '%s'" % [
			reloaded.phase(), session.phase(),
		]
	elif reloaded.node_index() != session.node_index():
		problem = "reloaded node %d does not match run node %d" % [
			reloaded.node_index(), session.node_index(),
		]
	else:
		var run_deck: Dictionary = session.run.get("deck", {})
		var loaded_deck: Dictionary = reloaded.run.get("deck", {})
		var run_reserve: Dictionary = session.run.get("reserve", {})
		var loaded_reserve: Dictionary = reloaded.run.get("reserve", {})
		if reloaded.opening_mode() != session.opening_mode():
			problem = "reloaded opening does not match run opening"
		elif not _same_cards(loaded_deck.get("monsters", []), run_deck.get("monsters", [])) \
			or not _same_cards(loaded_deck.get("items", []), run_deck.get("items", [])):
			problem = "reloaded deck does not match run deck"
		elif not _same_cards(loaded_reserve.get("monsters", []), run_reserve.get("monsters", [])) \
			or not _same_cards(loaded_reserve.get("items", []), run_reserve.get("items", [])):
			problem = "reloaded reserve does not match run reserve"
		elif JSON.stringify(reloaded.run.get("boons", {})) != JSON.stringify(session.run.get("boons", {})):
			problem = "reloaded boons do not match run boons"
		elif JSON.stringify(reloaded.run.get("route_path", {})) != JSON.stringify(session.run.get("route_path", {})):
			problem = "reloaded route choices do not match run route choices"
		elif JSON.stringify(reloaded.run.get("card_upgrades", {})) != JSON.stringify(session.run.get("card_upgrades", {})):
			problem = "reloaded forge upgrades do not match run forge upgrades"
		elif reloaded.selected_tier() != session.selected_tier():
			problem = "reloaded difficulty tier does not match run tier"
		elif reloaded.secondary_faction_id() != session.secondary_faction_id():
			problem = "reloaded partner does not match run partner"
		elif JSON.stringify(reloaded.run.get("help", {})) != JSON.stringify(session.run.get("help", {})):
			problem = "reloaded help options do not match run help options"
	root.remove_child(reloaded)
	reloaded.free()
	return problem


static func _same_cards(first: Array, second: Array) -> bool:
	if first.size() != second.size():
		return false
	for index in range(first.size()):
		if str(first[index]) != str(second[index]):
			return false
	return true
