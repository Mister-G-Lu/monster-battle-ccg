extends Node

## Owns the run between scenes. A saved encounter can be replayed after closing the game.
const Model = preload("res://scripts/core/battle_model.gd")
const RunLog = preload("res://scripts/core/campaign_run_log.gd")
const CAMPAIGN_PATH := "res://data/campaign.json"
const FACTIONS_PATH := "res://data/factions.json"
## Overridable so tests never touch the player's real campaign save or log.
var save_path := "user://shadow_road.json"
var run_log_path := "user://run_log.json"
var run_log: Dictionary = {}
var _run_log_store: RunLog = RunLog.new()
const SUPPORTED_POWERS := ["muster", "plunder", "bloodlust", "overgrowth", "hunger", "flamewave", "warding", "toll"]
## Neutral gear fills the third draft offer on a fixed cadence: run nodes
## 3, 8, 13 and 18 (after the 3rd, 8th, 13th and 18th victory).
const NEUTRAL_DRAFT_FIRST_NODE := 3
const NEUTRAL_DRAFT_EVERY := 5
const NEUTRAL_DRAFT_SALT := 15485863

## Run limits and seed strides shared by the session, battle scene and sim.
const RUN_VERSION := 1
const MAX_RUN_SEED := 2147483647
const BATTLE_SEED_STRIDE := 1009
const DRAFT_SEED_STRIDE := 7919
const DRAFT_FACTION_STRIDE := 104729
const MAX_CARD_COPIES := 2
const STARTER_MONSTERS := 10
const STARTER_ITEMS := 7
const OPENING_HAND_MONSTERS := 2
const OPENING_HAND_ITEMS := 2
const DEFAULT_POOL_SIZE := 9
const DEFAULT_ITEM_COUNT := 6
const POOL_DEFAULT_LEVEL_MIN := 1
const POOL_DEFAULT_LEVEL_MAX := 3
const MAX_RUN_LOG_ENTRIES := RunLog.MAX_ENTRIES
const BOON_START_CRYSTALS := "start_crystals"
const CAMP_OPTION_REST := "rest"
const CAMP_OPTION_RECRUIT := "recruit"
const CAMP_OPTION_CRYSTAL := "crystal"
const CAMP_OPTIONS := [CAMP_OPTION_REST, CAMP_OPTION_RECRUIT, CAMP_OPTION_CRYSTAL]
const CAMP_REST_REMOVALS := 2

var campaign: Dictionary = {}
var factions: Array = []
var faction_by_id: Dictionary = {}
var cards: Dictionary = {}
var run: Dictionary = {}
var battle_active := false
var return_to_route := false
var save_error := ""


func _ready() -> void:
	campaign = _read(CAMPAIGN_PATH)
	_load_factions()
	for card in _read("res://data/cards.json").get("cards", []):
		cards[str(card.get("id", ""))] = card
	if FileAccess.file_exists(save_path):
		var saved := _read(save_path)
		if int(saved.get("version", 0)) == RUN_VERSION and saved.get("deck") is Dictionary:
			run = _upgrade_saved_run(saved)
	_run_log_store.path = run_log_path
	run_log = _run_log_store.load_log()


func _load_factions() -> void:
	factions = []
	faction_by_id = {}
	for raw in _read(FACTIONS_PATH).get("factions", []):
		if raw is Dictionary and not str(raw.get("id", "")).is_empty():
			var entry: Dictionary = raw
			factions.append(entry)
			faction_by_id[str(entry["id"])] = entry


func _upgrade_saved_run(saved: Dictionary) -> Dictionary:
	var had_draft_faction := saved.has("draft_faction")
	if not saved.has("faction"):
		saved["faction"] = ""
	if not had_draft_faction:
		saved["draft_faction"] = ""
	if str(saved.get("phase", "")) == "opening":
		# Old opening-draft saves restart at the faction choice.
		saved["phase"] = "faction"
		saved["faction"] = ""
		saved["deck"] = {"monsters": [], "items": []}
		saved["draft"] = []
		saved.erase("opening_hand")
		saved.erase("opening_offers")
	elif str(saved.get("phase", "")) == "draft" and not had_draft_faction:
		# Old all-faction drafts are replaced by the faction-led offers.
		saved["draft"] = []
	if not (saved.get("boons") is Dictionary):
		saved["boons"] = _default_boons()
	else:
		var boons: Dictionary = saved.boons
		boons[BOON_START_CRYSTALS] = maxi(0, int(boons.get(BOON_START_CRYSTALS, 0)))
	if not saved.has("draft_source"):
		saved["draft_source"] = ""
	if not saved.has("remove_source"):
		saved["remove_source"] = ""
	if not saved.has("camp_rest_left"):
		saved["camp_rest_left"] = 0
	if not saved.has("camp_removed"):
		saved["camp_removed"] = 0
	return saved


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}


