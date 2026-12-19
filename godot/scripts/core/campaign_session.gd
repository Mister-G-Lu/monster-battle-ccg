extends Node

## Owns the run between scenes. A saved encounter can be replayed after closing the game.
const Model = preload("res://scripts/core/battle_model.gd")
const CAMPAIGN_PATH := "res://data/campaign.json"
const FACTIONS_PATH := "res://data/factions.json"
## Overridable so tests never touch the player's real campaign save.
var save_path := "user://shadow_road.json"
const SUPPORTED_POWERS := ["muster", "plunder", "bloodlust", "overgrowth", "hunger", "flamewave", "warding", "toll"]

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
		if int(saved.get("version", 0)) == 1 and saved.get("deck") is Dictionary:
			run = _upgrade_saved_run(saved)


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


func new_run() -> void:
	run = {
		"version": 1, "seed": randi_range(1, 2147483646), "node": 0,
		"phase": "faction", "faction": "",
		"deck": {"monsters": [], "items": []}, "draft": [], "draft_faction": "",
	}
	battle_active = false
	return_to_route = false
	_save()


func faction_info(faction_id: String) -> Dictionary:
	return faction_by_id.get(faction_id, {})


func choose_faction(faction_id: String) -> void:
	if run.get("phase") != "faction" or not faction_by_id.has(faction_id):
		return
	var info: Dictionary = faction_by_id[faction_id]
	var starter: Dictionary = info.get("starter", {})
	var monsters: Array = []
	var items: Array = []
	for raw_id in starter.get("monsters", []):
		var id := _id(raw_id)
		if cards.has(id) and cards[id].get("pool") == "player" and str(cards[id].get("type", "")) == "monster":
			monsters.append(id)
	for raw_id in starter.get("items", []):
		var id := _id(raw_id)
		if cards.has(id) and cards[id].get("pool") == "player" and str(cards[id].get("type", "")) != "monster":
			items.append(id)
	if monsters.size() != 10 or items.size() != 7:
		return
	run["faction"] = faction_id
	run["deck"] = {"monsters": monsters, "items": items}
	run["opening_hand"] = {"monsters": monsters.slice(0, 2), "items": items.slice(0, 2)}
	run["phase"] = "route"
	_save()


func _faction_index(faction_id: String) -> int:
	for i in range(factions.size()):
		if str(factions[i].get("id", "")) == faction_id:
			return i
	return 0


func _deck_copy_count(card_id: String) -> int:
	var count := 0
	for pile in ["monsters", "items"]:
		for existing in run.get("deck", {}).get(pile, []):
			if str(existing) == card_id:
				count += 1
	return count


func _make_draft_offers(faction_id: String) -> Array:
	var monsters: Array = []
	var items: Array = []
	for raw_id in cards:
		var id := str(raw_id)
		var card: Dictionary = cards[id]
		if card.get("pool") != "player" or not (faction_id in card.get("kind_list", [])):
			continue
		if _deck_copy_count(id) >= 2:
			continue
		if str(card.get("type", "")) == "monster":
			monsters.append(id)
		else:
			items.append(id)
	monsters.sort()
	items.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(run.get("seed", 0)) + int(run.get("node", 0)) * 7919 + _faction_index(faction_id) * 104729
	Model.shuffle_in_place(monsters, rng)
	Model.shuffle_in_place(items, rng)
	var offers: Array = []
	if not monsters.is_empty():
		offers.append(monsters.pop_back())
	if not items.is_empty():
		offers.append(items.pop_back())
	var rest: Array = monsters + items
	Model.shuffle_in_place(rest, rng)
	while offers.size() < 3 and not rest.is_empty():
		offers.append(rest.pop_back())
	Model.shuffle_in_place(offers, rng)
	return offers


func choose_draft_faction(faction_id: String) -> void:
	if run.get("phase") != "draft" or not faction_by_id.has(faction_id):
		return
	run["draft_faction"] = faction_id
	run["draft"] = _make_draft_offers(faction_id)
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


func _id(value: Variant) -> String:
	return str(int(value)) if value is float or value is int else str(value)



