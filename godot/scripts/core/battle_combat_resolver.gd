extends RefCounted

## Attack phases, strikes, damage/heal, deaths and consume-card power
## resolution. The engine creates this collaborator per call and never caches
## it, so its strong engine reference stays acyclic. Use BattleEngine as the
## facade for player requests, AI actions and command emission.

const Model = preload("res://scripts/core/battle_model.gd")

const BREAKER_ARMOR_MULTIPLIER := 1.5
const COUNTER_DAMAGE_RATIO := 0.5

var eng = null


func _init(engine_ref) -> void:
	eng = engine_ref


## Apply a consume card's powers to a target slot; returns the event list
## (Lua ApplyCardPowers).
func apply_card_powers(card: Dictionary, target_slot: Model.Slot, caster_actor: Model.Actor, _target_user_id: String) -> Array:
	var events: Array = []
	var power_list: Array = card.get("power_list", [])
	for power in power_list:
		if power is not Dictionary:
			continue
		var name := str(power.get("name", ""))
		var value := int(power.get("value", 0))
		if apply_damage_heal_power(name, value, target_slot, caster_actor, events):
			continue
		apply_control_power(name, value, target_slot, caster_actor, events)
	return events


func anim_event(caster_actor: Model.Actor, tar_user_id: String, tar_pos: int, power_name: String, value: int) -> Dictionary:
	return {
		"type": "anim", "tar_user_id": tar_user_id, "tar_pos": tar_pos,
		"power_name": power_name, "src_user_id": caster_actor.user_id,
		"src_pos": 0, "value": value,
	}


func apply_damage_heal_power(name: String, value: int, target_slot: Model.Slot, caster_actor: Model.Actor, events: Array) -> bool:
	var tid: String = target_slot.actor.user_id
	var tpos: int = target_slot.pos
	match name:
		"damage":
			events.append(anim_event(caster_actor, tid, tpos, name, value))
			events.append({"type": "damage", "tar_user_id": tid, "tar_pos": tpos, "value": value})
			damage_slot(target_slot, value, events)
		"damage_all":
			# Hits every unit on the anchored side. The Lua engine called
			# GetAllEnemySlots here and hit the caster's side by mistake; we
			# keep the intended anchor-side behaviour.
			for ts in eng._all_slots(target_slot.actor):
				events.append(anim_event(caster_actor, ts.actor.user_id, ts.pos, name, value))
				events.append({"type": "damage", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "value": value})
				damage_slot(ts, value, events)
		"heal":
			if target_slot.can_be_healed():
				events.append(anim_event(caster_actor, tid, tpos, name, value))
				heal_slot(target_slot, value, events)
		"heal_all":
			for ts in eng._all_slots(target_slot.actor):
				if not ts.can_be_healed():
					continue
				events.append(anim_event(caster_actor, ts.actor.user_id, ts.pos, name, value))
				heal_slot(ts, value, events)
		"chance":
			# Random victim among the anchored side (same anchor-side rule above).
			var targets: Array = eng._all_slots(target_slot.actor)
			if not targets.is_empty():
				var ts = targets[eng.rng.randi_range(0, targets.size() - 1)]
				var dmg := maxi(1, int(floor(value * (0.7 + eng.rng.randf() * 0.6))))
				events.append(anim_event(caster_actor, ts.actor.user_id, ts.pos, name, dmg))
				events.append({"type": "damage", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "value": dmg})
				damage_slot(ts, dmg, events)
		_:
			return false
	return true


