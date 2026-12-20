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
##   --draft pick|skip  take the strongest offer, or skip and thin the deck
##                    (skip keeps a small deck, so a campaign can still lose)
##   --bonus N        extra recruit picks after every rewarded victory (default 0)
##   --elite-extra N  extra recruit picks after elite/boss victories (default 0)
##   --reward-every N grant the victory reward only on every Nth win (default 1)
##   --camp MODE      camp reward policy: rest, recruit, crystal, or cycle
##                    (cycle picks crystal, recruit, rest in order; default cycle)
##   --verbose        print one line per battle
##
## Exits 0 only when every campaign reaches the complete phase with no errors.

const BattleContent = preload("res://scripts/core/battle_content.gd")
const Session = preload("res://scripts/core/campaign_session.gd")
const Fixture = preload("res://tests/support/support.gd")

const SAVE_PATH := "user://campaign_sim.json"
const LOG_PATH := "user://campaign_sim_log.json"
const MAX_STEPS := 80
const SMOKE_ENEMY_MONSTERS := 1
const DRAFT_MODES := ["pick", "skip"]
const RUN_MODES := ["smoke", "full"]
const CAMP_MODES := ["rest", "recruit", "crystal", "cycle"]
const CAMP_CYCLE := ["crystal", "recruit", "rest"]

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
var camp_counts: Dictionary = {}
var verbose := false
var session: Session = null
var failed_runs := 0
var cleared_runs := 0
var total_battles := 0
var total_wins := 0
var total_losses := 0
var total_rounds := 0
var factions_to_run: Array = []
var runs_per_faction := 1
var base_seed := 20261219
var faction_arg := "all"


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
		_usage_error(2, "Unknown --draft '%s' (use pick or skip)" % draft_mode)
		return false
	mode = str(args.get("mode", "smoke"))
	if mode not in RUN_MODES:
		_usage_error(2, "Unknown --mode '%s' (use smoke or full)" % mode)
		return false
	camp_mode = str(args.get("camp", "cycle"))
	if camp_mode not in CAMP_MODES:
		_usage_error(2, "Unknown --camp '%s' (use rest, recruit, crystal or cycle)" % camp_mode)
		return false
	verbose = str(args.get("verbose", "0")) != "0"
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
	if not option_errors.is_empty():
		for message in option_errors:
			printerr(str(message))
		quit(2)
		return false
	return true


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


func _run() -> void:
	Fixture.delete_user_file(SAVE_PATH)
	Fixture.delete_user_file(LOG_PATH)
	session = Session.new()
	session.save_path = SAVE_PATH
	session.run_log_path = LOG_PATH
	root.add_child(session)
	if session.campaign.is_empty() or session.factions.is_empty():
		printerr("Campaign data failed to load")
		root.remove_child(session)
		session.free()
		quit(1)
		return
	print("=== Headless campaign simulation ===")
	print("factions: %s | campaigns per faction: %d | base seed: %d | mode: %s | draft: %s | camp: %s | rewards: +%d all, +%d elite/boss, every %d win" % [
		faction_arg, runs_per_faction, base_seed, mode, draft_mode, camp_mode,
		bonus_picks, elite_bonus_picks, reward_every,
	])
	var started := Time.get_ticks_msec()
	for faction_index in range(factions_to_run.size()):
		var faction := str(factions_to_run[faction_index])
		for run_index in range(runs_per_faction):
			var seed_value := base_seed + faction_index * 10007 + run_index * 37
			_play_campaign(faction, seed_value)
	var elapsed := Time.get_ticks_msec() - started
	print("Summary: %d/%d campaigns cleared, %d/%d battles won, %d losses, %d rounds, %.2fs total" % [
		cleared_runs, cleared_runs + failed_runs, total_wins, total_battles,
		total_losses, total_rounds, float(elapsed) / 1000.0,
	])
	if not camp_counts.is_empty():
		print("Camp choices: rest %d, recruit %d, crystal %d" % [
			int(camp_counts.get("rest", 0)), int(camp_counts.get("recruit", 0)),
			int(camp_counts.get("crystal", 0)),
		])
	for line in errors:
		printerr("  %s" % str(line))
	root.remove_child(session)
	session.free()
	Fixture.delete_user_file(SAVE_PATH)
	Fixture.delete_user_file(LOG_PATH)
	quit(0 if errors.is_empty() and failed_runs == 0 else 1)


