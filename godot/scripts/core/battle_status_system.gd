extends RefCounted

## Persistent status application, aura recalculation and duration expiry.
## The engine creates this collaborator per call and never caches it, so its
## strong engine reference stays acyclic. Use BattleEngine as the facade.

const Model = preload("res://scripts/core/battle_model.gd")

var eng = null


func _init(engine_ref) -> void:
	eng = engine_ref


## Apply the status-producing consume powers. Returns true when the power name
## belongs to this system, so the combat resolver can skip its control table.
func apply_status_power(name: String, value: int, target_slot: Model.Slot, caster_actor: Model.Actor, events: Array) -> bool:
	var tid: String = target_slot.actor.user_id
	var tpos: int = target_slot.pos
	match name:
		"entangle":
			if eng.rng.randi_range(1, 100) <= 50 and not target_slot.is_status(Model.ST_ENTANGLED):
				target_slot.set_status(Model.ST_ENTANGLED, 1, 1)
				events.append(eng._anim_event(caster_actor, tid, tpos, name, value))
				events.append({"type": "status", "tar_user_id": tid, "tar_pos": tpos, "power_name": Model.ST_ENTANGLED, "round": 1, "value": 1})
			return true
		"silence":
			for ts in eng._all_slots(target_slot.actor):
				if not ts.has_power("immunity"):
					ts.set_status(Model.ST_SILENCED, 1, 1)
					events.append({"type": "status", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": Model.ST_SILENCED, "round": 1, "value": 1})
			return true
		"disease":
			if apply_disease(target_slot):
				events.append({"type": "status", "tar_user_id": tid, "tar_pos": tpos, "power_name": Model.ST_DISEASED, "round": 2, "value": 1})
			return true
		"disease_all":
			for ts in eng._all_slots(target_slot.actor):
				if apply_disease(ts):
					events.append({"type": "status", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": Model.ST_DISEASED, "round": 2, "value": 1})
			return true
	return false


## Disease lasts through two owner attack phases; immunity blocks application.
func apply_disease(target_slot: Model.Slot) -> bool:
	if target_slot.has_power("immunity"):
		return false
	target_slot.set_status(Model.ST_DISEASED, 2, 1)
	return true


## Recalculate auras immediately before each side attacks.
func _apply_foe_aura(foes: Model.Actor, status: String, value: int) -> void:
	for foe in foes.battle_slot:
		if foe != null and foe.monster != null and not foe.has_power("immunity"):
			foe.set_status(status, 1, maxi(foe.get_status_value(status), value))


func prepare_attack_auras(attacking: Model.Actor) -> void:
	for actor in [eng.own, eng.enemy]:
		for slot in actor.battle_slot:
			if slot == null:
				continue
			slot.used_onslaught = false
			for name in Model.ROUND_BUFFS:
				slot.del_status(name)
	apply_auras(eng.own, eng.enemy, attacking == eng.own)
	apply_auras(eng.enemy, eng.own, attacking == eng.enemy)


## A status lasts through its owner's next attack opportunity.
func advance_attack_statuses(actor: Model.Actor) -> void:
	for slot in actor.battle_slot:
		if slot == null:
			continue
		var expired: Array = []
		for name in slot.status_map:
			if name in Model.ROUND_BUFFS:
				continue
			var status: Dictionary = slot.status_map[name]
			status["round"] = int(status.get("round", 1)) - 1
			if int(status["round"]) <= 0:
				expired.append(name)
		for name in expired:
			slot.status_map.erase(name)


## Recompute round-buff statuses (rally, demoralize, antimagic, charge, cautious).
func apply_auras(actor: Model.Actor, foes: Model.Actor, activate_charge: bool = true) -> void:
	for slot in actor.battle_slot:
		if slot == null or slot.monster == null:
			continue
		if slot.has_power("rally"):
			var v: int = slot.get_power_value("rally")
			for ally in actor.battle_slot:
				if ally != null and ally.monster != null:
					ally.set_status(Model.ST_RALLIED, 1, maxi(ally.get_status_value(Model.ST_RALLIED), v))
		if slot.has_power("demoralize"):
			_apply_foe_aura(foes, Model.ST_DEMORALIZED, slot.get_power_value("demoralize"))
		if slot.has_power("antimagic"):
			_apply_foe_aura(foes, Model.ST_ANTIMAGICD, slot.get_power_value("antimagic"))
		if activate_charge and slot.has_power("charge") and not slot.used_charge:
			slot.used_charge = true
			var v: int = slot.get_power_value("charge")
			slot.set_status(Model.ST_CHARGED, 1, maxi(slot.get_status_value(Model.ST_CHARGED), v))
		if slot.has_power("cautious"):
			slot.set_status(Model.ST_CAUTIOUS, 1, 1)