func apply_control_power(name: String, value: int, target_slot: Model.Slot, caster_actor: Model.Actor, events: Array) -> void:
	if eng._status().apply_status_power(name, value, target_slot, caster_actor, events):
		return
	var tid: String = target_slot.actor.user_id
	var tpos: int = target_slot.pos
	match name:
		"crystal", "draft":
			caster_actor.cur_crystal += value
			events.append({"type": "crystal", "tar_user_id": caster_actor.user_id, "value": value})
		"swap":
			swap_front_with_back(target_slot.actor, events)
		"destroy", "disarm":
			if target_slot.has_item():
				target_slot.clean_item()
				eng._status().refresh_demoralize_from(target_slot.actor)
				events.append({"type": "destroy", "tar_user_id": tid, "tar_pos": tpos})
		"unsummon":
			var act = target_slot.actor
			act.battle_slot[target_slot.pos] = null
			act.compact_slots()
			if target_slot.monster != null:
				act.monster_card.append(target_slot.monster)
			eng._status().refresh_demoralize_from(act)
			events.append({"type": "unsummon", "tar_user_id": tid, "tar_pos": tpos})
		"boost", "armor":
			target_slot.cur_ad += value
			events.append({"type": "armor", "tar_user_id": tid, "tar_pos": tpos, "value": value})


func swap_front_with_back(actor: Model.Actor, events: Array) -> void:
	var front = actor.get_battle_card(0)
	var back_candidates: Array = []
	for i in range(1, Model.SLOT_COUNT):
		var slot = actor.get_battle_card(i)
		if slot != null:
			back_candidates.append(slot)
	if front == null or back_candidates.is_empty():
		return
	var back = back_candidates[eng.rng.randi_range(0, back_candidates.size() - 1)]
	var back_pos: int = back.pos
	actor.battle_slot[0] = actor.battle_slot[back_pos]
	actor.battle_slot[back_pos] = front
	actor.battle_slot[0].pos = 0
	actor.battle_slot[back_pos].pos = back_pos
	events.append({"type": "swap", "tar_user_id": actor.user_id, "src_pos": 0, "tar_pos": back_pos})


## Fear: the first surviving melee hit from this attacker each battle pulls
## the lowest-current-HP enemy back-row unit to the front (ties: lowest slot).
func fear_swap(attacker: Model.Slot, defenders: Model.Actor, target: Model.Slot, events: Array) -> void:
	if attacker == null or attacker.monster == null or attacker.is_dead() or not attacker.has_power("fear") or attacker.used_fear:
		return
	if target == null or target.monster == null or target.is_dead():
		return
	var front = defenders.get_battle_card(0)
	if front == null or front.monster == null or front.is_dead():
		return
	var best_back: Model.Slot = null
	for i in range(1, Model.SLOT_COUNT):
		var candidate = defenders.get_battle_card(i)
		if candidate == null or candidate.monster == null or candidate.is_dead():
			continue
		if best_back == null or candidate.cur_hp < best_back.cur_hp:
			best_back = candidate
	if best_back == null:
		return
	var front_pos: int = front.pos
	var back_pos: int = best_back.pos
	defenders.battle_slot[front_pos] = best_back
	defenders.battle_slot[back_pos] = front
	best_back.pos = front_pos
	front.pos = back_pos
	attacker.used_fear = true
	events.append({"type": "swap", "tar_user_id": defenders.user_id, "src_pos": front_pos, "tar_pos": back_pos})


## Spoils: each living unit with Spoils deals 1 damage to the enemy front
## unit. Damage uses the consume-damage path (ignores shield/armor, no source).
func trigger_spoils(actor: Model.Actor) -> Array:
	var events: Array = []
	var foes: Model.Actor = eng.enemy if actor == eng.own else eng.own
	var carriers: Array = []
	for slot in actor.battle_slot:
		if slot != null and slot.monster != null and not slot.is_dead() and slot.has_power("spoils"):
			carriers.append(slot)
	for carrier in carriers:
		var front = get_front_slot(foes)
		if front == null or front.monster == null:
			break
		events.append({
			"type": "anim", "tar_user_id": front.actor.user_id, "tar_pos": front.pos,
			"power_name": "spoils", "src_user_id": actor.user_id, "src_pos": carrier.pos,
			"value": 1,
		})
		damage_slot(front, 1, events)
	return events