func _save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		save_error = "Could not save the run. Check available disk space and file permissions."
		return
	file.store_string(JSON.stringify(run, "  "))
	save_error = ""


## Each new run deletes the previous run log and starts one bounded log file.
func _reset_run_log() -> void:
	_run_log_store.path = run_log_path
	_run_log_store.reset_log(run_log, run)


## Record one event in the active run log (capped at MAX_RUN_LOG_ENTRIES).
func log_run_event(entry: Dictionary) -> void:
	_run_log_store.path = run_log_path
	_run_log_store.append_event(run_log, entry, run)


func _default_boons() -> Dictionary:
	return {BOON_START_CRYSTALS: 0}


## Starting crystals granted by camp boons, clamped for old/corrupt saves.
func starting_crystal_bonus() -> int:
	var boons = run.get("boons", {})
	return maxi(0, int(boons.get(BOON_START_CRYSTALS, 0))) if boons is Dictionary else 0


func camp_rest_remaining() -> int:
	return maxi(0, int(run.get("camp_rest_left", 0)))


## True once a camp Rest has cut at least one card; leaving then finishes Rest.
func camp_rest_touched() -> bool:
	return remove_source() == "camp" and int(run.get("camp_removed", 0)) > 0


func deck_card_count() -> int:
	var sizes := deck_pile_sizes()
	return int(sizes.get("monsters", 0)) + int(sizes.get("items", 0))


func _reward_node() -> int:
	if run.has("reward_node"):
		return maxi(0, int(run.get("reward_node", 0)))
	return maxi(0, int(run.get("node", 0)) - 1)


func new_run() -> void:
	run = {
		"version": RUN_VERSION, "seed": randi_range(1, MAX_RUN_SEED - 1), "node": 0,
		"phase": "faction", "faction": "",
		"deck": {"monsters": [], "items": []}, "draft": [], "draft_faction": "",
		"draft_source": "", "remove_source": "", "camp_rest_left": 0, "camp_removed": 0,
		"reward_node": 0, "boons": _default_boons(),
	}
	battle_active = false
	return_to_route = false
	_reset_run_log()
	_save()


func phase() -> String:
	return str(run.get("phase", ""))


func has_run() -> bool:
	return not run.is_empty()


func run_seed() -> int:
	return int(run.get("seed", 0))


func node_index() -> int:
	return maxi(0, int(run.get("node", 0)))


func faction_id() -> String:
	return str(run.get("faction", ""))


func draft_faction() -> String:
	return str(run.get("draft_faction", ""))


func draft_source() -> String:
	return str(run.get("draft_source", ""))


func remove_source() -> String:
	return str(run.get("remove_source", ""))


func current_draft_offers() -> Array:
	var offers = run.get("draft", [])
	return offers.duplicate() if offers is Array else []


func deck_pile_sizes() -> Dictionary:
	var deck: Dictionary = run.get("deck", {})
	return {
		"monsters": (deck.get("monsters", []) as Array).size(),
		"items": (deck.get("items", []) as Array).size(),
	}


func deck_card_ids() -> Array:
	var deck: Dictionary = run.get("deck", {})
	return (deck.get("monsters", []) as Array).duplicate() + (deck.get("items", []) as Array).duplicate()


func faction_info(faction_id: String) -> Dictionary:
	return faction_by_id.get(faction_id, {})


func _starter_cards(raw_ids: Array, require_monster: bool) -> Array:
	var result: Array = []
	for raw_id in raw_ids:
		var id := card_id(raw_id)
		if not cards.has(id):
			continue
		var card: Dictionary = cards[id]
		if card.get("pool") != "player":
			continue
		if (str(card.get("type", "")) == Model.TYPE_MONSTER) == require_monster:
			result.append(id)
	return result