func _play_campaign(faction: String, seed_value: int) -> void:
	var started := Time.get_ticks_msec()
	seed(seed_value)
	session.new_run()
	var run_seed := session.run_seed()
	var label := "%s seed %d" % [faction, run_seed]
	if session.phase() != "faction":
		errors.append("%s: new_run phase is '%s', expected faction" % [label, session.phase()])
		failed_runs += 1
		return
	session.choose_faction(faction)
	if session.phase() != "route":
		errors.append("%s: choose_faction did not reach route" % label)
		print("%s: FAILED (starter faction rejected)" % label)
		failed_runs += 1
		return
	var stats := {"battles": 0, "wins": 0, "losses": 0, "rounds": 0}
	var failure := _run_campaign(stats)
	if session.phase() == "complete" and failure.is_empty():
		failure = _check_save()
	_finish_campaign(faction, label, stats, failure, started)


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
		var node: Dictionary = session.current_node()
		if node.is_empty():
			return "route phase has no current node"
		var problem := _play_node(node, stats)
		if not problem.is_empty():
			return problem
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
	var battle_rounds := int(result.rounds)
	stats["battles"] = int(stats.get("battles", 0)) + 1
	stats["rounds"] = int(stats.get("rounds", 0)) + battle_rounds
	if verbose:
		print("  %s %s: %s in %d rounds" % [
			node_id, str(node.get("name", "?")), "WIN" if won else "LOSS", battle_rounds,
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


func _finish_campaign(
	faction: String, label: String, stats: Dictionary, failure: String, started: int
) -> void:
	var battles := int(stats.get("battles", 0))
	var rounds := int(stats.get("rounds", 0))
	var deck_sizes: Dictionary = session.deck_pile_sizes()
	var deck_monsters := int(deck_sizes.get("monsters", 0))
	var deck_items := int(deck_sizes.get("items", 0))
	var elapsed := Time.get_ticks_msec() - started
	total_battles += battles
	total_wins += int(stats.get("wins", 0))
	total_losses += int(stats.get("losses", 0))
	total_rounds += rounds
	if failure.is_empty():
		cleared_runs += 1
		print("%s: CLEARED in %.2fs — %d battles, %d rounds, deck %dM/%dI" % [
			faction, float(elapsed) / 1000.0, battles, rounds, deck_monsters, deck_items,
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
	if ids.is_empty():
		return false
	session.remove_card(str(ids.back()))
	return true


func _resolve_camp(choice_index: int) -> String:
	if session.phase() != "camp":
		return "camp resolver called outside the camp phase"
	var option := _next_camp_option(choice_index)
	session.choose_camp_option(option)
	camp_counts[option] = int(camp_counts.get(option, 0)) + 1
	var phase: String = session.phase()
	if verbose:
		print("  camp: %s" % option)
	match phase:
		"route":
			return ""
		"draft":
			return _auto_draft(0, true)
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


func _best_offer() -> Dictionary:
	var best_faction := ""
	var pick := ""
	var best_score := -1
	for faction_id in Fixture.FACTIONS:
		for raw_id in session.draft_offers_for(str(faction_id)):
			var card: Dictionary = session.cards.get(str(raw_id), {})
			var score := int(card.get("score", 0))
			if score > best_score:
				best_score = score
				pick = str(raw_id)
				best_faction = str(faction_id)
	return {"problem": "", "faction": best_faction, "card": pick}


func _bonus_draft_pick() -> String:
	if not session.open_bonus_draft():
		# dup-ok: repeated draft offer validation
		return "bonus draft could not open from phase '%s'" % session.phase()
	var best := _best_offer()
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
	var best := _best_offer()
	if not str(best.problem).is_empty():
		return str(best.problem)
	if (draft_mode == "skip" and not force_pick) or str(best.card).is_empty() or str(best.faction).is_empty():
		session.skip_recruit()
		if session.phase() != "remove":
			return "skipping recruit did not open the remove phase"
		if not _thin_one_card():
			session.cancel_remove()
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
		if not _same_cards(loaded_deck.get("monsters", []), run_deck.get("monsters", [])) \
			or not _same_cards(loaded_deck.get("items", []), run_deck.get("items", [])):
			problem = "reloaded deck does not match run deck"
		elif JSON.stringify(reloaded.run.get("boons", {})) != JSON.stringify(session.run.get("boons", {})):
			problem = "reloaded boons do not match run boons"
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
