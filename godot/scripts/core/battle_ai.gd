extends RefCounted

## Enemy and simulation AI moved out of battle_engine.gd. The AI reads and
## mutates the owning engine's actors through the same helper calls the rules
## use, so its moves emit the same command stream as player moves.

const Model = preload("res://scripts/core/battle_model.gd")

var eng = null


func _init(engine_ref) -> void:
	eng = engine_ref


## Choose useful plays and at most one sacrifice during one preparation.
func prep(actor: Model.Actor, foe: Model.Actor, opening_limit := -1) -> void:
	var limit := opening_limit if eng.round == 1 else -1
	var deployed := 0
	# Use the same one-sacrifice limit as the player. Re-evaluate after each play
	# because the replacement card and the board can change the best choice.
	for _iteration in range(12):
		var allow_monsters := limit < 0 or deployed < limit
		var action: Dictionary = _ai_best_action(actor, actor.cur_crystal, -1, allow_monsters, foe)
		if actor.is_sacrifice:
			var sacrifice := _ai_best_sacrifice(actor, float(action.get("score", 0.0)), allow_monsters, foe)
			if sacrifice >= 0:
				_ai_sacrifice(actor, sacrifice)
				if eng.is_over:
					break
				continue
		if action.is_empty():
			break
		if action.type == "monster":
			deployed += 1
		_ai_play(actor, action, foe)
		if eng.check_game_over():
			break


func _ai_power(card: Dictionary, name: String) -> float:
	var total := 0.0
	for p in card.get("power_list", []):
		if p is Dictionary and str(p.get("name", "")) == name:
			total += float(p.get("value", 0))
	return total


func _ai_role(melee: float, ranged: float, magic: float, reach: bool, pos: int) -> float:
	if magic > 0:
		return magic
	if melee > 0 and (pos == 0 or reach):
		return melee
	if ranged > 0 and pos != 0:
		return ranged
	return -1.5


func _ai_card_role(card: Dictionary, pos: int, item: Dictionary = {}) -> float:
	return _ai_role(
		_ai_power(card, "melee") + _ai_power(item, "melee"),
		_ai_power(card, "ranged") + _ai_power(item, "ranged"),
		_ai_power(card, "magic") + _ai_power(item, "magic"),
		_ai_power(card, "reach") + _ai_power(item, "reach") > 0, pos
	)


func _ai_slot_role(slot: Model.Slot, pos: int) -> float:
	return _ai_role(slot.get_melee_strength(), slot.get_ranged_strength(),
		slot.get_magic_strength(), slot.has_power("reach"), pos)


func _ai_monster_score(card: Dictionary, pos: int, actor: Model.Actor, first_empty: int) -> float:
	var score := 4.0 + float(card.get("hp", 1)) * 0.45 + _ai_card_role(card, pos) * 1.6
	for p in card.get("power_list", []):
		if p is not Dictionary:
			continue
		var power_name := str(p.get("name", ""))
		if power_name in ["melee", "ranged", "magic"]:
			continue
		match power_name:
			"fear":
				score += 1.2
			"onslaught":
				score += 1.6
			"spoils":
				score += 0.8
			"hexed", "unhealable":
				# Weakness-only keywords add no deployment value.
				pass
			_:
				score += float(p.get("value", 0)) * 0.35
	# Inserting a creature can move an existing attacker out of its best slot.
	for i in range(pos, first_empty):
		var slot = actor.get_battle_card(i)
		if slot != null:
			score += (_ai_slot_role(slot, i + 1) - _ai_slot_role(slot, i)) * 1.6
	return maxf(0.1, score)


func _ai_item_value(card: Dictionary, slot: Model.Slot, attached: bool) -> float:
	if card.is_empty():
		return 0.0
	var armor := float(slot.cur_ad) if attached else float(card.get("hp", 0)) + _ai_power(card, "boost")
	var value := armor * 0.95
	value += (_ai_card_role(slot.monster, slot.pos, card) - _ai_card_role(slot.monster, slot.pos)) * 1.6
	for p in card.get("power_list", []):
		if p is Dictionary and str(p.get("name", "")) not in ["melee", "ranged", "magic", "boost", "decay"]:
			value += float(p.get("value", 0)) * 0.7
	return value


## Heal values missing HP and also values curing Disease, especially on a
## Demoralize source that can activate again after healing.
func _ai_heal_value(slot: Model.Slot, value: int) -> float:
	if not slot.can_be_healed():
		return 0.0
	var total := maxf(0.0, minf(value, int(slot.monster.get("hp", 1)) - slot.cur_hp)) * 1.4
	if slot.is_diseased():
		total += 2.0
		if slot.has_power("demoralize"):
			total += 1.5
	return total


