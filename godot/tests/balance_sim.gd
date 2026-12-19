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
## `--deck-mode p2w` runs the Mr. Pay to Win two-faction legendary decks against
## the mono field (`--p2w-deck all|all_legendary|legendary_core|war_fortune`,
## `--opponents random|fixed`, `--baseline 0` to skip the mono baseline).
## `--deck-mode crafted` pits the hand-built CRAFTED_DECK against fresh random
## mono-faction decks, with the crafted deck on both sides to cancel side bias.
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
const DECK_LIMIT := 2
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

## Mr. Pay to Win: two-faction showcase decks built from legendary (epic)
## cards. These are hand-built examples, not an optimized list or a claim that
## Balance + War are the top two factions. War + Fortune is the weapon-synergy
## pairing. `all_legendary` uses only epic cards (up to 2 copies, the deck
## limit); `legendary_core` uses every unique epic monster from Balance + War
## plus four strong non-epic monsters.
const P2W_ITEMS := ["33030", "31029", "31030", "23026", "21026", "40013", "40014"]
const P2W_WAR_FORTUNE_ITEMS := ["31029", "31030", "32030", "21026", "22026", "40013", "40014"]
const P2W_DECKS := {
	"all_legendary": {
		"label": "All-legendary Balance + War",
		"factions": ["balance", "war"],
		"all_legendary": true,
		"monsters": [
			"130151", "130151", "130141", "130141", "130091",
			"110111", "110111", "110141", "110141", "110091",
		],
		"items": P2W_ITEMS,
					"notes": "Hand-built Balance + War showcase deck, not optimized. Uses up to 2 copies per card (deck limit 2) because each faction has only 3 legendary monsters. Balance magic monsters cannot use weapon attack, so only Rock Monster uses Balance Molten Crossbow's attack.",
	},
	"legendary_core": {
		"label": "Unique legendary core + strong fillers (Balance + War)",
		"factions": ["balance", "war"],
		"all_legendary": false,
		"monsters": [
			"130151", "130141", "130091", "110111", "110141", "110091",
			"130011", "130031", "110011", "110051",
		],
		"items": P2W_ITEMS,
		"notes": "One copy of every unique legendary monster from Balance + War, plus four strong non-epic Balance/War monsters. Hand-built, not optimized.",
	},
	"war_fortune": {
		"label": "All-legendary War + Fortune weapons",
		"factions": ["war", "fortune"],
		"all_legendary": true,
		"monsters": [
			"110111", "110111", "110141", "110141", "110091",
			"120151", "120151", "120141", "120141", "120091",
		],
		"items": P2W_WAR_FORTUNE_ITEMS,
		"notes": "All-legendary War + Fortune weapon deck: low-attack legendary monsters carry the legendary weapons. Uses up to 2 copies per card (deck limit 2). Hand-built, not optimized.",
	},
}