func encounter(base: Dictionary) -> Dictionary:
	var node := current_node()
	if node.is_empty():
		return base
	var rng := RandomNumberGenerator.new()
	rng.seed = int(run.seed) + int(run.node) * 1009
	var deck := _enemy_deck(node, rng)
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
	return result


## Equip and armor only make sense on a monster of a matching faction (or any
## monster for neutral "all" items); consume cards are cast by any faction.
static func item_fits_kinds(card: Dictionary, kinds: Array) -> bool:
	if str(card.get("type", "")) not in ["equip", "armor"]:
		return true
	var item_kinds: Array = card.get("kind_list", [])
	if "all" in item_kinds:
		return true
	for kind in kinds:
		if kind in item_kinds:
			return true
	return false


func _enemy_deck(node: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var monsters: Array = []
	var items: Array = []
	var pool: Dictionary = node.get("pool", {})
	for raw_id in node.get("deckIds", []):
		var id := _id(raw_id)
		if cards.has(id):
			if cards[id].get("type") == "monster":
				monsters.append(id)
			else:
				items.append(id)
	if monsters.is_empty():
		var choices: Array = []
		for id in cards:
			var card: Dictionary = cards[id]
			var level := int(card.get("level", 1))
			if card.get("type") != "monster" or level < int(pool.get("lvMin", 1)) or level > int(pool.get("lvMax", 3)):
				continue
			if int(card.get("cost", 0)) > int(pool.get("maxCost", 999)):
				continue
			if int(card.get("score", 0)) > int(pool.get("maxScore", 999999)):
				continue
			for kind in card.get("kind_list", []):
				if kind in pool.get("kinds", []):
					choices.append(id)
					break
		Model.shuffle_in_place(choices, rng)
		if not choices.is_empty():
			for i in range(int(pool.get("size", 9))):
				monsters.append(choices[i % choices.size()])
	# Fixed-deck encounters (deckIds) keep their exact deck, with no random
	# items. Only pool-based skirmishes draw items from their caps.
	if items.is_empty() and not pool.is_empty():
		var choices: Array = []
		for id in cards:
			var card: Dictionary = cards[id]
			if card.get("type") in ["equip", "armor", "consume"] \
				and int(card.get("level", 1)) <= int(pool.get("itemMaxLevel", 999)) \
				and int(card.get("cost", 0)) <= int(pool.get("itemMaxCost", 999)) \
				and item_fits_kinds(card, pool.get("kinds", [])):
				choices.append(id)
		Model.shuffle_in_place(choices, rng)
		for i in range(mini(int(pool.get("itemCount", 6)), choices.size())):
			items.append(choices[i])
	return {"monsters": monsters, "items": items}


func finish_battle(won: bool) -> void:
	battle_active = false
	return_to_route = true
	if not won:
		run["phase"] = "failed"
	else:
		run["node"] = int(run.get("node", 0)) + 1
		run["draft"] = []
		run["draft_faction"] = ""
		if int(run.node) >= nodes().size():
			run["phase"] = "complete"
		else:
			run["phase"] = "draft"
	_save()


## A lost encounter keeps the run at the same node so it can be tried again.
func retry_current() -> void:
	if run.get("phase") != "failed":
		return
	run["phase"] = "route"
	battle_active = false
	return_to_route = false
	_save()


func choose_recruit(id: String) -> void:
	if run.get("phase") != "draft":
		return
	if id.is_empty():
		skip_recruit()
		return
	if id not in run.get("draft", []) or not cards.has(id):
		return
	var pile := "monsters" if cards[id].get("type") == "monster" else "items"
	run.deck[pile].append(id)
	run["draft"] = []
	run["draft_faction"] = ""
	run["phase"] = "route"
	_save()


## Skipping the recruit earns a deck-thinning step instead of a card.
func skip_recruit() -> void:
	if run.get("phase") != "draft":
		return
	run["draft"] = []
	run["draft_faction"] = ""
	run["phase"] = "remove"
	_save()


func remove_card(card_id: String) -> void:
	if run.get("phase") != "remove":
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
	run["phase"] = "route"
	_save()


func cancel_remove() -> void:
	if run.get("phase") != "remove":
		return
	run["phase"] = "route"
	_save()