func choose_faction(faction_id: String) -> void:
	if phase() != "faction" or not faction_by_id.has(faction_id):
		return
	var info: Dictionary = faction_by_id[faction_id]
	var starter: Dictionary = info.get("starter", {})
	var monsters := _starter_cards(starter.get("monsters", []), true)
	var items := _starter_cards(starter.get("items", []), false)
	if monsters.size() != STARTER_MONSTERS or items.size() != STARTER_ITEMS:
		return
	run["faction"] = faction_id
	_run_log_store.path = run_log_path
	_run_log_store.set_faction(run_log, run, faction_id)
	run["deck"] = {"monsters": monsters, "items": items}
	run["opening_hand"] = {
		"monsters": monsters.slice(0, OPENING_HAND_MONSTERS),
		"items": items.slice(0, OPENING_HAND_ITEMS),
	}
	run["phase"] = "route"
	_save()


func _faction_index(faction_id: String) -> int:
	for i in range(factions.size()):
		if str(factions[i].get("id", "")) == faction_id:
			return i
	return 0


func _deck_copy_count(card_id: String) -> int:
	var count := 0
	var deck: Dictionary = run.get("deck", {})
	for pile in ["monsters", "items"]:
		for existing in deck.get(pile, []):
			if str(existing) == card_id:
				count += 1
	return count


static func neutral_draft_due(node: int) -> bool:
	return node >= NEUTRAL_DRAFT_FIRST_NODE and (node - NEUTRAL_DRAFT_FIRST_NODE) % NEUTRAL_DRAFT_EVERY == 0


func _neutral_draft_items() -> Array:
	var neutral: Array = []
	for raw_id in cards:
		var id := str(raw_id)
		var card: Dictionary = cards[id]
		if card.get("pool") != "player" or not (str(card.get("type", "")) in [Model.TYPE_ARMOR, Model.TYPE_EQUIP]):
			continue
		if not ("all" in card.get("kind_list", [])):
			continue
		if _deck_copy_count(id) >= MAX_CARD_COPIES:
			continue
		neutral.append(id)
	neutral.sort()
	return neutral


## Deterministic three-card offers for one faction preview tab.
func draft_offers_for(faction_id: String) -> Array:
	var monsters: Array = []
	var items: Array = []
	for raw_id in cards:
		var id := str(raw_id)
		var card: Dictionary = cards[id]
		if card.get("pool") != "player" or not (faction_id in card.get("kind_list", [])):
			continue
		if _deck_copy_count(id) >= MAX_CARD_COPIES:
			continue
		if str(card.get("type", "")) == Model.TYPE_MONSTER:
			monsters.append(id)
		else:
			items.append(id)
	monsters.sort()
	items.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = _draft_seed(int(run.get("seed", 0)), int(run.get("node", 0)), _faction_index(faction_id))
	Model.shuffle_in_place(monsters, rng)
	Model.shuffle_in_place(items, rng)
	var offers: Array = []
	if not monsters.is_empty():
		offers.append(monsters.pop_back())
	if not items.is_empty():
		offers.append(items.pop_back())
	var rest: Array = monsters + items
	Model.shuffle_in_place(rest, rng)
	# A shared neutral gear card takes the third slot on cadence nodes. The
	# roll has no faction index, so every faction tab previews the same card;
	# the seed only picks which neutral card appears.
	if offers.size() == 2 and neutral_draft_due(int(run.get("node", 0))):
		var neutral_items := _neutral_draft_items()
		if not neutral_items.is_empty():
			var neutral_rng := RandomNumberGenerator.new()
			neutral_rng.seed = _draft_seed(int(run.get("seed", 0)), int(run.get("node", 0)), 0) + NEUTRAL_DRAFT_SALT
			offers.append(str(neutral_items[neutral_rng.randi_range(0, neutral_items.size() - 1)]))
	while offers.size() < 3 and not rest.is_empty():
		offers.append(rest.pop_back())
	Model.shuffle_in_place(offers, rng)
	return offers


func choose_draft_faction(faction_id: String) -> void:
	if run.get("phase") != "draft" or not faction_by_id.has(faction_id):
		return
	run["draft_faction"] = faction_id
	run["draft"] = draft_offers_for(faction_id)
	_save()


func nodes() -> Array:
	var result: Array = []
	for act in campaign.get("regions", []):
		for node in act.get("nodes", []):
			result.append(node)
	return result


