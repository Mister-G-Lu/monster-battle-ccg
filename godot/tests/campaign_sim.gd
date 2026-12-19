extends SceneTree

## Headless campaign bot: plays real campaign runs with no scenes, window or
## animations, so campaign logic can be smoke-tested in seconds.
##
## Run from the godot/ directory:
##   ./tools/Godot_v4.7.1-stable_win64_console.exe --headless --path . \
##     -s res://tests/campaign_sim.gd -- --faction all --runs 1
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
##   --verbose        print one line per battle
##
## Exits 0 only when every campaign reaches the complete phase with no errors.

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const Session = preload("res://scripts/core/campaign_session.gd")
const Fixture = preload("res://tests/support.gd")

const SAVE_PATH := "user://campaign_sim.json"
const MAX_STEPS := 80
const SMOKE_ENEMY_MONSTERS := 1

var cards: Dictionary = {}
var base_setup: Dictionary = {}
var args: Dictionary = {}
var errors: Array = []
var draft_mode := "pick"
var mode := "smoke"
var verbose := false
var session: Node = null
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
		printerr("Campaign sim cannot start without content")
		quit(1)
		return
	cards = loaded.cards
	base_setup = loaded.setup
	draft_mode = str(args.get("draft", "pick"))
	if draft_mode != "pick" and draft_mode != "skip":
		printerr("Unknown --draft '%s' (use pick or skip)" % draft_mode)
		quit(2)
		return
	mode = str(args.get("mode", "smoke"))
	if mode != "smoke" and mode != "full":
		printerr("Unknown --mode '%s' (use smoke or full)" % mode)
		quit(2)
		return
	verbose = str(args.get("verbose", "0")) != "0"
	faction_arg = str(args.get("faction", "all"))
	var factions: Array = Fixture.FACTIONS.duplicate()
	if faction_arg != "all":
		if not Fixture.FACTIONS.has(faction_arg):
			printerr("Unknown --faction '%s' (use all or one of: %s)" % [
				faction_arg, ", ".join(PackedStringArray(Fixture.FACTIONS)),
			])
			quit(2)
			return
		factions = [faction_arg]
	factions_to_run = factions
	var option_errors: Array = []
	runs_per_faction = _read_int_arg("runs", 1, 1, option_errors)
	base_seed = _read_int_arg("seed", 20261219, 0, option_errors)
	if not option_errors.is_empty():
		for message in option_errors:
			printerr(str(message))
		quit(2)
		return
	# Wait one deferred step so root is inside the tree and Session._ready runs.
	call_deferred("_run")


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
	session = Session.new()
	session.save_path = SAVE_PATH
	root.add_child(session)
	if session.campaign.is_empty() or session.factions.is_empty():
		printerr("Campaign data failed to load")
		root.remove_child(session)
		session.free()
		quit(1)
		return
	print("=== Headless campaign simulation ===")
	print("factions: %s | campaigns per faction: %d | base seed: %d | mode: %s | draft: %s" % [
		faction_arg, runs_per_faction, base_seed, mode, draft_mode,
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
	for line in errors:
		printerr("  %s" % str(line))
	root.remove_child(session)
	session.free()
	Fixture.delete_user_file(SAVE_PATH)
	quit(0 if errors.is_empty() and failed_runs == 0 else 1)


func _play_campaign(faction: String, seed_value: int) -> void:
	var started := Time.get_ticks_msec()
	seed(seed_value)
	session.new_run()
	var run_seed := int(session.run.get("seed", 0))
	var label := "%s seed %d" % [faction, run_seed]
	if str(session.run.get("phase", "")) != "faction":
		errors.append("%s: new_run phase is '%s', expected faction" % [label, str(session.run.get("phase", ""))])
		failed_runs += 1
		return
	session.choose_faction(faction)
	if str(session.run.get("phase", "")) != "route":
		errors.append("%s: choose_faction did not reach route" % label)
		print("%s: FAILED (starter faction rejected)" % label)
		failed_runs += 1
		return
	var battles := 0
	var wins := 0
	var losses := 0
	var rounds := 0
	var failure := ""
	while str(session.run.get("phase", "")) == "route":
		var node: Dictionary = session.current_node()
		if node.is_empty():
			failure = "route phase has no current node"
			break
		var node_id := str(node.get("id", "?"))
		var enc: Dictionary = session.encounter(base_setup)
		var content_errors: Array = BattleEngine.validate_content(cards, enc)
		if not content_errors.is_empty():
			failure = "%s encounter invalid: %s" % [node_id, "; ".join(PackedStringArray(content_errors))]
			break
		if mode == "smoke":
			# Logic-check assist: shorten the enemy deck and drop its scripted
			# power so battles end quickly and every node is reached in seconds.
			var enemy_deck: Dictionary = enc.enemy_deck
			enc["enemy_deck"] = {
				"name": str(enemy_deck.get("name", "Enemy")),
				"monsters": enemy_deck.get("monsters", []).slice(0, SMOKE_ENEMY_MONSTERS),
				"items": [],
			}
			enc.erase("enemy_power")
		var battle_seed := int(session.run.seed) + int(session.run.node) * 1009
		var result: Dictionary = Fixture.auto_battle(cards, enc, battle_seed, MAX_STEPS)
		if not bool(result.get("ok", false)):
			failure = "%s battle error: %s" % [node_id, str(result.get("error", "unknown"))]
			break
		var won := str(result.winner) == "player"
		var battle_rounds := int(result.rounds)
		battles += 1
		rounds += battle_rounds
		if verbose:
			print("  %s %s: %s in %d rounds" % [
				node_id, str(node.get("name", "?")), "WIN" if won else "LOSS", battle_rounds,
			])
		if not won:
			losses += 1
			session.finish_battle(false)
			if str(session.run.get("phase", "")) != "failed":
				failure = "lost battle did not open the failed phase"
				break
			session.retry_current()
			if str(session.run.get("phase", "")) != "route":
				failure = "retry did not return to route"
				break
			failure = "%s (%s) lost after %d rounds" % [node_id, str(node.get("name", "?")), battle_rounds]
			break
		wins += 1
		session.finish_battle(true)
		if str(session.run.get("phase", "")) == "complete":
			break
		var draft_problem := _auto_draft()
		if not draft_problem.is_empty():
			failure = draft_problem
			break
	if str(session.run.get("phase", "")) == "complete" and failure.is_empty():
		failure = _check_save()
	var deck_monsters: int = session.run.get("deck", {}).get("monsters", []).size()
	var deck_items: int = session.run.get("deck", {}).get("items", []).size()
	var elapsed := Time.get_ticks_msec() - started
	total_battles += battles
	total_wins += wins
	total_losses += losses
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


func _auto_draft() -> String:
	if str(session.run.get("phase", "")) != "draft":
		return "winning battle did not open the draft phase (phase '%s')" % str(session.run.get("phase", ""))
	# Preview every faction's offers and take the strongest card on offer.
	var best_faction := ""
	var pick := ""
	var best_score := -1
	for faction_id in Fixture.FACTIONS:
		session.choose_draft_faction(str(faction_id))
		if str(session.run.get("phase", "")) != "draft":
			return "draft preview %s left the draft phase" % str(faction_id)
		for raw_id in session.run.get("draft", []):
			var card: Dictionary = session.cards.get(str(raw_id), {})
			var score := int(card.get("score", 0))
			if score > best_score:
				best_score = score
				pick = str(raw_id)
				best_faction = str(faction_id)
	if draft_mode == "skip" or pick.is_empty() or best_faction.is_empty():
		session.skip_recruit()
		if str(session.run.get("phase", "")) != "remove":
			return "skipping recruit did not open the remove phase"
		var items: Array = session.run.get("deck", {}).get("items", [])
		if not items.is_empty():
			session.remove_card(str(items[items.size() - 1]))
		else:
			session.cancel_remove()
	else:
		session.choose_draft_faction(best_faction)
		session.choose_recruit(pick)
	if str(session.run.get("phase", "")) != "route":
		return "draft step did not return to route (phase '%s')" % str(session.run.get("phase", ""))
	return ""


func _check_save() -> String:
	if not FileAccess.file_exists(SAVE_PATH):
		return "campaign save file is missing"
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (saved is Dictionary):
		return "campaign save file is not valid JSON"
	var reloaded = Session.new()
	reloaded.save_path = SAVE_PATH
	root.add_child(reloaded)
	var problem := ""
	if reloaded.run.is_empty():
		problem = "campaign save did not reload into a fresh session"
	elif str(reloaded.run.get("phase", "")) != str(session.run.get("phase", "")):
		problem = "reloaded phase '%s' does not match run phase '%s'" % [
			str(reloaded.run.get("phase", "")), str(session.run.get("phase", "")),
		]
	elif int(reloaded.run.get("node", -1)) != int(session.run.get("node", -2)):
		problem = "reloaded node %d does not match run node %d" % [
			int(reloaded.run.get("node", -1)), int(session.run.get("node", -2)),
		]
	else:
		var run_deck: Dictionary = session.run.get("deck", {})
		var loaded_deck: Dictionary = reloaded.run.get("deck", {})
		if not _same_cards(loaded_deck.get("monsters", []), run_deck.get("monsters", [])) \
			or not _same_cards(loaded_deck.get("items", []), run_deck.get("items", [])):
			problem = "reloaded deck does not match run deck"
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
