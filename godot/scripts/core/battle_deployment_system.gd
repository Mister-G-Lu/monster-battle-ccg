extends RefCounted

## Deployment, equipment, consume casting and legal-target rules.
## The engine creates this collaborator per call and never caches it, so its
## strong engine reference stays acyclic. Use BattleEngine as the facade.

const Model = preload("res://scripts/core/battle_model.gd")

## Card kinds: "all" flag (bit 6 = 64) lets an equip attach to any monster.
const KIND_ALL_FLAG := 1 << 6

var eng = null


func _init(engine_ref) -> void:
	eng = engine_ref


## Deploy / equip / consume a hand card. Returns "" or a Lua error code.
func handle_move_request(req: Dictionary) -> String:
	if eng.is_over:
		return "battle_is_null"
	var src_pos := int(req.get("src_pos", -1))
	var is_enemy := bool(req.get("is_enemy", false))
	var target_pos := int(req.get("target_pos", -1))
	var actor: Model.Actor = eng.own
	var card = actor.get_hand_card(src_pos)
	if card == null:
		return "battle_deploy_hand_null"
	if actor.cur_crystal < int(card.get("cost", 0)):
		return "battle_crystal_not_enough"
	if target_pos < 0 or target_pos >= Model.SLOT_COUNT:
		return "battle_deploy_slot_full"
	match str(card.get("type", "")):
		"monster":
			return move_monster(actor, card, src_pos, target_pos)
		"equip", "armor":
			return move_equipment(actor, card, src_pos, target_pos, is_enemy)
		"consume":
			return move_consume(actor, card, src_pos, target_pos, is_enemy)
	return "battle_deploy_hand_null"


func move_monster(actor: Model.Actor, card: Dictionary, src_pos: int, target_pos: int) -> String:
	var allow_pos := actor.get_cur_monster_slot_pos()
	if allow_pos < 0 or target_pos > allow_pos:
		return "battle_deploy_slot_full"
	deploy_monster(actor, card, target_pos)
	actor.cur_crystal -= int(card.get("cost", 0))
	var new_card = actor.draw_card("monster")
	actor.set_hand_card(src_pos, new_card)
	push_move_command(actor, src_pos, actor.user_id, target_pos, new_card)
	return ""


func move_equipment(actor: Model.Actor, card: Dictionary, src_pos: int, target_pos: int, is_enemy: bool) -> String:
	if is_enemy:
		return "equip_target_card_is_null"
	var target_slot = actor.get_battle_card(target_pos)
	if target_slot == null or target_slot.monster == null:
		return "equip_target_card_is_null"
	var kind := int(card.get("kind", 0))
	if (kind & KIND_ALL_FLAG) == 0:
		var monster_kind := int(target_slot.monster.get("kind", 0))
		if (monster_kind & kind) != kind:
			return "battle_monster_kind_not_match"
	equip_item(target_slot, card)
	actor.cur_crystal -= int(card.get("cost", 0))
	var new_item = actor.draw_card("item")
	actor.set_hand_card(src_pos, new_item)
	push_move_command(actor, src_pos, target_slot.actor.user_id, target_slot.pos, new_item)
	return ""


func move_consume(actor: Model.Actor, card: Dictionary, src_pos: int, target_pos: int, is_enemy: bool) -> String:
	var gating_error := consume_gating_error(card, is_enemy)
	if not gating_error.is_empty():
		return gating_error
	var target_slot = eng.enemy.get_battle_card(target_pos) if is_enemy else actor.get_battle_card(target_pos)
	if target_slot == null or target_slot.monster == null:
		return "battle_consume_deploy_target_fail"
	if target_slot.has_power("immunity"):
		return "battle_immunity_consume_card"
	if _is_healing_card(card) and not target_slot.can_be_healed():
		return "battle_consume_deploy_target_fail"
	var effects: Array = eng._apply_card_powers(card, target_slot, actor, target_slot.actor.user_id)
	actor.cur_crystal -= int(card.get("cost", 0))
	var new_spell = actor.draw_card("item")
	actor.set_hand_card(src_pos, new_spell)
	push_move_command(actor, src_pos, target_slot.actor.user_id, target_slot.pos, new_spell)
	if not effects.is_empty():
		eng._push("cmd_battle_attack", {"event_list": effects, "is_fight_stage": false})
	eng.check_game_over()
	return ""