func current_node() -> Dictionary:
	var all := nodes()
	var index := int(run.get("node", 0))
	return all[index] if index >= 0 and index < all.size() else {}


func current_act() -> Dictionary:
	var index := int(run.get("node", 0))
	for act in campaign.get("regions", []):
		var count: int = act.get("nodes", []).size()
		if index < count:
			return act
		index -= count
	return {}


## Normalize JSON numeric/string card ids to the string keys used in cards.
static func card_id(value: Variant) -> String:
	return str(int(value)) if value is float or value is int else str(value)



## Shared campaign battle seed so the session, battle scene and simulator
## always replay the same enemy roster and shuffle for a node.
static func battle_seed(seed_value: int, node_index: int) -> int:
	return seed_value + node_index * BATTLE_SEED_STRIDE


## Shared draft seed base; the neutral gear slot adds NEUTRAL_DRAFT_SALT.
static func _draft_seed(seed_value: int, node_index: int, faction_index: int) -> int:
	return seed_value + node_index * DRAFT_SEED_STRIDE + faction_index * DRAFT_FACTION_STRIDE


func encounter(base: Dictionary) -> Dictionary:
	var node := current_node()
	if node.is_empty():
		return base
	var rng := RandomNumberGenerator.new()
	rng.seed = battle_seed(int(run.seed), int(run.node))
	var deck := enemy_deck_for(node, rng)
	var result := base.duplicate(true)
	result["battle_id"] = str(node.id)
	result["title"] = str(node.name)
	result["enemy_name"] = str(node.get("enemyName", "Enemy"))
	result["player_deck"] = run.deck.duplicate(true)
	if int(run.node) == 0 and run.has("opening_hand"):
		result["opening_hand"] = run.opening_hand.duplicate(true)
	result["enemy_deck"] = {"name": result.enemy_name, "monsters": deck.monsters, "items": deck.items}
	if node.has("openingDeployLimit"):
		result["enemy_opening_deploy_limit"] = int(node.openingDeployLimit)
	var power: Dictionary = node.get("power", {})
	result["enemy_power"] = power.duplicate(true) if str(power.get("id", "")) in SUPPORTED_POWERS else {}
	result["player_crystal_bonus"] = starting_crystal_bonus()
	return result


## Readable enemy roster for the route and draft screens. The roster is the
## exact seeded deck for the current node, so what is shown is what enters play.
func enemy_preview() -> Dictionary:
	var deck: Dictionary = encounter({}).get("enemy_deck", {})
	return {
		"creatures": _deck_name_text(deck.get("monsters", [])),
		"items": _deck_name_text(deck.get("items", [])),
	}


func _deck_name_text(ids: Array) -> String:
	var counts := {}
	for raw_id in ids:
		var id := str(raw_id)
		var card: Dictionary = cards.get(id, {})
		var card_name := str(card.get("name", id))
		counts[card_name] = int(counts.get(card_name, 0)) + 1
	var parts: Array = []
	for card_name in counts:
		var amount := int(counts[card_name])
		parts.append(card_name if amount == 1 else "%s x%d" % [card_name, amount])
	return " · ".join(PackedStringArray(parts))


## Equip and armor only make sense on a monster of a matching faction (or any
## monster for neutral "all" items); consume cards are cast by any faction.
static func item_fits_kinds(card: Dictionary, kinds: Array) -> bool:
	if str(card.get("type", "")) not in [Model.TYPE_EQUIP, Model.TYPE_ARMOR]:
		return true
	var item_kinds: Array = card.get("kind_list", [])
	if "all" in item_kinds:
		return true
	for kind in kinds:
		if kind in item_kinds:
			return true
	return false


## Tokens, boss cards and flags=0 rule-breakers stay out of random pools.
## Authored fixed decks (deckIds) may still use them on purpose.
static func _is_pool_drawable(card: Dictionary) -> bool:
	if bool(card.get("token", false)):
		return false
	return int(card.get("flags", 1)) != 0


static func _pool_item_fits(card: Dictionary, pool: Dictionary) -> bool:
	if str(card.get("type", "")) not in [Model.TYPE_EQUIP, Model.TYPE_ARMOR, Model.TYPE_CONSUME]:
		return false
	if not _is_pool_drawable(card):
		return false
	if pool.has("itemMaxLevel") and int(card.get("level", 1)) > int(pool.itemMaxLevel):
		return false
	if pool.has("itemMaxCost") and int(card.get("cost", 0)) > int(pool.itemMaxCost):
		return false
	return item_fits_kinds(card, pool.get("kinds", []))


