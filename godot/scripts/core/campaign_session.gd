extends Node

## Owns the run between scenes. A saved encounter can be replayed after closing the game.
const CAMPAIGN_PATH := "res://data/campaign.json"
## Overridable so tests never touch the player's real campaign save.
var save_path := "user://shadow_road.json"
const SUPPORTED_POWERS := ["muster", "plunder", "bloodlust", "overgrowth", "hunger", "flamewave", "warding"]
const OPENING_MONSTERS := 2
const OPENING_ITEMS := 2

var campaign: Dictionary = {}
var cards: Dictionary = {}
var run: Dictionary = {}
var battle_active := false
var return_to_route := false
var save_error := ""


func _ready() -> void:
	campaign = _read(CAMPAIGN_PATH)
	for path in ["res://data/cards_player.json", "res://data/cards_enemy.json"]:
		for card in _read(path).get("cards", []):
			cards[str(card.get("id", ""))] = card
	if FileAccess.file_exists(save_path):
		var saved := _read(save_path)
		if int(saved.get("version", 0)) == 1 and saved.get("deck") is Dictionary:
			run = saved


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


func new_run(starter: Dictionary) -> void:
	var deck := starter.duplicate(true)
	deck["monsters"] = deck.get("monsters", []).slice(OPENING_MONSTERS)
	deck["items"] = deck.get("items", []).slice(OPENING_ITEMS)
	run = {"version": 1, "seed": randi_range(1, 2147483646), "node": 0,
		"phase": "opening", "deck": deck, "draft": [], "opening_hand": {"monsters": [], "items": []},
		"opening_offers": []}
	battle_active = false
	return_to_route = false
	_make_opening_offers()
	_save()


func opening_step() -> int:
	var hand: Dictionary = run.get("opening_hand", {})
	return hand.get("monsters", []).size() + hand.get("items", []).size()


func _make_opening_offers() -> void:
	var step := opening_step()
	if step >= OPENING_MONSTERS + OPENING_ITEMS:
		run.opening_offers = []
		return
	var monsters := step < OPENING_MONSTERS
	var excluded: Array = run.deck.monsters + run.deck.items
	var choices: Array = []
	for id in cards:
		var card: Dictionary = cards[id]
		if card.get("pool") != "player" or id in excluded:
			continue
		var type := str(card.get("type", ""))
		if monsters:
			if type == "monster" and int(card.get("cost", 0)) <= 3:
				choices.append(id)
		elif type in ["equip", "armor", "consume"] and int(card.get("cost", 0)) <= 3:
			if _opening_item_usable(card):
				choices.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(run.seed) + step * 3571
	_shuffle(choices, rng)
	# Offer an affordable first-turn creature when one is available.
	if step == 0:
		for i in range(choices.size()):
			if int(cards[choices[i]].get("cost", 0)) <= 1:
				var first = choices[i]
				choices[i] = choices[0]
				choices[0] = first
				break
	run.opening_offers = choices.slice(0, 3)


func _opening_item_usable(card: Dictionary) -> bool:
	if card.get("type") == "consume":
		for power in card.get("power_list", []):
			if power.get("target_type") in ["own", "enemy", "all"]:
				return true
		return false
	var kind := int(card.get("kind", 0))
	if (kind & 64) != 0:
		return true
	for id in run.opening_hand.monsters:
		if (int(cards[id].get("kind", 0)) & kind) == kind:
			return true
	return false


func choose_opening(id: String) -> void:
	if run.get("phase") != "opening" or id not in run.get("opening_offers", []) or not cards.has(id):
		return
	var pile := "monsters" if opening_step() < OPENING_MONSTERS else "items"
	run.deck[pile].append(id)
	run.opening_hand[pile].append(id)
	if opening_step() >= OPENING_MONSTERS + OPENING_ITEMS:
		run.phase = "route"
	_make_opening_offers()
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


func _shuffle(values: Array, rng: RandomNumberGenerator) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = values[i]
		values[i] = values[j]
		values[j] = tmp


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
	result["enemy_power"] = power if str(power.get("id", "")) in SUPPORTED_POWERS else {}
	return result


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
			for kind in card.get("kind_list", []):
				if kind in pool.get("kinds", []):
					choices.append(id)
					break
		_shuffle(choices, rng)
		if not choices.is_empty():
			for i in range(int(pool.get("size", 9))):
				monsters.append(choices[i % choices.size()])
	if items.is_empty():
		var choices: Array = []
		for id in cards:
			var card: Dictionary = cards[id]
			if card.get("type") in ["equip", "armor", "consume"] \
				and int(card.get("level", 1)) <= int(pool.get("itemMaxLevel", 999)) \
				and int(card.get("cost", 0)) <= int(pool.get("itemMaxCost", 999)):
				choices.append(id)
		_shuffle(choices, rng)
		for i in range(mini(int(pool.get("itemCount", 6)), choices.size())):
			items.append(choices[i])
	return {"monsters": monsters, "items": items}


func finish_battle(won: bool) -> void:
	battle_active = false
	return_to_route = true
	if not won:
		run.phase = "failed"
	else:
		run.node = int(run.node) + 1
		if int(run.node) >= nodes().size():
			run.phase = "complete"
		else:
			run.phase = "draft"
			var choices: Array = []
			for id in cards:
				if cards[id].get("pool") == "player":
					choices.append(id)
			var rng := RandomNumberGenerator.new()
			rng.seed = int(run.seed) + int(run.node) * 7919
			_shuffle(choices, rng)
			run.draft = choices.slice(0, 3)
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
	if not id.is_empty():
		if id not in run.get("draft", []) or not cards.has(id):
			return
		var pile := "monsters" if cards[id].get("type") == "monster" else "items"
		run.deck[pile].append(id)
	run.draft = []
	run.phase = "route"
	_save()
