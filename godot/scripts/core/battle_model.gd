extends RefCounted

## Battle domain model — port of the original Lua battle model.
##
## Actor: one side of the board (4 hand slots, 3 battle slots, two draw
## piles, crystal). Slot: a deployed monster plus its equipped item and
## statuses. Positions are 0-based throughout this project:
##   battle slot 0 = front (engagement), 1/2 = back row (diagonal support).

const HAND_SIZE := 4
const SLOT_COUNT := 3

const TYPE_MONSTER := "monster"
const TYPE_ARMOR := "armor"
const TYPE_EQUIP := "equip"
const TYPE_CONSUME := "consume"

# Status names (constants.STATUS_TYPE)
const ST_ENTANGLED := "entangled"
const ST_DISEASED := "diseased"
const ST_SILENCED := "silenced"
const ST_PAINTED := "painted"
const ST_DEMORALIZED := "demoralized"
const ST_ANTIMAGICD := "antimagicd"
const ST_RALLIED := "rallied"
const ST_CHARGED := "charged"
const ST_CAUTIOUS := "cautious"

# Aura/buff statuses skipped by normal duration expiry.
const ROUND_BUFFS := [ST_RALLIED, ST_DEMORALIZED, ST_ANTIMAGICD, ST_CHARGED, ST_CAUTIOUS]
# Aura statuses refreshed for both sides before every attack phase.
const PHASE_AURAS := [ST_ANTIMAGICD, ST_CHARGED, ST_CAUTIOUS]