static func _pool_monster_fits(card: Dictionary, pool: Dictionary) -> bool:
	if card.get("type") != Model.TYPE_MONSTER or not _is_pool_drawable(card):
		return false
	var level := int(card.get("level", 1))
	if level < int(pool.get("lvMin", POOL_DEFAULT_LEVEL_MIN)) or level > int(pool.get("lvMax", POOL_DEFAULT_LEVEL_MAX)):
		return false
	if pool.has("maxCost") and int(card.get("cost", 0)) > int(pool.maxCost):
		return false
	if pool.has("maxScore") and int(card.get("score", 0)) > int(pool.maxScore):
		return false
	for kind in card.get("kind_list", []):
		if kind in pool.get("kinds", []):
			return true
	return false


## Public helper shared by encounters and encounter-legality tests.
func enemy_deck_for(node: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var monsters: Array = []
	var items: Array = []
	var pool: Dictionary = node.get("pool", {})
	for raw_id in node.get("deckIds", []):
		var id := card_id(raw_id)
		if cards.has(id):
			if cards[id].get("type") == Model.TYPE_MONSTER:
				monsters.append(id)
			else:
				items.append(id)
	if monsters.is_empty():
		var choices: Array = []
		for id in cards:
			if _pool_monster_fits(cards[id], pool):
				choices.append(id)
		Model.shuffle_in_place(choices, rng)
		if not choices.is_empty():
			for i in range(int(pool.get("size", DEFAULT_POOL_SIZE))):
				monsters.append(choices[i % choices.size()])
	# Fixed-deck encounters (deckIds) keep their exact deck, with no random
	# items. Only pool-based skirmishes draw items from their caps.
	if items.is_empty() and not pool.is_empty():
		var choices: Array = []
		for id in cards:
			if _pool_item_fits(cards[id], pool):
				choices.append(id)
		Model.shuffle_in_place(choices, rng)
		for i in range(mini(int(pool.get("itemCount", DEFAULT_ITEM_COUNT)), choices.size())):
			items.append(choices[i])
	return {"monsters": monsters, "items": items}


## True when a victory at node_index opens an inter-act camp.
func camp_after_node(node_index: int) -> bool:
	var offset := 0
	var regions: Array = campaign.get("regions", [])
	for index in range(regions.size()):
		if index > 0 and offset == node_index:
			return true
		var region: Dictionary = regions[index]
		offset += region.get("nodes", []).size()
	return false


## True when the current node starts a later act, where a camp follows the
## victory recruit. Camps do not consume a node.
func camp_due_after_reward() -> bool:
	return camp_after_node(int(run.get("node", 0)))


func _finish_reward() -> void:
	run["draft"] = []
	run["draft_faction"] = ""
	run["draft_source"] = ""
	run["remove_source"] = ""
	run["camp_rest_left"] = 0
	run["phase"] = "camp" if camp_due_after_reward() else "route"
	_save()


## Skip the current reward draft without taking a card.
func decline_reward() -> void:
	if phase() != "draft":
		return
	_finish_reward()


## Reopen the draft for one extra reward pick (balance probes/tests).
func open_bonus_draft() -> bool:
	if phase() not in ["route", "camp"]:
		return false
	run["draft"] = []
	run["draft_faction"] = ""
	run["draft_source"] = ""
	run["phase"] = "draft"
	_save()
	return true


func _apply_boon(boon_id: String, amount: int) -> void:
	if not (run.get("boons") is Dictionary):
		run["boons"] = _default_boons()
	var boons: Dictionary = run.boons
	boons[boon_id] = maxi(0, int(boons.get(boon_id, 0)) + amount)


func _finish_camp(option: String) -> void:
	log_run_event({
		"event": "camp",
		"node": _reward_node(),
		"act": str(current_act().get("id", "")),
		"option": option,
	})
	run["draft"] = []
	run["draft_faction"] = ""
	run["draft_source"] = ""
	run["remove_source"] = ""
	run["camp_rest_left"] = 0
	run["camp_removed"] = 0
	run["phase"] = "route"
	_save()


## Camp choices: rest removes two cards, recruit opens a bonus draft, and the
## crystal boon adds one starting crystal to every later battle.
func choose_camp_option(option: String) -> void:
	if phase() != "camp" or option not in CAMP_OPTIONS:
		return
	match option:
		CAMP_OPTION_REST:
			run["remove_source"] = "camp"
			run["camp_rest_left"] = CAMP_REST_REMOVALS
			run["camp_removed"] = 0
			run["phase"] = "remove"
			_save()
		CAMP_OPTION_RECRUIT:
			run["draft"] = []
			run["draft_faction"] = ""
			run["draft_source"] = "camp"
			run["phase"] = "draft"
			_save()
		CAMP_OPTION_CRYSTAL:
			_apply_boon(BOON_START_CRYSTALS, 1)
			_finish_camp(CAMP_OPTION_CRYSTAL)


func finish_battle(won: bool, rounds: int = 0) -> void:
	battle_active = false
	return_to_route = true
	var node_index := int(run.get("node", 0))
	var node := current_node()
	log_run_event({
		"event": "battle",
		"node": node_index,
		"node_id": str(node.get("id", "")),
		"node_type": str(node.get("type", "")),
		"won": won,
		"rounds": maxi(0, rounds),
	})
	if not won:
		run["phase"] = "failed"
		_save()
		return
	run["node"] = node_index + 1
	run["reward_node"] = node_index
	run["draft"] = []
	run["draft_faction"] = ""
	run["draft_source"] = ""
	if int(run.node) >= nodes().size():
		run["phase"] = "complete"
	else:
		run["phase"] = "draft"
	_save()


## A lost encounter keeps the run at the same node so it can be tried again.
func retry_current() -> void:
	if phase() != "failed":
		return
	run["phase"] = "route"
	battle_active = false
	return_to_route = false
	_save()


func choose_recruit(id: String) -> void:
	if phase() != "draft":
		return
	if id.is_empty():
		skip_recruit()
		return
	if id not in run.get("draft", []) or not cards.has(id):
		return
	var pile := "monsters" if cards[id].get("type") == "monster" else "items"
	run.deck[pile].append(id)
	var source := draft_source()
	if source.is_empty():
		source = "victory"
	log_run_event({
		"event": "recruit",
		"node": _reward_node(),
		"card": id,
		"source": source,
	})
	if source == "camp":
		_finish_camp(CAMP_OPTION_RECRUIT)
		return
	_finish_reward()


## Skipping the victory recruit earns a deck-thinning step; in a camp draft it
## backs out to the camp choices without taking a card.
func skip_recruit() -> void:
	if phase() != "draft":
		return
	if draft_source() == "camp":
		run["draft"] = []
		run["draft_faction"] = ""
		run["draft_source"] = ""
		run["phase"] = "camp"
		_save()
		return
	run["draft"] = []
	run["draft_faction"] = ""
	run["remove_source"] = "victory"
	run["phase"] = "remove"
	_save()


func remove_card(card_id: String) -> void:
	if phase() != "remove":
		return
	var removed := false
	for pile in ["monsters", "items"]:
		var pile_cards: Array = run.get("deck", {}).get(pile, [])
		for i in range(pile_cards.size()):
			if str(pile_cards[i]) == card_id:
				pile_cards.remove_at(i)
				removed = true
				break
		if removed:
			break
	if not removed:
		return
	var source := remove_source()
	if source.is_empty():
		source = "victory"
	log_run_event({
		"event": "remove",
		"node": _reward_node(),
		"card": card_id,
		"source": source,
	})
	if source == "camp":
		run["camp_removed"] = int(run.get("camp_removed", 0)) + 1
		var remaining := maxi(0, int(run.get("camp_rest_left", 0)) - 1)
		run["camp_rest_left"] = remaining
		if remaining > 0 and deck_card_count() > 0:
			_save()
			return
		_finish_camp(CAMP_OPTION_REST)
		return
	_finish_reward()


func cancel_remove() -> void:
	if phase() != "remove":
		return
	if remove_source() == "camp":
		if camp_rest_touched():
			_finish_camp(CAMP_OPTION_REST)
			return
		run["remove_source"] = ""
		run["camp_rest_left"] = 0
		run["camp_removed"] = 0
		run["phase"] = "camp"
		_save()
		return
	_finish_reward()