func _ai_spell_value(card: Dictionary, target: Model.Slot) -> float:
	var value := 0.0
	for p in card.get("power_list", []):
		if p is not Dictionary:
			continue
		var n := str(p.get("name", ""))
		var v := int(p.get("value", 0))
		match n:
			"damage", "chance":
				value += minf(v, target.cur_hp) * 1.5 + (3.0 if v >= target.cur_hp else 0.0)
			"damage_all":
				for s in eng._all_slots(target.actor):
					value += minf(v, s.cur_hp) * 1.5 + (3.0 if v >= s.cur_hp else 0.0)
			"heal":
				value += _ai_heal_value(target, v)
			"heal_all":
				for s in eng._all_slots(target.actor):
					value += _ai_heal_value(s, v)
			"unsummon":
				value += 4.0 + _ai_slot_role(target, target.pos)
			"destroy", "disarm":
				if target.has_item():
					value += maxf(float(target.cur_ad), 1.0) * 1.2
			"entangle":
				if not target.is_status(Model.ST_ENTANGLED): value += 2.5
			"silence":
				value += float(target.get_magic_strength()) + 1.0
			"armor", "boost":
				value += float(v) * 0.9
			"swap":
				if target.pos == 0: value += 0.5
			"disease":
				if not target.is_status(Model.ST_DISEASED) and not target.has_power("immunity"):
					value += 2.0
			"disease_all":
				for s in eng._all_slots(target.actor):
					if not s.is_status(Model.ST_DISEASED) and not s.has_power("immunity"):
						value += 1.5
	return maxf(0.0, value)


func _ai_spell_target_allowed(card: Dictionary, side: String) -> bool:
	# Cards with an "all" target can be anchored on either side by the UI.
	# Avoid scoring harmful effects on allies or healing on opponents.
	for power in card.get("power_list", []):
		if power is not Dictionary:
			continue
		var name := str(power.get("name", ""))
		if name in ["damage", "damage_all", "chance", "entangle", "silence", "swap", "destroy", "disarm", "unsummon", "disease", "disease_all"] and side != "enemy":
			return false
		if name in ["heal", "heal_all", "armor", "boost"] and side != "own":
			return false
	return true


func _ai_best_action(actor: Model.Actor, crystal: int, excluded := -1, allow_monsters := true, foe: Model.Actor = null) -> Dictionary:
	var opponent: Model.Actor = foe if foe != null else eng.own
	var best: Dictionary = {}
	var best_score := 0.0
	var empty := actor.get_cur_monster_slot_pos()
	for i in range(Model.HAND_SIZE):
		if i == excluded:
			continue
		var card = actor.get_hand_card(i)
		if card == null or int(card.get("cost", 0)) > crystal:
			continue
		var cost := int(card.get("cost", 0))
		var type := str(card.get("type", ""))
		if type == "monster" and empty >= 0 and allow_monsters:
			for pos in range(empty + 1):
				var score := _ai_monster_score(card, pos, actor, empty) / (1.0 + cost * 0.25)
				if score > best_score:
					best_score = score
					best = {"hand": i, "pos": pos, "type": type, "score": score}
		elif type in ["equip", "armor"]:
			for slot in actor.battle_slot:
				if slot == null:
					continue
				var kind := int(card.get("kind", 0))
				if (kind & eng.KIND_ALL_FLAG) == 0 and (int(slot.monster.get("kind", 0)) & kind) != kind:
					continue
				var old: Dictionary = slot.item if slot.item != null else {}
				var score := (_ai_item_value(card, slot, false) - _ai_item_value(old, slot, true)) / (1.0 + cost * 0.25)
				if score > best_score:
					best_score = score
					best = {"hand": i, "pos": slot.pos, "type": type, "score": score}
		elif type == "consume":
			var powers: Array = card.get("power_list", [])
			if powers.is_empty() or (powers.size() == 1 and str(powers[0].get("name", "")) == "crystal"):
				continue
			var target_type := str(powers[0].get("target_type", ""))
			for side in ["own", "enemy"]:
				if target_type != "all" and target_type != side:
					continue
				if not _ai_spell_target_allowed(card, side):
					continue
				var target_actor: Model.Actor = actor if side == "own" else opponent
				for slot in target_actor.battle_slot:
					if slot == null or slot.has_power("immunity"):
						continue
					var score := _ai_spell_value(card, slot) / (1.0 + cost * 0.25)
					if score > best_score:
						best_score = score
						best = {"hand": i, "pos": slot.pos, "type": type, "side": side, "score": score}
	return best