## Heal applies to Disease first: a healable Diseased unit loses Disease, then
## the heal's full value restores HP (even when Disease was the only change).
func heal_slot(slot: Model.Slot, value: int, events: Array) -> void:
	if slot == null or slot.monster == null:
		return
	if not slot.can_be_healed():
		return
	if eng._status().clear_disease_for_heal(slot):
		events.append({
			"type": "status_clear", "tar_user_id": slot.actor.user_id,
			"tar_pos": slot.pos, "power_name": Model.ST_DISEASED,
		})
	var healed := mini(value, int(slot.monster.get("hp", 1)) - slot.cur_hp)
	if healed > 0:
		slot.cur_hp += healed
		events.append({"type": "heal", "tar_user_id": slot.actor.user_id, "tar_pos": slot.pos, "value": healed})


## Deal damage to a slot: shield/mshield/armor layers, death, overkill-free
## (deck-wipeout has no hero to spill into), killer gains +1 crystal.
func damage_slot(slot: Model.Slot, damage: int, events: Array, src_slot: Model.Slot = null, damage_type: String = "others", armor_first: bool = false) -> int:
	if slot == null or slot.monster == null or slot.is_dead():
		return 0
	var tid: String = slot.actor.user_id
	var tpos: int = slot.pos
	var dealt := 0
	damage = int(eng._encounter().reduce_incoming_damage(slot, src_slot, damage_type, damage))

	# Hexed doubles incoming magic damage before Reflect and Mshield reduce it.
	if damage_type == "magic" and slot.has_power("hexed"):
		damage *= 2

	if damage_type == "magic":
		var reflect := slot.get_power_value("reflect")
		if reflect > 0 and src_slot != null:
			var reflected := mini(damage, reflect)
			if reflected > 0:
				events.append({"type": "anim", "tar_user_id": tid, "tar_pos": tpos, "power_name": "reflect", "src_user_id": src_slot.actor.user_id, "src_pos": src_slot.pos, "value": reflected})
				events.append({"type": "damage", "tar_user_id": src_slot.actor.user_id, "tar_pos": src_slot.pos, "value": reflected})
				damage_slot(src_slot, reflected, events, null, "magic")
				damage -= reflected
		damage = maxi(0, damage - slot.get_power_value("mshield"))
	elif damage_type == "melee" or damage_type == "ranged":
		damage = maxi(0, damage - slot.get_power_value("shield"))

	# Armor absorbs physical damage (breaker hits it 1.5x as hard).
	# armor_first lets scripted damage (Flame Wave) hit armor without enabling
	# shield or warding mitigation.
	if ((damage_type == "melee" or damage_type == "ranged") or armor_first) and slot.cur_ad > 0:
		var breaker := 0
		if src_slot != null:
			breaker = src_slot.get_power_value("breaker")
		var armor_dmg := damage
		if breaker > 0:
			armor_dmg = int(floor(armor_dmg * BREAKER_ARMOR_MULTIPLIER))
		var absorbed := mini(slot.cur_ad, armor_dmg)
		slot.cur_ad -= absorbed
		events.append({"type": "armor", "tar_user_id": tid, "tar_pos": tpos, "value": -absorbed})
		dealt += absorbed
		if slot.cur_ad <= 0:
			slot.clean_item()
			eng._status().refresh_demoralize_from(slot.actor)
		damage -= absorbed
		if damage <= 0:
			return dealt

	slot.cur_hp -= damage
	events.append({"type": "damage", "tar_user_id": tid, "tar_pos": tpos, "value": damage})
	dealt += damage

	if slot.is_dead():
		# Regenerate: survive at 1 hp once.
		if slot.has_power("regenerate") and not slot.used_regenerate:
			slot.used_regenerate = true
			slot.cur_hp = 1
			return dealt
		events.append({"type": "dead", "tar_user_id": tid, "tar_pos": tpos})
		slot.actor.battle_slot[slot.pos] = null
		slot.actor.compact_slots()
		slot.actor.dead_num += 1
		eng._status().refresh_demoralize_from(slot.actor)
		if src_slot != null:
			# Killer's spoils: +1 crystal.
			src_slot.actor.cur_crystal += 1
			events.append({"type": "crystal", "tar_user_id": src_slot.actor.user_id, "value": 1})
	return dealt