## Hand-built deck: two copies each of five chosen Balance magic monsters and
## the chosen magic gear. The 2-copy limit and chosen cards are the deckbuilding
## edge over a random deck; every card is an ordinary player-pool card at its
## normal cost.
const CRAFTED_DECK := {
	"label": "Hand-built Balance magic core",
	"faction": "balance",
	"monsters": [
		"130061", "130061", "130191", "130191", "130111", "130111",
		"130011", "130011", "130021", "130021",
	],
	"items": [
		"33025", "33025", "33012",
		"23026", "23026",
		"40003", "40012",
	],
	"notes": "Hand-picked Balance magic core: two copies each of the best magic body (Frosty), magic + antimagic (Fishmon), reflect body (Murble), and cost-3 magic bodies (Sharp Flake, Ghostshield). Staff Of Flight x2 and Ebony Staff add magic and defenses to those bodies (one item per monster); Armor Of Darkness is the durable armor pick; Dragon'S Tear ramps crystals. Every card is a normal player-pool card at its normal cost.",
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
	if deck_mode == "crafted":
		_validate_custom_decks()
		if not errors.is_empty():
			_report_errors()
			quit(1)
			return
		var crafted_report := _run_crafted(seeds, base_seed)
		_print_crafted_report(crafted_report, seeds, base_seed)
		quit(0 if errors.is_empty() else 1)
		return
	if deck_mode == "p2w":
		var p2w_key := str(args.get("p2w-deck", "all"))
		var opponents := str(args.get("opponents", "random"))
		if p2w_key != "all" and not P2W_DECKS.has(p2w_key):
			printerr("Unknown --p2w-deck '%s' (use all, all_legendary, legendary_core, or war_fortune)" % p2w_key)
			quit(2)
			return
		if opponents != "random" and opponents != "fixed":
			printerr("Unknown --opponents '%s' (use random or fixed)" % opponents)
			quit(2)
			return
		_validate_fixed_decks()
		_validate_custom_decks()
		if not errors.is_empty():
			_report_errors()
			quit(1)
			return
		var baseline_report: Dictionary = {}
		if str(args.get("baseline", "1")) != "0":
			baseline_report = _run(seeds, base_seed, opponents, false)
		var p2w_report := _run_p2w(seeds, base_seed, p2w_key, opponents)
		_print_p2w_report(p2w_report, seeds, base_seed, baseline_report)
		quit(0 if errors.is_empty() else 1)
		return
	if deck_mode != "fixed" and deck_mode != "random":
		printerr("Unknown --deck-mode '%s' (use fixed, random, p2w, or crafted)" % deck_mode)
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
		_validate_deck(FIXED_DECKS[faction], faction, [faction], false)


func _validate_crafted_deck() -> void:
	var faction := str(CRAFTED_DECK.get("faction", ""))
	if not FACTIONS.has(faction):
		errors.append("crafted deck has unknown faction %s" % faction)
		return
	_validate_deck(CRAFTED_DECK, "crafted", [faction], false)


func _validate_custom_decks() -> void:
	_validate_crafted_deck()
	_validate_p2w_decks()


func _validate_p2w_decks() -> void:
	for key in P2W_DECKS:
		var deck: Dictionary = P2W_DECKS[key]
		var factions: Array = deck.get("factions", [])
		if factions.size() != 2:
			errors.append("p2w %s must have exactly two factions" % key)
		for faction in factions:
			if not FACTIONS.has(str(faction)):
				errors.append("p2w %s has unknown faction %s" % [key, str(faction)])
		_validate_deck(deck, "p2w %s" % key, factions, bool(deck.get("all_legendary", false)))


func _validate_deck(deck: Dictionary, label: String, factions: Array, all_legendary: bool) -> void:
	var monsters: Array = deck.get("monsters", [])
	var items: Array = deck.get("items", [])
	if monsters.size() != DECK_MONSTERS:
		errors.append("%s has %d monsters, expected %d" % [label, monsters.size(), DECK_MONSTERS])
	if items.size() != DECK_ITEMS:
		errors.append("%s has %d items, expected %d" % [label, items.size(), DECK_ITEMS])
	var counts := {}
	for card_id in monsters + items:
		var id := str(card_id)
		counts[id] = int(counts.get(id, 0)) + 1
		if int(counts[id]) > DECK_LIMIT:
			errors.append("%s has more than %d copies of %s" % [label, DECK_LIMIT, id])
		var card: Dictionary = cards.get(id, {})
		if card.is_empty():
			errors.append("%s unknown card %s" % [label, id])
			continue
		if str(card.get("pool", "")) != "player":
			errors.append("%s card %s is not in the player pool" % [label, id])
		if all_legendary and str(card.get("quality", "")) != "epic":
			errors.append("%s card %s is not legendary" % [label, id])
	for card_id in monsters:
		var id := str(card_id)
		var card: Dictionary = cards.get(id, {})
		if card.is_empty():
			continue
		if str(card.get("type", "")) != "monster":
			errors.append("%s card %s is not a monster" % [label, id])
		var in_faction := false
		for faction in factions:
			if _has_kind(card, str(faction)):
				in_faction = true
		if not in_faction:
			errors.append("%s monster %s is outside its factions" % [label, id])
	for card_id in items:
		var id := str(card_id)
		var card: Dictionary = cards.get(id, {})
		if card.is_empty():
			continue
		var card_type := str(card.get("type", ""))
		if card_type == "monster":
			errors.append("%s card %s is not an item" % [label, id])
		elif card_type != "consume":
			var attachable := false
			for faction in factions:
				if _has_kind(card, str(faction)):
					attachable = true
			if not attachable:
				errors.append("%s item %s does not attach to its factions" % [label, id])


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


func _fresh_custom_stats() -> Dictionary:
	return {
		"games": 0, "wins": 0, "rounds": 0, "timeouts": 0, "timeout_wins": 0,
		"own_games": 0, "own_wins": 0, "enemy_games": 0, "enemy_wins": 0,
	}


func _record_custom_game(
	stats: Dictionary, custom_won: bool, side: int, rounds: int, timed_out: bool
) -> void:
	stats.games += 1
	stats.rounds += rounds
	if timed_out:
		stats.timeouts += 1
		if custom_won:
			stats.timeout_wins += 1
	if side == 0:
		stats.own_games += 1
		if custom_won:
			stats.own_wins += 1
	else:
		stats.enemy_games += 1
		if custom_won:
			stats.enemy_wins += 1
	if custom_won:
		stats.wins += 1


func _run_p2w(seeds: int, base_seed: int, p2w_key: String, opponents: String) -> Dictionary:
	var keys: Array = P2W_DECKS.keys() if p2w_key == "all" else [p2w_key]
	var reports: Array = []
	var game_index := 0
	for key in keys:
		var deck: Dictionary = P2W_DECKS[key].duplicate(true)
		var deck_index := P2W_DECKS.keys().find(key)
		var rows: Array = []
		var total := _fresh_custom_stats()
		for f_index in range(FACTIONS.size()):
			var faction: String = FACTIONS[f_index]
			var row := _fresh_custom_stats()
			row["faction"] = faction
			for side in range(2):
				for s in range(seeds):
					var game_seed := base_seed + 50000 + deck_index * 10007 + f_index * 1009 + side * 503 + s * 37
					var mono_deck: Dictionary = _deck_for(faction, opponents, game_seed, game_index)
					game_index += 1
					var result: Dictionary
					var p2w_won := false
					if side == 0:
						result = _play_game("p2w", deck, faction, mono_deck, game_seed)
						p2w_won = bool(result.ok) and str(result.winner) == "player"
					else:
						result = _play_game(faction, mono_deck, "p2w", deck, game_seed)
						p2w_won = bool(result.ok) and str(result.winner) == "enemy"
					if not bool(result.ok):
						errors.append("P2W %s vs %s seed %d: %s" % [key, faction, game_seed, str(result.error)])
						continue
					var rounds := int(result.rounds)
					var timed_out := bool(result.timeout)
					for stats in [row, total]:
						_record_custom_game(stats, p2w_won, side, rounds, timed_out)
				rows.append(row)
		reports.append({"key": key, "deck": deck, "rows": rows, "total": total})
	return {"reports": reports, "opponents": opponents}


func _run_crafted(seeds: int, base_seed: int) -> Dictionary:
	var deck: Dictionary = CRAFTED_DECK.duplicate(true)
	var deck_faction := str(CRAFTED_DECK.faction)
	var rows: Array = []
	var total := _fresh_custom_stats()
	var game_index := 0
	for f_index in range(FACTIONS.size()):
		var faction: String = FACTIONS[f_index]
		var row := _fresh_custom_stats()
		row["faction"] = faction
		for side in range(2):
			for s in range(seeds):
				var game_seed := base_seed + 90000 + f_index * 1009 + side * 503 + s * 37
				var random_deck: Dictionary = _random_deck(faction, game_seed, game_index)
				game_index += 1
				var result: Dictionary
				var crafted_won := false
				if side == 0:
					result = _play_game(deck_faction, deck, faction, random_deck, game_seed)
					crafted_won = bool(result.ok) and str(result.winner) == "player"
				else:
					result = _play_game(faction, random_deck, deck_faction, deck, game_seed)
					crafted_won = bool(result.ok) and str(result.winner) == "enemy"
				if not bool(result.ok):
					errors.append("Crafted vs %s seed %d: %s" % [faction, game_seed, str(result.error)])
					continue
				var rounds := int(result.rounds)
				var timed_out := bool(result.timeout)
				for stats in [row, total]:
					_record_custom_game(stats, crafted_won, side, rounds, timed_out)
		rows.append(row)
	var same_row: Dictionary = {}
	for row in rows:
		if str(row.faction) == deck_faction:
			same_row = row
			break
	var same_games := int(same_row.get("games", 0))
	var same_wins := int(same_row.get("wins", 0))
	if same_games <= 0 or same_wins * 2 <= same_games:
		errors.append("crafted deck did not beat same-faction random decks (%dW-%dL)" % [
			same_wins, same_games - same_wins,
		])
	return {"deck": deck, "deck_faction": deck_faction, "rows": rows, "total": total, "same": same_row}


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


func _deck_names(ids: Array) -> String:
	var counts := {}
	var order: Array = []
	for card_id in ids:
		var id := str(card_id)
		if not counts.has(id):
			order.append(id)
		counts[id] = int(counts.get(id, 0)) + 1
	var parts: Array = []
	for id in order:
		var count := int(counts[id])
		var label := "%s (%s)" % [str(cards[id].name), id]
		parts.append(("%dx %s" % [count, label]) if count > 1 else label)
	return ", ".join(PackedStringArray(parts))


func _print_crafted_report(report: Dictionary, seeds: int, base_seed: int) -> void:
	var deck: Dictionary = report.deck
	var total: Dictionary = report.total
	var same: Dictionary = report.same
	print("=== Crafted deck vs random decks ===")
	print("Crafted deck: %s" % str(deck.label))
	print("  faction: %s" % str(report.deck_faction))
	print("  notes: %s" % str(deck.notes))
	print("  monsters: %s" % _deck_names(deck.monsters))
	print("  items:    %s" % _deck_names(deck.items))
	print("Opponents: fresh random mono-faction decks (10 random monsters, 3 random equips, 2 random armors, 2 neutral consumes), both side assignments.")
	print("seeds per side pairing: %d; base seed: %d" % [seeds, base_seed])
	print("")
	print("Same-faction random (%s): %dW-%dL %s (avg rounds %.1f, timeouts %d)" % [
		str(report.deck_faction), same.wins, int(same.games) - int(same.wins),
		_pct(same.wins, same.games), float(same.rounds) / maxf(1.0, float(same.games)),
		same.timeouts,
	])
	var same_clean_wins := int(same.wins) - int(same.timeout_wins)
	var same_clean_games := int(same.games) - int(same.timeouts)
	print("  non-timeout: %dW-%dL %s" % [
		same_clean_wins, same_clean_games - same_clean_wins,
		_pct(same_clean_wins, same_clean_games),
	])
	print("Overall vs all random mono-factions: %dW-%dL %s (avg rounds %.1f, timeouts %d)" % [
		total.wins, int(total.games) - int(total.wins), _pct(total.wins, total.games),
		float(total.rounds) / maxf(1.0, float(total.games)), total.timeouts,
	])
	var clean_wins := int(total.wins) - int(total.timeout_wins)
	var clean_games := int(total.games) - int(total.timeouts)
	print("  non-timeout: %dW-%dL %s" % [clean_wins, clean_games - clean_wins, _pct(clean_wins, clean_games)])
	print("  as player side: %s (%d/%d); as enemy side: %s (%d/%d)" % [
		_pct(total.own_wins, total.own_games), total.own_wins, total.own_games,
		_pct(total.enemy_wins, total.enemy_games), total.enemy_wins, total.enemy_games,
	])
	print("  vs each random mono-faction:")
	for row in report.rows:
		var tag := " (same faction)" if str(row.faction) == str(report.deck_faction) else ""
		print("    %-8s %3dW-%3dL %6s%s (avg rounds %.1f, timeouts %d)" % [
			row.faction, row.wins, int(row.games) - int(row.wins), _pct(row.wins, row.games),
			tag, float(row.rounds) / maxf(1.0, float(row.games)), row.timeouts,
		])
	if not errors.is_empty():
		_report_errors()
	else:
		print("Check: crafted deck beats same-faction random decks (winrate > 50%): PASS")


func _print_p2w_report(report: Dictionary, seeds: int, base_seed: int, baseline: Dictionary) -> void:
	print("=== Mr. Pay to Win vibe check ===")
	print("opponents: %s mono-faction decks; seeds per side pairing: %d; base seed: %d" % [
		str(report.opponents), seeds, base_seed,
	])
	if not baseline.is_empty():
		print("")
		print("Mono-field baseline (%s decks, same seeds, cross-faction only):" % str(report.opponents))
		for faction in FACTIONS:
			var base_row: Dictionary = baseline.overall[faction]
			print("  %-8s %3dW-%3dL %6s" % [
				faction, base_row.wins, base_row.losses, _pct(base_row.wins, base_row.games),
			])
	for entry in report.reports:
		var deck: Dictionary = entry.deck
		var total: Dictionary = entry.total
		print("")
		print("Deck: %s (%s)" % [entry.key, deck.label])
		print("  factions: %s; all cards legendary: %s" % [
			", ".join(PackedStringArray(deck.factions)), "yes" if bool(deck.all_legendary) else "no",
		])
		print("  notes: %s" % str(deck.notes))
		print("  monsters: %s" % _deck_names(deck.monsters))
		print("  items:    %s" % _deck_names(deck.items))
		var clean_wins := int(total.wins) - int(total.timeout_wins)
		var clean_games := int(total.games) - int(total.timeouts)
		print("  overall: %dW-%dL %s (avg rounds %.1f, timeouts %d, P2W won %d of them)" % [
			total.wins, int(total.games) - int(total.wins), _pct(total.wins, total.games),
			float(total.rounds) / maxf(1.0, float(total.games)), total.timeouts, total.timeout_wins,
		])
		print("  non-timeout: %dW-%dL %s" % [
			clean_wins, clean_games - clean_wins, _pct(clean_wins, clean_games),
		])
		print("  as player side: %s (%d/%d); as enemy side: %s (%d/%d)" % [
			_pct(total.own_wins, total.own_games), total.own_wins, total.own_games,
			_pct(total.enemy_wins, total.enemy_games), total.enemy_wins, total.enemy_games,
		])
		print("  vs each mono faction:")
		for row in entry.rows:
			print("    %-8s %3dW-%3dL %6s (avg rounds %.1f, timeouts %d, won %d)" % [
				row.faction, row.wins, int(row.games) - int(row.wins), _pct(row.wins, row.games),
				float(row.rounds) / maxf(1.0, float(row.games)), row.timeouts, row.timeout_wins,
			])
	if not errors.is_empty():
		_report_errors()


func _report_errors() -> void:
	printerr("Simulation errors (%d):" % errors.size())
	for line in errors:
		printerr("  %s" % str(line))
