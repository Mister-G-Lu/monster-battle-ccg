extends RefCounted

## Seeded campaign encounter and enemy-scout construction. CampaignSession
## creates this collaborator per call and never caches it, so its strong
## session reference stays acyclic (same pattern as the BattleEngine helpers).
## Use CampaignSession as the public facade.

const Model = preload("res://scripts/core/battle_model.gd")

const SUPPORTED_POWERS := ["muster", "plunder", "bloodlust", "overgrowth", "flamewave", "warding"]
const HYDRA_CARD_ID := "990001"
const HYDRA_MAX_HP := 100
const ROUND_SHIFT_POWERS := ["muster", "plunder", "bloodlust", "overgrowth", "flamewave"]
const POWER_SHIFT_LABELS := {
	"muster": "Muster", "plunder": "Plunder", "bloodlust": "Bloodlust",
	"flamewave": "Flame Wave",
}
const DEFAULT_POOL_SIZE := 9
const DEFAULT_ITEM_COUNT := 6
const POOL_DEFAULT_LEVEL_MIN := 1
const POOL_DEFAULT_LEVEL_MAX := 3

var session = null


func _init(session_ref) -> void:
	session = session_ref


## True when a tier's power_shift moves this power's first trigger.
static func supports_round_shift(power_id: String) -> bool:
	return power_id in ROUND_SHIFT_POWERS


## Route-screen sentence for an active shift; empty for passive/unsupported powers.
static func power_shift_note(power_id: String, shift: int, tier: int) -> String:
	if shift <= 0 or not supports_round_shift(power_id):
		return ""
	var rounds := "%d round%s" % [shift, "" if shift == 1 else "s"]
	if power_id == "overgrowth":
		return "Tier %d: Overgrowth reaches two Saplings %s earlier." % [tier, rounds]
	return "Tier %d: %s starts %s earlier." % [tier, str(POWER_SHIFT_LABELS.get(power_id, "This power")), rounds]


