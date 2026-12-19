extends SceneTree

## Headless AI-vs-AI balance simulator for mono-faction decks.
##
## Run from the godot/ directory:
##   ./tools/Godot_v4.7.1-stable_win64_console.exe --headless --path . \
##     -s res://tests/balance_sim.gd -- --seeds 20 --deck-mode random
##
## `--deck-mode random` draws a fresh mono-faction deck each game (10 random
## monsters, 3 random faction equips, 2 random faction armors, Potion and
## Dragon'S Tear). It is the primary faction-balance sample.
## `--deck-mode fixed` uses one hand-picked example deck per faction; treat those
## numbers as decklist examples, not as a faction balance estimate.
##
## Mono decks use faction-specific gear only (neutral all-kind gear is excluded).
## Each ordered faction pair plays `seeds` games with the first faction on the
## player side. Ordered pairs include both side assignments, so side bias is
## visible. Mirror matches (same faction on both sides) are also run by default
## and reported separately as a side-bias check.

const ContentLoader = preload("res://scripts/core/content_loader.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")

const FACTIONS := ["war", "fortune", "balance", "nature", "chaos"]
const MAX_STEPS := 80
const DECK_MONSTERS := 10
const DECK_ITEMS := 7
const NEUTRAL_CONSUMES := ["40003", "40012"]  # Potion, Dragon'S Tear

## One fixed, representative mono-faction deck per faction (10 monsters, 7
## items: 3 faction equips, 2 faction armors, 2 neutral consumes).
## Items marked with a faction kind only attach to that faction's monsters.
const FIXED_DECKS := {
	"war": {
		"name": "War",
		"monsters": [
			"110011", "110051", "110181", "110081", "110101",
			"110061", "110041", "110121", "110031", "110191",
		],
		"items": ["31001", "31022", "31007", "21001", "21021", "40003", "40012"],
	},
	"fortune": {
		"name": "Fortune",
		"monsters": [
			"120021", "120041", "120031", "120111", "120101",
			"120011", "120051", "120181", "120171", "120191",
		],
		"items": ["32002", "32007", "32030", "22001", "22009", "40003", "40012"],
	},
	"balance": {
		"name": "Balance",
		"monsters": [
			"130011", "130031", "130161", "130121", "130151",
			"130021", "130051", "130041", "130101", "130061",
		],
		"items": ["33003", "33014", "33012", "23001", "23009", "40003", "40012"],
	},
	"nature": {
		"name": "Nature",
		"monsters": [
			"140061", "140011", "140031", "140021", "140181",
			"140051", "140161", "140041", "140171", "140131",
		],
		"items": ["34001", "34009", "34007", "24001", "24025", "40003", "40012"],
	},
	"chaos": {
		"name": "Chaos",
		"monsters": [
			"150011", "150021", "150041", "150191", "150161",
			"150061", "150051", "150101", "150031", "150141",
		],
		"items": ["35001", "35017", "35024", "25001", "25009", "40003", "40012"],
	},
}

var cards: Dictionary = {}
var pools: Dictionary = {}
var args: Dictionary = {}
var errors: Array = []


func _initialize() -> void:
	args = _parse_args(OS.get_cmdline_user_args())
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
	var seeds := maxi(1, int(args.get("seeds", "5")))
	var base_seed := int(args.get("base-seed", "20261218"))
	var deck_mode := str(args.get("deck-mode", "fixed"))
	var mirror := str(args.get("mirror", "1")) != "0"
	if deck_mode != "fixed" and deck_mode != "random":
		printerr("Unknown --deck-mode '%s' (use fixed or random)" % deck_mode)
		quit(2)
		return
	_validate_fixed_decks()
	if not errors.is_empty():
		_report_errors()
		quit(1)
		return
	var report := _run(seeds, base_seed, deck_mode, mirror)
	_print_report(report, seeds, base_seed, deck_mode, mirror)
	quit(0 if errors.is_empty() else 1)


func _parse_args(raw: Array) -> Dictionary:
	var out: Dictionary = {}
	var i := 0
	while i < raw.size():
		var token := str(raw[i])
		if token.begins_with("--"):
			var key := token.substr(2)
			if i + 1 < raw.size() and not str(raw[i + 1]).begins_with("--"):
				out[key] = str(raw[i + 1])
				i += 2
			else:
				out[key] = "1"
				i += 1
		else:
			i += 1
	return out


