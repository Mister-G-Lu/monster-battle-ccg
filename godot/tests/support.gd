extends RefCounted

const ContentLoader = preload("res://scripts/core/content_loader.gd")
const Main = preload("res://scripts/main.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const FACTIONS := ["war", "fortune", "balance", "nature", "chaos"]
const NEUTRAL_CONSUMES := ["40003", "40012"]  # Potion, Dragon'S Tear


static func load_fixture() -> Dictionary:
	return ContentLoader.load_game_content(
		"res://data/cards.json",
		"res://data/battle_setup.json"
	)


## Load test content for the headless sims; prints the error and returns {} on failure.
static func load_sim_content() -> Dictionary:
	var loaded := load_fixture()
	if not bool(loaded.get("ok", false)):
		printerr("Content load failed: %s" % str(loaded.get("error", "unknown")))
		return {}
	return loaded


## Build a minimal card definition for engine and presenter tests.
static func card_def(
	id: String,
	display_name: String,
	card_type: String,
	cost: int,
	hp: int,
	powers: Array,
	kind: int = 64
) -> Dictionary:
	var power_list: Array = []
	for power in powers:
		power_list.append(
			{
				"name": str(power.get("name", "")),
				"value": int(power.get("value", 0)),
				"target_type": str(power.get("target_type", "")),
				"type": "passive",
			}
		)
	return {
		"id": id,
		"name": display_name,
		"type": card_type,
		"quality": "normal",
		"kind": kind,
		"kind_list": [],
		"level": 1,
		"cost": cost,
		"hp": hp,
		"score": 10,
		"art_key": id,
		"tint": "#75839a",
		"description": display_name,
		"power_list": power_list,
	}


## Read a `--key value` option from the user command line, or fallback.
static func arg(key: String, fallback: String) -> String:
	var raw: Array = OS.get_cmdline_user_args()
	for i in range(raw.size() - 1):
		if str(raw[i]) == "--" + key:
			return str(raw[i + 1])
	return fallback


## Parse `--key value` and bare `--flag` pairs from raw user args.
static func parse_args(raw: Array) -> Dictionary:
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


## Play one headless AI-vs-AI battle to the end. Both sides use the engine AI.
## Returns {ok, winner, rounds, timeout} or {ok: false, error}.
static func auto_battle(
	cards: Dictionary, setup: Dictionary, seed_value: int, max_steps: int = 80
) -> Dictionary:
	var engine = start_battle(cards, setup, seed_value)
	var steps := 0
	while not engine.is_over and steps < max_steps:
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
		return {"ok": false, "error": "battle did not finish in %d steps (round %d)" % [max_steps, engine.round]}
	var winner := str(engine.win_user_id)
	if winner != "player" and winner != "enemy":
		return {"ok": false, "error": "unknown winner '%s'" % winner}
	return {
		"ok": true,
		"winner": winner,
		"rounds": engine.round,
		"timeout": engine.round >= int(setup.get("max_rounds", 50)),
	}


## Start a probe battle and consume the opening command batch.
static func start_battle(cards: Dictionary, setup: Dictionary, seed_value: int):
	var engine = BattleEngine.new(cards, setup, seed_value)
	engine.start()
	engine.take_commands()
	return engine


static func has_kind(card: Dictionary, faction: String) -> bool:
	for kind in card.get("kind_list", []):
		if str(kind) == faction:
			return true
	return false


## Group player-pool card ids by faction and card type for the probes.
static func build_pools(cards: Dictionary) -> Dictionary:
	var pools: Dictionary = {}
	for faction in FACTIONS:
		pools[faction] = {"monsters": [], "equips": [], "armors": []}
	for card in cards.values():
		if str(card.get("pool", "")) != "player":
			continue
		var card_type := str(card.get("type", ""))
		for faction in FACTIONS:
			if not has_kind(card, faction):
				continue
			match card_type:
				"monster":
					pools[faction].monsters.append(str(card.id))
				"equip":
					pools[faction].equips.append(str(card.id))
				"armor":
					pools[faction].armors.append(str(card.id))
	return pools


static func take_random(source: Array, count: int, rng: RandomNumberGenerator, out: Array) -> void:
	var copy := source.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	for i in range(mini(count, copy.size())):
		out.append(copy[i])


## Deterministic random mono-faction deck for the balance probes.
static func random_deck(
	pools: Dictionary, faction: String, seed_value: int, salt: int, monster_count: int = 10
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + salt * 131 + FACTIONS.find(faction) * 17 + 1
	var pool: Dictionary = pools[faction]
	var monsters: Array = []
	var items: Array = []
	take_random(pool.monsters, monster_count, rng, monsters)
	take_random(pool.equips, 3, rng, items)
	take_random(pool.armors, 2, rng, items)
	items.append_array(NEUTRAL_CONSUMES)
	return {"monsters": monsters, "items": items}


static func delete_user_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Start a seeded training battle for headless UI tests.
static func open_training_battle(owner: Node) -> Node:
	seed(12345)
	CampaignSession.battle_active = false
	var main = Main.new()
	owner.add_child(main)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	return main


## Stop queued playback so a test can force a result state.
static func pause_battle_playback(main) -> void:
	if main.presenter._banner_tween != null and main.presenter._banner_tween.is_valid():
		main.presenter._banner_tween.kill()
	main.presenter._queue.clear()
	main.presenter._playing = false
	main.presenter.busy = false