## Run one side's attack phase. Units deployed during its preparation can attack.
func run_attack_phase(actor: Model.Actor) -> void:
	var events: Array = []
	eng._status().prepare_attack_auras(actor)
	var attackers := collect_attackers(actor)
	if not attackers.is_empty():
		eng._push("cmd_battle_phase", {"user_id": actor.user_id})
	for attacker in attackers:
		if attacker.monster != null and not attacker.is_dead():
			slot_attack(attacker, events)
		if eng.is_over:
			break

	# Present the final hit before the result screen, even on a wipeout.
	if not events.is_empty():
		eng._push("cmd_battle_attack", {"event_list": events, "is_fight_stage": true})
	eng._status().advance_attack_statuses(actor)
	if not eng.is_over:
		eng.check_game_over()


func collect_attackers(actor: Model.Actor) -> Array:
	# Combat collects all living units, including those deployed this prep.
	var list: Array = []
	for slot in actor.battle_slot:
		if slot != null and slot.monster != null and not slot.is_dead():
			list.append(slot)
	return list


## One slot attacks with its powers (Lua SlotAttack): magic first (opposite
## slot, else front-most), then front melee (or reach), then back-row ranged
## (diagonal, with aggro/stealth rules). In deck-wipeout mode an
## attack with no blocker simply whiffs (no face damage).
func slot_attack(attacker: Model.Slot, events: Array) -> void:
	if attacker.monster == null or attacker.is_dead():
		return
	if not attacker.can_attack():
		return
	var defenders: Model.Actor = eng.enemy if attacker.actor == eng.own else eng.own
	if slot_attack_magic(attacker, defenders, events):
		return
	if slot_attack_melee(attacker, defenders, events):
		return
	slot_attack_ranged(attacker, defenders, events)


func strike_target(attacker: Model.Slot, target: Model.Slot, events: Array, attack_type: String, dmg: int) -> void:
	events.append({
		"type": "anim", "tar_user_id": target.actor.user_id, "tar_pos": target.pos,
		"power_name": attack_type, "src_user_id": attacker.actor.user_id,
		"src_pos": attacker.pos, "value": dmg,
	})
	damage_slot(target, dmg, events, attacker, attack_type)
	after_hit(attacker, target, events, attack_type, dmg)