func _player_cards() -> Array:
	var out: Array = []
	for card in cards.values():
		if str(card.get("pool", "")) == "player":
			out.append(card)
	return out


func _has_kind(card: Dictionary, faction: String) -> bool:
	for kind in card.get("kind_list", []):
		if str(kind) == faction:
			return true
	return false


func _build_pools() -> void:
	for faction in FACTIONS:
		pools[faction] = {"monsters": [], "equips": [], "armors": []}
	for card in _player_cards():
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


func _validate_fixed_decks() -> void:
	for faction in FACTIONS:
		var deck: Dictionary = FIXED_DECKS[faction]
		var monsters: Array = deck.monsters
		var items: Array = deck.items
		if monsters.size() != DECK_MONSTERS:
			errors.append("%s deck has %d monsters, expected %d" % [faction, monsters.size(), DECK_MONSTERS])
		if items.size() != DECK_ITEMS:
			errors.append("%s deck has %d items, expected %d" % [faction, items.size(), DECK_ITEMS])
		for card_id in monsters:
			var card: Dictionary = cards.get(str(card_id), {})
			if card.is_empty():
				errors.append("%s deck unknown monster %s" % [faction, str(card_id)])
				continue
			if str(card.get("type", "")) != "monster" or str(card.get("pool", "")) != "player":
				errors.append("%s deck card %s is not a player monster" % [faction, str(card_id)])
			if not _has_kind(card, faction):
				errors.append("%s deck monster %s is not %s" % [faction, str(card_id), faction])
		for card_id in items:
			var card: Dictionary = cards.get(str(card_id), {})
			if card.is_empty():
				errors.append("%s deck unknown item %s" % [faction, str(card_id)])
				continue
			if str(card.get("type", "")) == "monster" or str(card.get("pool", "")) != "player":
				errors.append("%s deck card %s is not a player item" % [faction, str(card_id)])
			if str(card.get("type", "")) != "consume" and not _has_kind(card, faction):
				errors.append("%s deck item %s does not attach to %s monsters" % [faction, str(card_id), faction])


func _fresh_stats() -> Dictionary:
	return {
		"games": 0,
		"wins": 0,
		"losses": 0,
		"side_wins": 0,
		"side_games": 0,
		"rounds": 0,
		"timeouts": 0,
	}


func _run(seeds: int, base_seed: int, deck_mode: String, mirror: bool) -> Dictionary:
	var overall: Dictionary = {}
	for faction in FACTIONS:
		overall[faction] = _fresh_stats()
	var matrix: Dictionary = {}
	var pair_rows: Array = []
	var mirror_stats := {"games": 0, "own_wins": 0, "rounds": 0, "timeouts": 0, "timeout_own_wins": 0}
	var cross_side := {"games": 0, "own_wins": 0, "timeouts": 0, "timeout_own_wins": 0}
	var pair_index := 0
	var game_index := 0
	for a in FACTIONS:
		matrix[a] = {}
		for b in FACTIONS:
			if a == b and not mirror:
				continue
			var cell := _fresh_stats()
			matrix[a][b] = cell
			for s in range(seeds):
				var game_seed := base_seed + pair_index * 1009 + s * 37
				var deck_a: Dictionary = _deck_for(a, deck_mode, game_seed, game_index)
				var deck_b: Dictionary = deck_a.duplicate(true) if a == b else _deck_for(b, deck_mode, game_seed + 7919, game_index + 1)
				var result := _play_game(a, deck_a, b, deck_b, game_seed)
				game_index += 1
				if not bool(result.ok):
					errors.append("Pair %s-%s seed %d: %s" % [a, b, game_seed, str(result.error)])
					continue
				var winner := str(result.winner)
				var rounds := int(result.rounds)
				var timed_out := bool(result.timeout)
				cell.games += 1
				cell.rounds += rounds
				if timed_out:
					cell.timeouts += 1
				var own_won := winner == "player"
				cell.side_games += 1
				if own_won:
					cell.side_wins += 1
				if a == b:
					mirror_stats.games += 1
					mirror_stats.rounds += rounds
					if timed_out:
						mirror_stats.timeouts += 1
						if own_won:
							mirror_stats.timeout_own_wins += 1
					if own_won:
						mirror_stats.own_wins += 1
					continue
				var winner_faction: String = str(a) if own_won else str(b)
				var loser_faction: String = str(b) if own_won else str(a)
				overall[winner_faction].games += 1
				overall[winner_faction].wins += 1
				overall[winner_faction].rounds += rounds
				if timed_out:
					overall[winner_faction].timeouts += 1
				overall[loser_faction].games += 1
				overall[loser_faction].losses += 1
				overall[loser_faction].rounds += rounds
				if timed_out:
					overall[loser_faction].timeouts += 1
				cross_side.games += 1
				if timed_out:
					cross_side.timeouts += 1
					if own_won:
						cross_side.timeout_own_wins += 1
				if own_won:
					cross_side.own_wins += 1
			pair_index += 1
	for a in FACTIONS:
		for b in FACTIONS:
			if a != b and a < b:
				pair_rows.append(_pair_summary(a, b, matrix[a][b], matrix[b][a]))
	return {
		"overall": overall,
		"matrix": matrix,
		"pairs": pair_rows,
		"mirror": mirror_stats,
		"cross_side": cross_side,
	}