## Client-side DoHandCard gating: the first power (in list order) that matches
## the chosen side decides, and a lone crystal power is sacrifice fuel.
func consume_gating_error(card: Dictionary, is_enemy: bool) -> String:
	var power_list: Array = card.get("power_list", [])
	var power_count := 0
	var is_crystal_power := false
	var can_use := false
	for power in power_list:
		if power is not Dictionary:
			continue
		power_count += 1
		if str(power.get("name", "")) == "crystal":
			is_crystal_power = true
		var ptarget := str(power.get("target_type", ""))
		if (ptarget == "enemy" and is_enemy) or (ptarget == "own" and not is_enemy) or ptarget == "all":
			can_use = true
			break
	if is_crystal_power and power_count == 1:
		return "extra_crystal_use_desc"
	if not can_use:
		return "battle_consume_deploy_target_fail"
	return ""


func _is_healing_card(card: Dictionary) -> bool:
	for power in card.get("power_list", []):
		if power is Dictionary and str(power.get("name", "")) in ["heal", "heal_all"]:
			return true
	return false


func push_move_command(actor: Model.Actor, src_pos: int, desc_user_id: String, desc_slot_pos: int, new_card: Variant) -> void:
	eng._push("cmd_battle_move", {
		"src_user_id": actor.user_id,
		"src_hand_pos": src_pos,
		"desc_user_id": desc_user_id,
		"desc_slot_pos": desc_slot_pos,
		"sync_crystal": actor.cur_crystal,
		"new_card": new_card,
	})


## Whether the hand card can be played at all (crystal + legal target exists).
func can_play_hand_card(hand_pos: int) -> bool:
	var targets := place_slots(hand_pos)
	return not targets.own.is_empty() or not targets.enemy.is_empty()


## Legal drop targets for a hand card: {"own": [...], "enemy": [...]}.
func place_slots(hand_pos: int) -> Dictionary:
	var result := {"own": [], "enemy": []}
	var card = eng.own.get_hand_card(hand_pos)
	if card == null or eng.own.cur_crystal < int(card.get("cost", 0)):
		return result
	var card_type := str(card.get("type", ""))
	if card_type == "monster":
		var allow: int = eng.own.get_cur_monster_slot_pos()
		for i in range(allow + 1):
			result["own"].append(i)
	elif card_type == "consume":
		var power_list: Array = card.get("power_list", [])
		if power_list.is_empty():
			return result
		if power_list.size() == 1 and str(power_list[0].get("name", "")) == "crystal":
			return result
		var target_type := str(power_list[0].get("target_type", ""))
		if target_type == "enemy" or target_type == "all":
			for i in range(Model.SLOT_COUNT):
				var slot = eng.enemy.battle_slot[i]
				if slot != null and slot.monster != null and not slot.has_power("immunity"):
					result["enemy"].append(i)
		if target_type == "own" or target_type == "all":
			for i in range(Model.SLOT_COUNT):
				var slot = eng.own.battle_slot[i]
				if slot != null and slot.monster != null and not slot.has_power("immunity"):
					if _is_healing_card(card) and not slot.can_be_healed():
						continue
					result["own"].append(i)
	else:  # equip / armor: own monsters the kind matches
		var kind := int(card.get("kind", 0))
		for i in range(Model.SLOT_COUNT):
			var slot = eng.own.battle_slot[i]
			if slot == null or slot.monster == null:
				continue
			if (kind & KIND_ALL_FLAG) != 0 or (int(slot.monster.get("kind", 0)) & kind) == kind:
				result["own"].append(i)
	return result


## Deploy a monster, shifting an occupied target's residents right (Lua
## DeployMonster). Slots stay left-filled: the caller guarantees
## target_pos <= first empty slot.
func deploy_monster(actor: Model.Actor, card: Dictionary, target_pos: int) -> void:
	var existing = actor.battle_slot[target_pos]
	if existing != null and existing.monster != null:
		for i in range(Model.SLOT_COUNT - 2, target_pos - 1, -1):
			if actor.battle_slot[i] != null:
				actor.battle_slot[i].pos = i + 1
				actor.battle_slot[i + 1] = actor.battle_slot[i]
				actor.battle_slot[i] = null
	var slot = Model.Slot.new()
	slot.actor = actor
	slot.pos = target_pos
	slot.set_monster(card)
	actor.battle_slot[target_pos] = slot


func equip_item(slot: Model.Slot, card: Dictionary) -> void:
	var had_demoralize: bool = slot.has_power("demoralize")
	slot.set_item(card)
	if had_demoralize or slot.has_power("demoralize"):
		eng._status().refresh_demoralize_from(slot.actor)