func slot_attack_magic(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> bool:
	var magic := attacker.get_magic_strength()
	if magic <= 0 or attacker.is_silenced():
		return false
	var target = defenders.get_battle_card(attacker.pos)
	if target == null:
		target = get_front_slot(defenders)
	if target != null and target.monster != null:
		strike_target(attacker, target, events, "magic", magic)
	return true


func slot_attack_melee(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> bool:
	var has_melee := attacker.get_melee_strength() > 0
	var can_melee := attacker.pos == 0 or attacker.has_power("reach")
	if not has_melee or not can_melee:
		return false
	var target = defenders.get_battle_card(0)
	if target == null:
		target = get_front_slot(defenders)
	if target != null and target.monster != null:
		var dmg := attacker.get_melee_strength()
		strike_target(attacker, target, events, "melee", dmg)
		var killed: bool = target.monster != null and target.is_dead()
		if attacker.has_power("thrash"):
			melee_thrash(attacker, defenders, target, events)
		if attacker.has_power("trample") and attacker.pos == 0:
			melee_trample(attacker, defenders, events)
		if attacker.has_power("fear") and not killed:
			fear_swap(attacker, defenders, target, events)
		if killed and attacker.has_power("onslaught") and not attacker.used_onslaught:
			if attacker.monster != null and not attacker.is_dead():
				attacker.used_onslaught = true
				slot_attack_melee(attacker, defenders, events)
	return true


func melee_thrash(attacker: Model.Slot, defenders: Model.Actor, target: Model.Slot, events: Array) -> void:
	var backs: Array = defenders.battle_slot.slice(1).filter(func(slot): return slot != null and slot.monster != null)
	if backs.is_empty() or target.monster == null or target.is_dead():
		return
	var ts = backs[0]
	var tdmg := attacker.get_power_value("thrash")
	events.append({
		"type": "anim", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos,
		"power_name": "thrash", "src_user_id": attacker.actor.user_id,
		"src_pos": attacker.pos, "value": tdmg,
	})
	damage_slot(ts, tdmg, events, attacker, "melee")


func melee_trample(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> void:
	var tdmg := attacker.get_power_value("trample")
	for slot in defenders.battle_slot.slice(1):
		if slot == null or slot.monster == null:
			continue
		events.append({
			"type": "anim", "tar_user_id": slot.actor.user_id, "tar_pos": slot.pos,
			"power_name": "trample", "src_user_id": attacker.actor.user_id,
			"src_pos": attacker.pos, "value": tdmg,
		})
		damage_slot(slot, tdmg, events, attacker, "melee")


func slot_attack_ranged(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> void:
	var ranged := attacker.get_ranged_strength()
	if ranged <= 0 or attacker.pos == 0:
		return
	var diag := 2 if attacker.pos == 1 else 1
	var target = defenders.get_battle_card(diag)
	if target == null or target.monster == null:
		target = get_front_slot(defenders)
	if target == null or target.monster == null:
		return
	var aggros: Array = defenders.battle_slot.filter(func(slot): return slot != null and slot.monster != null and slot.has_power("aggro"))
	if not aggros.is_empty():
		target = aggros[0]
	if target.has_power("stealth") and target.pos != 0:
		target = get_front_slot(defenders)
	if target != null and target.monster != null:
		strike_target(attacker, target, events, "ranged", ranged)


func get_front_slot(actor: Model.Actor) -> Model.Slot:
	for slot in actor.battle_slot:
		if slot != null and slot.monster != null:
			return slot
	return null


## Reactive on-hit powers: thorns, counter, disease, disarm, drain crystal.
func after_hit(attacker: Model.Slot, target: Model.Slot, events: Array, attack_type: String, dmg: int) -> void:
	if target.monster == null or target.is_dead():
		# Drain crystal on kill.
		if target.monster != null and target.is_dead() and attacker.has_power("drain_crystal"):
			attacker.actor.cur_crystal += 1
			events.append({"type": "crystal", "tar_user_id": attacker.actor.user_id, "value": 1})
		return
	var target_cautious := target.is_cautious()

	if not target_cautious and target.has_power("thorns") and attack_type == "melee":
		var td := target.get_power_value("thorns")
		events.append({"type": "anim", "tar_user_id": attacker.actor.user_id, "tar_pos": attacker.pos, "power_name": "thorns", "src_user_id": target.actor.user_id, "src_pos": target.pos, "value": td})
		damage_slot(attacker, td, events, target, "melee")

	if not target_cautious and target.has_power("counter") and attack_type == "melee":
		if attacker.monster != null and not attacker.is_dead():
			var reflected := maxi(1, int(ceil(float(dmg) * COUNTER_DAMAGE_RATIO)))
			events.append({"type": "anim", "tar_user_id": attacker.actor.user_id, "tar_pos": attacker.pos, "power_name": "counter", "src_user_id": target.actor.user_id, "src_pos": target.pos, "value": reflected})
			damage_slot(attacker, reflected, events, target, "melee")

	if (attack_type == "melee" or attack_type == "ranged") and attacker.has_power("disease"):
		if eng._status().apply_disease(target):
			events.append({"type": "status", "tar_user_id": target.actor.user_id, "tar_pos": target.pos, "power_name": Model.ST_DISEASED, "round": 2, "value": 1})

	if attacker.has_power("disarm") and target.has_item():
		target.clean_item()
		eng._status().refresh_demoralize_from(target.actor)
		events.append({"type": "destroy", "tar_user_id": target.actor.user_id, "tar_pos": target.pos})