## Pick one authored boss choice for this node and run. The choice is seeded
## only by the run seed and node index, so route previews, battles and retries
## all see the same elite variant and deck.
func resolve_node(node: Dictionary) -> Dictionary:
	var choices = node.get("bossChoices", [])
	if not (choices is Array) or choices.is_empty():
		return node
	var rng := RandomNumberGenerator.new()
	rng.seed = session.battle_seed(session.run_seed(), session.node_index())
	var choice = choices[rng.randi_range(0, choices.size() - 1)]
	if not (choice is Dictionary):
		return node
	var resolved: Dictionary = node.duplicate(true)
	resolved.erase("bossChoices")
	for key in choice:
		var value = choice[key]
		resolved[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	return resolved


## Build the active node's battle setup: seeded enemy deck, node metadata,
## copied player deck/opening hand, supported power and crystal bonus.
func build_encounter(base: Dictionary) -> Dictionary:
	var node: Dictionary = session.current_node()
	if node.is_empty():
		return base
	var rng := RandomNumberGenerator.new()
	rng.seed = session.battle_seed(int(session.run.seed), int(session.run.node))
	var deck := enemy_deck_for(node, rng)
	var result := base.duplicate(true)
	result["battle_id"] = str(node.id)
	result["title"] = str(node.name)
	result["enemy_name"] = str(node.get("enemyName", "Enemy"))
	result["player_deck"] = session.run.deck.duplicate(true)
	if int(session.run.node) == 0 and session.run.has("opening_hand"):
		result["opening_hand"] = session.run.opening_hand.duplicate(true)
	result["enemy_deck"] = {"name": result.enemy_name, "monsters": deck.monsters, "items": deck.items}
	if node.has("openingDeployLimit"):
		result["enemy_opening_deploy_limit"] = int(node.openingDeployLimit)
	var modifiers: Dictionary = session.tier_modifiers()
	var node_type := str(node.get("type", ""))
	var hp_bonus := 0
	if node_type == "elite":
		hp_bonus = int(modifiers.get("elite_hp", 0))
	elif node_type == "boss":
		hp_bonus = int(modifiers.get("boss_hp", 0))
	elif node_type == "skirmish":
		hp_bonus = int(modifiers.get("skirmish_hp", 0))
	result["enemy_hp_bonus"] = maxi(0, hp_bonus)
	var power: Dictionary = node.get("power", {})
	result["enemy_power"] = {}
	if str(power.get("id", "")) in SUPPORTED_POWERS:
		var active_power: Dictionary = power.duplicate(true)
		var round_shift := maxi(0, int(modifiers.get("power_shift", 0)))
		if round_shift > 0 and supports_round_shift(str(active_power.get("id", ""))):
			active_power["round_shift"] = round_shift
		result["enemy_power"] = active_power
	result["player_crystal_bonus"] = session.starting_crystal_bonus()
	result["player_crystal_penalty"] = session.starting_crystal_penalty()
	result["player_upgrades"] = session.card_upgrades_for_battle()
	return result


## Post-game Chromatic Hydra setup: only the boss in the enemy deck (the
## engine deploys it on the front slot), the player's completed-run deck and
## the persisted HP passed as the encounter's opening HP.
func build_hydra_encounter(base: Dictionary) -> Dictionary:
	if not session.hydra_available():
		return base
	var result := base.duplicate(true)
	result["battle_id"] = "hydra"
	result["title"] = "The Chromatic Hydra"
	result["enemy_name"] = "Chromatic Hydra"
	result["player_deck"] = session.run.deck.duplicate(true)
	result.erase("opening_hand")
	result.erase("enemy_opening_deploy_limit")
	result["enemy_deck"] = {
		"name": "Chromatic Hydra", "monsters": [HYDRA_CARD_ID], "items": [],
	}
	result["enemy_hp_bonus"] = 0
	result["enemy_power"] = {
		"id": "hydra",
		"name": "Chromatic Hydra",
		"desc": "Melee 5 · Rally 2 · Immunity. Starts on the front slot; summons up to two chromatic heads (round 2+); phases at 75, 50 and 25 HP.",
		"start_hp": session.hydra_hp(),
		"max_hp": HYDRA_MAX_HP,
	}
	result["player_crystal_bonus"] = session.starting_crystal_bonus()
	result["player_crystal_penalty"] = session.starting_crystal_penalty()
	result["player_upgrades"] = session.card_upgrades_for_battle()
	result["hydra_fight"] = true
	return result


## Visual scout for the route screen: up to three distinct cards from the exact
## seeded enemy deck (two creatures plus one item, or three creatures when the
## deck has no items). What is shown is what enters play.
func enemy_preview() -> Dictionary:
	var deck: Dictionary = build_encounter({}).get("enemy_deck", {})
	var monsters: Array = deck.get("monsters", [])
	var items: Array = deck.get("items", [])
	var picks: Array = []
	var seen := {}
	for raw_id in monsters:
		_append_scout_card(picks, seen, raw_id, 2)
	for raw_id in items:
		_append_scout_card(picks, seen, raw_id, 3)
	for raw_id in monsters:
		_append_scout_card(picks, seen, raw_id, 3)
	return {
		"cards": picks,
		"creature_total": monsters.size(),
		"item_total": items.size(),
	}


func _append_scout_card(picks: Array, seen: Dictionary, raw_id, limit: int) -> void:
	if picks.size() >= limit:
		return
	var id: String = session.card_id(raw_id)
	if not session.cards.has(id) or seen.has(id):
		return
	seen[id] = true
	picks.append(session.cards[id].duplicate(true))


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


## Tokens, bossOnly cards, elite-reserved cards and flags=0 rule-breakers stay
## out of random pools. Authored fixed decks (deckIds) and boss decks may still
## use them on purpose.
static func _is_pool_drawable(card: Dictionary) -> bool:
	if bool(card.get("token", false)) or bool(card.get("bossOnly", false)) or bool(card.get("elite", false)):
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
	if pool.has("itemMaxScore") and int(card.get("score", 0)) > int(pool.itemMaxScore):
		return false
	return item_fits_kinds(card, pool.get("kinds", []))


## JSON ids may be numbers or strings; compare them in one canonical form.
static func _pool_card_id(value) -> String:
	return str(int(value)) if value is float or value is int else str(value)


## A pool with a non-empty monsterIds list draws monsters only from that list
## (the other monster caps are skipped); items still follow kinds and item caps.
static func _pool_monster_fits(card: Dictionary, pool: Dictionary) -> bool:
	if card.get("type") != Model.TYPE_MONSTER or not _is_pool_drawable(card):
		return false
	var allowed_ids: Array = pool.get("monsterIds", [])
	if not allowed_ids.is_empty():
		var card_id := _pool_card_id(card.get("id", ""))
		for raw_id in allowed_ids:
			if _pool_card_id(raw_id) == card_id:
				return true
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
	if node.has("bossChoices"):
		node = resolve_node(node)
	var boss_deck = node.get("bossDeck", {})
	if boss_deck is Dictionary and not boss_deck.is_empty():
		return _boss_deck_for(boss_deck, rng)
	var pool: Dictionary = node.get("pool", {})
	for raw_id in node.get("deckIds", []):
		var id: String = session.card_id(raw_id)
		if session.cards.has(id):
			if session.cards[id].get("type") == Model.TYPE_MONSTER:
				monsters.append(id)
			else:
				items.append(id)
	if monsters.is_empty():
		var choices: Array = []
		for id in session.cards:
			if _pool_monster_fits(session.cards[id], pool):
				choices.append(id)
		Model.shuffle_in_place(choices, rng)
		if not choices.is_empty():
			for i in range(int(pool.get("size", DEFAULT_POOL_SIZE))):
				monsters.append(choices[i % choices.size()])
	# Fixed-deck encounters (deckIds) keep their exact deck, with no random
	# items. Only pool-based skirmishes draw items from their caps.
	if items.is_empty() and not pool.is_empty():
		var choices: Array = []
		for id in session.cards:
			if _pool_item_fits(session.cards[id], pool):
				choices.append(id)
		Model.shuffle_in_place(choices, rng)
		for i in range(mini(int(pool.get("itemCount", DEFAULT_ITEM_COUNT)), choices.size())):
			items.append(choices[i])
	return {"monsters": monsters, "items": items}


## Authored elite deck: fixed boss, fixed elite core and fixed items, then
## seeded support monsters drawn while their score fits the value budget.
func _boss_deck_for(boss_deck: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var monsters: Array = []
	var items: Array = []
	_append_boss_monster(monsters, boss_deck.get("bossId", ""))
	var elite_core = boss_deck.get("eliteCore", [])
	if elite_core is Array:
		for raw_id in elite_core:
			_append_boss_monster(monsters, raw_id)
	var support_ids = boss_deck.get("supportMonsterIds", [])
	if not (support_ids is Array):
		support_ids = []
	# Support draws follow the random-pool rule, so elite cards stay out of
	# support lists; only the fixed boss and elite core may use them.
	var candidates: Array = []
	for raw_id in support_ids:
		var id: String = session.card_id(raw_id)
		if not session.cards.has(id) or id in monsters or id in candidates:
			continue
		if _pool_monster_fits(session.cards[id], {"monsterIds": support_ids}):
			candidates.append(id)
	Model.shuffle_in_place(candidates, rng)
	var budget := int(boss_deck.get("supportValueBudget", 0))
	var max_monsters := int(boss_deck.get("maxMonsters", monsters.size()))
	var spent := 0
	for id in candidates:
		if monsters.size() >= max_monsters:
			break
		var score := int(session.cards[id].get("score", 0))
		if spent + score > budget:
			continue
		monsters.append(str(id))
		spent += score
	var item_ids = boss_deck.get("items", [])
	if item_ids is Array:
		for raw_id in item_ids:
			var item_id: String = session.card_id(raw_id)
			if session.cards.has(item_id) and str(session.cards[item_id].get("type", "")) != Model.TYPE_MONSTER:
				items.append(item_id)
	return {"monsters": monsters, "items": items}


func _append_boss_monster(monsters: Array, raw_id) -> void:
	var id: String = session.card_id(raw_id)
	if not session.cards.has(id) or id in monsters:
		return
	if str(session.cards[id].get("type", "")) == Model.TYPE_MONSTER:
		monsters.append(id)
