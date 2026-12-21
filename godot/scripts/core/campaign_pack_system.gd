extends RefCounted

## Starting pack-draft generator for the optional pack opening. CampaignSession
## creates this helper per call and never caches it, so its strong session
## reference stays acyclic (same pattern as CampaignDraftSystem).
##
## One pack per faction. The chosen faction pack has 4 monsters + 4 items;
## every other pack has 3 monsters + 3 items. Each pack holds one faction equip,
## one faction armor, one neutral gear item, and monsters with at least two
## attack types and at least one monster costing 2 or less. Cards cost at most 4
## and the two-copy limit counts across all packs in the run.

const Model = preload("res://scripts/core/battle_model.gd")

const PACK_SEED_SALT := 32452843
const MAX_CARD_COPIES := 2
const MAX_PACK_COST := 4
const CHEAP_COST := 2
const NORMAL_MONSTERS := 3
const NORMAL_FACTION_ITEMS := 2
const CHOSEN_MONSTERS := 4
const CHOSEN_FACTION_ITEMS := 3
const ATTACK_POWERS := ["melee", "ranged", "magic"]

var session = null


func _init(session_ref) -> void:
	session = session_ref


## Deterministic packs for one new run in faction order: [{faction, cards}, ...].
func generate_packs(chosen_faction: String) -> Array:
	var rng := RandomNumberGenerator.new()
	var faction_index := 0
	for i in range(session.factions.size()):
		if str(session.factions[i].get("id", "")) == chosen_faction:
			faction_index = i
			break
	rng.seed = int(session.run.get("seed", 0)) * PACK_SEED_SALT + faction_index * 131 + 17
	var used := {}
	var packs: Array = []
	for info in session.factions:
		if not (info is Dictionary):
			continue
		var fid := str(info.get("id", ""))
		if fid.is_empty():
			continue
		packs.append(_make_pack(fid, fid == chosen_faction, rng, used))
	return packs


func _make_pack(fid: String, chosen: bool, rng: RandomNumberGenerator, used: Dictionary) -> Dictionary:
	var monster_target := CHOSEN_MONSTERS if chosen else NORMAL_MONSTERS
	var item_target := CHOSEN_FACTION_ITEMS if chosen else NORMAL_FACTION_ITEMS
	var pack_used := {}
	var cards: Array = []
	cards.append_array(_pick_monsters(fid, monster_target, rng, used, pack_used))
	cards.append(_pick_faction_item(fid, Model.TYPE_EQUIP, rng, used, pack_used))
	cards.append(_pick_faction_item(fid, Model.TYPE_ARMOR, rng, used, pack_used))
	for _i in range(item_target - 2):
		cards.append(_pick_faction_item(fid, "", rng, used, pack_used))
	cards.append(_pick_neutral_item(rng, used, pack_used))
	var clean: Array = []
	for raw_id in cards:
		if not str(raw_id).is_empty():
			clean.append(str(raw_id))
	return {"faction": fid, "cards": clean}


func _pick_monsters(
	fid: String, count: int, rng: RandomNumberGenerator, used: Dictionary, pack_used: Dictionary
) -> Array:
	var pool := _faction_candidates(fid, Model.TYPE_MONSTER, rng, used, pack_used)
	var picked: Array = []
	if pool.is_empty():
		return picked
	# Cheap anchor: the first monster costing 2 or less, else the first card.
	var anchor := 0
	for i in range(pool.size()):
		if int(session.cards[pool[i]].get("cost", 0)) <= CHEAP_COST:
			anchor = i
			break
	var first := str(pool[anchor])
	picked.append(first)
	pool.remove_at(anchor)
	# Second anchor: the first monster that adds a different attack type.
	var first_types := _attack_types(session.cards[first])
	var second := -1
	for i in range(pool.size()):
		if _adds_attack_type(session.cards[pool[i]], first_types):
			second = i
			break
	if second >= 0:
		picked.append(str(pool[second]))
		pool.remove_at(second)
	while picked.size() < count and not pool.is_empty():
		picked.append(str(pool.pop_back()))
	for raw_id in picked:
		_mark_used(str(raw_id), used, pack_used)
	return picked


func _pick_faction_item(
	fid: String, item_type: String, rng: RandomNumberGenerator, used: Dictionary, pack_used: Dictionary
) -> String:
	var pool := _faction_candidates(fid, item_type, rng, used, pack_used)
	if pool.is_empty():
		return ""
	var picked := str(pool.back())
	_mark_used(picked, used, pack_used)
	return picked


func _available_cards(used: Dictionary, pack_used: Dictionary) -> Dictionary:
	var available := {}
	for raw_id in session.cards:
		var id := str(raw_id)
		if pack_used.has(id) or int(used.get(id, 0)) >= MAX_CARD_COPIES:
			continue
		var card: Dictionary = session.cards[id]
		if str(card.get("pool", "")) != "player":
			continue
		available[id] = card
	return available


func _pick_neutral_item(rng: RandomNumberGenerator, used: Dictionary, pack_used: Dictionary) -> String:
	var pool: Array = []
	var available := _available_cards(used, pack_used)
	for id in available:
		var card: Dictionary = available[id]
		if str(card.get("type", "")) not in [Model.TYPE_EQUIP, Model.TYPE_ARMOR]:
			continue
		if int(card.get("cost", 0)) > MAX_PACK_COST:
			continue
		if not ("all" in card.get("kind_list", [])):
			continue
		pool.append(id)
	Model.shuffle_in_place(pool, rng)
	if pool.is_empty():
		return ""
	var picked := str(pool.back())
	_mark_used(picked, used, pack_used)
	return picked


func _faction_candidates(
	fid: String, card_type: String, rng: RandomNumberGenerator, used: Dictionary, pack_used: Dictionary
) -> Array:
	var ids: Array = []
	var available := _available_cards(used, pack_used)
	for id in available:
		var card: Dictionary = available[id]
		var actual_type := str(card.get("type", ""))
		if card_type == Model.TYPE_MONSTER:
			if actual_type != Model.TYPE_MONSTER:
				continue
		elif card_type.is_empty():
			if actual_type not in [Model.TYPE_EQUIP, Model.TYPE_ARMOR]:
				continue
		elif actual_type != card_type:
			continue
		if int(card.get("cost", 0)) > MAX_PACK_COST:
			continue
		if not (fid in card.get("kind_list", [])):
			continue
		ids.append(id)
	Model.shuffle_in_place(ids, rng)
	return ids


func _attack_types(card: Dictionary) -> Array:
	var types: Array = []
	for power in card.get("power_list", []):
		if power is Dictionary:
			var power_name := str(power.get("name", ""))
			if power_name in ATTACK_POWERS and not (power_name in types):
				types.append(power_name)
	return types


func _adds_attack_type(card: Dictionary, current: Array) -> bool:
	for attack_type in _attack_types(card):
		if not (attack_type in current):
			return true
	return false


func _mark_used(card_id: String, used: Dictionary, pack_used: Dictionary) -> void:
	used[card_id] = int(used.get(card_id, 0)) + 1
	pack_used[card_id] = true