func _pair_summary(a: String, b: String, ab: Dictionary, ba: Dictionary) -> Dictionary:
	var a_wins := 0
	var b_wins := 0
	var games := 0
	var rounds := 0
	var timeouts := 0
	# ab: a is player, b is enemy. a_wins = own wins in ab + enemy wins in ba.
	a_wins = int(ab.side_wins) + (int(ba.games) - int(ba.side_wins))
	b_wins = int(ba.side_wins) + (int(ab.games) - int(ab.side_wins))
	games = int(ab.games) + int(ba.games)
	rounds = int(ab.rounds) + int(ba.rounds)
	timeouts = int(ab.timeouts) + int(ba.timeouts)
	return {"a": a, "b": b, "a_wins": a_wins, "b_wins": b_wins, "games": games, "rounds": rounds, "timeouts": timeouts}


func _deck_for(faction: String, mode: String, seed_value: int, salt: int) -> Dictionary:
	if mode == "fixed":
		return FIXED_DECKS[faction].duplicate(true)
	return _random_deck(faction, seed_value, salt)


func _random_deck(faction: String, seed_value: int, salt: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + salt * 131 + FACTIONS.find(faction) * 17 + 1
	var pool: Dictionary = pools[faction]
	var monsters: Array = []
	var items: Array = []
	# Uniform sample from the faction pool: no forced top-end card and no
	# per-faction curve assumption. Each game gets a fresh deck.
	_take_random(pool.monsters, DECK_MONSTERS, rng, monsters)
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


func _play_game(
	a: String, deck_a: Dictionary, b: String, deck_b: Dictionary, seed_value: int
) -> Dictionary:
	for side in [["player", deck_a], ["enemy", deck_b]]:
		var deck: Dictionary = side[1]
		if deck.get("monsters", []).size() != DECK_MONSTERS or deck.get("items", []).size() != DECK_ITEMS:
			return {
				"ok": false,
				"error": "%s deck has %d monsters / %d items" % [
					str(side[0]), deck.get("monsters", []).size(), deck.get("items", []).size()
				],
			}
	var setup := {
		"battle_id": "balance_sim",
		"title": "Balance Sim",
		"max_rounds": 50,
		"player_deck": deck_a,
		"enemy_deck": deck_b,
		"own_user_id": "player",
		"enemy_name": b.capitalize(),
	}
	var engine = BattleEngine.new(cards, setup, seed_value)
	engine.start()
	engine.take_commands()
	var steps := 0
	while not engine.is_over and steps < MAX_STEPS:
		engine.ai_prep_for(engine.own, engine.enemy)
		engine.take_commands()
		if engine.is_over:
			break
		var move_error: String = engine.handle_attack()
		if not move_error.is_empty():
			return {"ok": false, "error": "handle_attack returned %s" % move_error}
		engine.take_commands()
		steps += 1
	if not engine.is_over:
		return {"ok": false, "error": "battle did not finish in %d steps (round %d)" % [MAX_STEPS, engine.round]}
	var winner := str(engine.win_user_id)
	if winner != "player" and winner != "enemy":
		return {"ok": false, "error": "unknown winner '%s'" % winner}
	return {
		"ok": true,
		"winner": winner,
		"rounds": engine.round,
		"timeout": engine.round >= 50,
	}


func _pct(wins: int, games: int) -> String:
	if games <= 0:
		return "n/a"
	return "%.1f%%" % (100.0 * float(wins) / float(games))


func _print_report(report: Dictionary, seeds: int, base_seed: int, deck_mode: String, mirror: bool) -> void:
	print("=== Balance simulation (%s decks) ===" % deck_mode)
	if deck_mode == "fixed":
		print("NOTE: fixed decks are hand-picked examples, not a faction balance estimate.")
	else:
		print("NOTE: each game draws a fresh random mono-faction deck (primary sample).")
	print("seeds per ordered pair: %d, base seed: %d, mirror matches: %s" % [seeds, base_seed, "on" if mirror else "off"])
	var total_games := 0
	for faction in FACTIONS:
		var row: Dictionary = report.overall[faction]
		total_games += int(row.games)
	var cross_games := total_games / 2
	var mirror_games := int(report.mirror.games)
	print("games: %d total (%d cross-faction, %d mirror)" % [cross_games + mirror_games, cross_games, mirror_games])
	print("")
	print("Overall cross-faction results (mirror matches excluded):")
	for faction in FACTIONS:
		var row: Dictionary = report.overall[faction]
		print("  %-8s %3dW-%3dL  %6s  avg rounds %.1f  timeouts %d" % [
			faction, row.wins, row.losses, _pct(row.wins, row.games),
			float(row.rounds) / maxf(1.0, float(row.games)), row.timeouts,
		])
	print("")
	print("Head-to-head wins (both side assignments combined):")
	for pair in report.pairs:
		print("  %-8s vs %-8s  %d-%d  (%d games, avg %.1f rounds, timeouts %d)" % [
			pair.a, pair.b, pair.a_wins, pair.b_wins, pair.games,
			float(pair.rounds) / maxf(1.0, float(pair.games)), pair.timeouts,
		])
	print("")
	print("Side bias (player side = own; enemy acts first in round 1):")
	var cross: Dictionary = report.cross_side
	var own_wins := int(cross.own_wins)
	var own_games := int(cross.games)
	var cross_timeouts := int(cross.timeouts)
	var cross_timeout_own := int(cross.timeout_own_wins)
	var cross_clean_wins := own_wins - cross_timeout_own
	var cross_clean_games := own_games - cross_timeouts
	print("  cross-faction: all games %s (%d/%d); non-timeout %s (%d/%d); timeouts %d" % [
		_pct(own_wins, own_games), own_wins, own_games,
		_pct(cross_clean_wins, cross_clean_games), cross_clean_wins, cross_clean_games, cross_timeouts,
	])
	var m: Dictionary = report.mirror
	var mirror_timeouts := int(m.timeouts)
	var mirror_timeout_own := int(m.timeout_own_wins)
	var mirror_clean_wins := int(m.own_wins) - mirror_timeout_own
	var mirror_clean_games := int(m.games) - mirror_timeouts
	print("  mirror: all games %s (%d/%d); non-timeout %s (%d/%d); timeouts %d; avg rounds %.1f" % [
		_pct(int(m.own_wins), int(m.games)), int(m.own_wins), int(m.games),
		_pct(mirror_clean_wins, mirror_clean_games), mirror_clean_wins, mirror_clean_games,
		mirror_timeouts, float(m.rounds) / maxf(1.0, float(m.games)),
	])
	print("")
	print("Matchup matrix (row wins over column, ordered pairs):")
	var header: Array = []
	for faction in FACTIONS:
		header.append("%8s" % faction)
	print("            " + "  ".join(PackedStringArray(header)))
	for a in FACTIONS:
		var cells: Array = []
		for b in FACTIONS:
			var cell = report.matrix[a].get(b, null)
			if cell == null or int(cell.games) == 0:
				cells.append("%8s" % "-")
			else:
				cells.append("%8s" % ("%d-%d" % [cell.side_wins, int(cell.games) - int(cell.side_wins)]))
		print("%-12s" % a + "  ".join(PackedStringArray(cells)))
	if deck_mode == "fixed":
		print("")
		print("Fixed decks (illustrative only):")
		for faction in FACTIONS:
			var deck: Dictionary = FIXED_DECKS[faction]
			var monster_names: Array = []
			for card_id in deck.monsters:
				monster_names.append(str(cards[str(card_id)].name))
			var item_names: Array = []
			for card_id in deck.items:
				item_names.append(str(cards[str(card_id)].name))
			print("  %-8s monsters: %s" % [faction, ", ".join(monster_names)])
			print("  %-8s items:    %s" % ["", ", ".join(item_names)])
	if not errors.is_empty():
		_report_errors()


func _report_errors() -> void:
	printerr("Simulation errors (%d):" % errors.size())
	for line in errors:
		printerr("  %s" % str(line))