func _ai_sac_gain(card: Dictionary) -> int:
	var gain := int(eng.IMMOLATION.get(str(card.get("type", "")), 1))
	return gain + int(_ai_power(card, "crystal"))


func _ai_spoils_bonus(actor: Model.Actor, foe: Model.Actor = null) -> float:
	var opponent: Model.Actor = foe if foe != null else (eng.enemy if actor == eng.own else eng.own)
	var front = opponent.get_battle_card(0)
	if front == null or front.monster == null or front.is_dead():
		front = null
		for slot in opponent.battle_slot:
			if slot != null and slot.monster != null and not slot.is_dead():
				front = slot
				break
	if front == null:
		return 0.0
	var carriers := 0
	for slot in actor.battle_slot:
		if slot != null and slot.monster != null and not slot.is_dead() and slot.has_power("spoils"):
			carriers += 1
	if carriers <= 0:
		return 0.0
	if carriers >= front.cur_hp:
		return 2.5 * float(carriers)
	return 1.2 * float(carriers)


func _ai_best_sacrifice(actor: Model.Actor, current_score: float, allow_monsters := true, foe: Model.Actor = null) -> int:
	var best := -1
	var best_value := 0.0
	var fallback := -1
	var fallback_cost := INF
	var spoils_bonus := _ai_spoils_bonus(actor, foe)
	for i in range(Model.HAND_SIZE):
		var card = actor.get_hand_card(i)
		if card == null:
			continue
		var gain := _ai_sac_gain(card)
		var type := str(card.get("type", ""))
		var opportunity := 2.5 + float(card.get("hp", 0)) * 0.2 if type == "monster" else 1.0
		if type == "consume" and _ai_power(card, "crystal") > 0:
			opportunity = 0.25
		# A dead item can be cycled if no useful play exists.
		if type != "monster" and opportunity < fallback_cost:
			fallback = i
			fallback_cost = opportunity
		var next: Dictionary = _ai_best_action(actor, actor.cur_crystal + gain, i, allow_monsters, foe)
		var improvement := float(next.get("score", 0.0)) - current_score - opportunity + spoils_bonus
		if improvement > best_value:
			best_value = improvement
			best = i
	if best < 0 and current_score <= 0.0:
		return fallback
	return best


func _ai_sacrifice(actor: Model.Actor, index: int) -> void:
	var card = actor.get_hand_card(index)
	var gain := _ai_sac_gain(card)
	var new_card = actor.draw_card(str(card.get("type", "")))
	actor.set_hand_card(index, new_card)
	actor.cur_crystal += gain
	actor.is_sacrifice = false
	eng._push("cmd_battle_discard", {
		"src_user_id": actor.user_id,
		"discard_info_list": [{"is_hand": true, "pos": index, "new_card": new_card}],
		"sync_crystal": actor.cur_crystal, "effect_list": [], "is_sacrifice": false
	})
	eng._after_sacrifice(actor)


func _ai_play(actor: Model.Actor, action: Dictionary, foe: Model.Actor = null) -> void:
	var opponent: Model.Actor = foe if foe != null else eng.own
	var index := int(action.hand)
	var pos := int(action.pos)
	var card = actor.get_hand_card(index)
	var type := str(action.type)
	var target_actor: Model.Actor = opponent if str(action.get("side", "own")) == "enemy" else actor
	var effects: Array = []
	if type == "monster":
		eng._deploy_monster(actor, card, pos)
	elif type in ["equip", "armor"]:
		eng._equip_item(actor.get_battle_card(pos), card)
	else:
		effects = eng._apply_card_powers(card, target_actor.get_battle_card(pos), actor, target_actor.user_id)
	actor.cur_crystal -= int(card.get("cost", 0))
	var new_card = actor.draw_card("monster" if type == "monster" else "item")
	actor.set_hand_card(index, new_card)
	eng._push("cmd_battle_move", {
		"src_user_id": actor.user_id, "src_hand_pos": index,
		"desc_user_id": target_actor.user_id, "desc_slot_pos": pos,
		"sync_crystal": actor.cur_crystal, "new_card": new_card
	})
	if not effects.is_empty():
		eng._push("cmd_battle_attack", {"event_list": effects, "is_fight_stage": false})