## Fisher-Yates shuffle shared by the battle engine and campaign drafts.
## Godot's Array.shuffle() uses the global RNG, so this seedable helper stays.
static func shuffle_in_place(items: Array, rng: RandomNumberGenerator) -> void:
	for index in range(items.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var temporary = items[index]
		items[index] = items[swap_index]
		items[swap_index] = temporary


class Actor:
	extends RefCounted

	var user_id: String = ""
	var user_name: String = ""
	var arena_level: int = 1
	var strength: int = 0
	var cur_crystal: int = 0
	var hand_card: Array = [null, null, null, null]
	var battle_slot: Array = [null, null, null]
	var monster_card: Array = []
	var item_card: Array = []
	var is_sacrifice: bool = false
	var is_ai: bool = false
	var dead_num: int = 0

	func get_hand_card(pos: int) -> Variant:
		if pos < 0 or pos >= hand_card.size():
			return null
		return hand_card[pos]

	func set_hand_card(pos: int, card) -> void:
		if pos < 0 or pos >= hand_card.size():
			return
		hand_card[pos] = card
		if card is Dictionary:
			card["hand_pos"] = pos

	func get_battle_card(pos: int) -> Variant:
		if pos < 0 or pos >= battle_slot.size():
			return null
		return battle_slot[pos]

	## Monster count anywhere: hand + draw pile + board. This is the
	## deck-wipeout meter: a side loses when this reaches zero.
	func get_monster_total() -> int:
		var total := 0
		for card in hand_card:
			if card is Dictionary and str(card.get("type", "")) == "monster":
				total += 1
		total += monster_card.size()
		for slot in battle_slot:
			if slot != null and slot.monster != null:
				total += 1
		return total

	func get_item_total() -> int:
		var total := 0
		for card in hand_card:
			if card is Dictionary and str(card.get("type", "")) != "monster":
				total += 1
		total += item_card.size()
		for slot in battle_slot:
			if slot != null and slot.item != null:
				total += 1
		return total

	## Equipment still available or attached to a deployed monster.
	func get_equipment_total() -> int:
		var total := 0
		for card in hand_card:
			if card is Dictionary and str(card.get("type", "")) in ["equip", "armor"]:
				total += 1
		for card in item_card:
			if card is Dictionary and str(card.get("type", "")) in ["equip", "armor"]:
				total += 1
		for slot in battle_slot:
			if slot != null and slot.item != null and str(slot.item.get("type", "")) in ["equip", "armor"]:
				total += 1
		return total

	## First empty battle slot (0..2), or -1 when the board is full.
	func get_cur_monster_slot_pos() -> int:
		for i in range(battle_slot.size()):
			if battle_slot[i] == null:
				return i
		return -1

	## Draw the next card of the given type from its pile (null when empty).
	func draw_card(card_type: String) -> Variant:
		var pile: Array = monster_card if card_type == "monster" else item_card
		if pile.is_empty():
			return null
		var card = pile.pop_front()
		return card

	## Slide everything left so there are no gaps (Lua CompactSlots).
	func compact_slots() -> void:
		for _pass in range(battle_slot.size() - 1):
			for i in range(battle_slot.size() - 1):
				if battle_slot[i] == null and battle_slot[i + 1] != null:
					battle_slot[i] = battle_slot[i + 1]
					battle_slot[i].pos = i
					battle_slot[i + 1] = null


class Slot:
	extends RefCounted

	# Actor.battle_slot holds the Slot strongly. Keep the owner link weak so
	# the pair does not form a RefCounted cycle that leaks at exit.
	var _actor_ref: WeakRef = null
	var actor: Variant:
		get:
			return _actor_ref.get_ref() if _actor_ref != null else null
		set(value):
			_actor_ref = weakref(value) if value != null else null
	var pos: int = 0
	var monster = null  # Dictionary card instance
	var item = null  # Dictionary card instance or null
	var cur_hp: int = 0
	var cur_ad: int = 0  # armor durability (item hp)
	var item_decay: int = 0  # remaining owner turns before Decay destroys the item
	var status_map: Dictionary = {}  # name -> {"round": int, "value": int}; demoralized adds "sources"
	var power_map: Dictionary = {}  # power name -> summed value
	var attack_type: String = "melee"
	var used_charge: bool = false
	var used_regenerate: bool = false
	var used_fear: bool = false
	var used_onslaught: bool = false

	func is_dead() -> bool:
		return cur_hp <= 0

	func get_power_value(name: String) -> int:
		return int(power_map.get(name, 0))

	func has_power(name: String) -> bool:
		return power_map.has(name)

	func has_item() -> bool:
		return item != null

	func can_be_healed() -> bool:
		return not has_power("unhealable")

	func is_status(name: String) -> bool:
		return status_map.has(name)

	func get_status_value(name: String) -> int:
		var status = status_map.get(name)
		if status is Dictionary:
			return int(status.get("value", 0))
		return 0

	func set_status(name: String, rounds: int = 1, value: int = 1) -> void:
		status_map[name] = {"round": rounds, "value": value}

	func del_status(name: String) -> void:
		status_map.erase(name)

	func is_diseased() -> bool:
		return is_status("diseased")

	func is_silenced() -> bool:
		return is_status("silenced")

	func is_cautious() -> bool:
		return is_status("cautious")

	## Melee/ranged strength (rally/demoralize/charge/disease adjust it).
	func get_melee_strength() -> int:
		return _physical_strength("melee")

	func get_ranged_strength() -> int:
		return _physical_strength("ranged")

	func _physical_strength(power_name: String) -> int:
		var value := get_power_value(power_name)
		if value <= 0:
			return 0
		value += get_status_value("rallied")
		value -= get_status_value("demoralized")
		value += get_status_value("charged")
		if is_diseased():
			value -= 1
		return maxi(0, value)

	func get_magic_strength() -> int:
		var value := get_power_value("magic")
		value -= get_status_value("antimagicd")
		if is_diseased():
			value -= 1
		return maxi(0, value)

	func can_attack() -> bool:
		return not is_status("entangled")

	## Merge monster + item power lists into power_map and recompute the
	## primary attack type (magic > melee > ranged, matching RebuildPowers).
	func rebuild_powers() -> void:
		power_map = {}
		for source in [monster, item]:
			if source is not Dictionary:
				continue
			for power in source.get("power_list", []):
				if power is not Dictionary:
					continue
				var name := str(power.get("name", ""))
				if name.is_empty():
					continue
				power_map[name] = int(power_map.get(name, 0)) + int(power.get("value", 0))
		if has_power("magic"):
			attack_type = "magic"
		elif has_power("melee"):
			attack_type = "melee"
		else:
			attack_type = "ranged"

	func set_monster(card: Dictionary) -> void:
		monster = card
		cur_hp = int(card.get("hp", 1))
		item = null
		cur_ad = 0
		item_decay = 0
		status_map = {}
		used_charge = false
		used_regenerate = false
		used_fear = false
		used_onslaught = false
		rebuild_powers()

	func set_item(card: Dictionary) -> void:
		item = card
		cur_ad = int(card.get("hp", 0))
		rebuild_powers()
		item_decay = get_power_value("decay")
		var boost := get_power_value("boost")
		if boost > 0:
			cur_ad += boost

	func clean_item() -> void:
		item = null
		cur_ad = 0
		item_decay = 0
		rebuild_powers()

	## Permanently raise this creature's attack (Bloodlust etc.). Mutates the
	## monster's power_list so the buff survives rebuild_powers().
	func add_attack(amount: int) -> void:
		if monster == null or amount == 0:
			return
		var name := attack_type
		if name != "magic" and name != "melee" and name != "ranged":
			name = "melee"
		var found := false
		for power in monster.get("power_list", []):
			if power is Dictionary and str(power.get("name", "")) == name:
				power["value"] = int(power.get("value", 0)) + amount
				found = true
				break
		if not found:
			var list: Array = monster.get("power_list", [])
			list.append({"name": name, "value": amount, "target_type": "enemy", "type": "passive"})
			monster["power_list"] = list
		rebuild_powers()
