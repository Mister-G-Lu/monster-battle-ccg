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
## Disease does not remove an already-active Demoralize. It prevents the source
## from activating Demoralize at its side's next attack phase; Heal/Heal All
## removes Disease first so the source can activate again.
func apply_disease(target_slot: Model.Slot) -> bool:
	if target_slot.has_power("immunity"):
		return false
	target_slot.set_status(Model.ST_DISEASED, 2, 1)
	return true


## Healing applies to Disease first: a healable Diseased slot loses Disease.
## Returns true when Disease was removed.
func clear_disease_for_heal(slot: Model.Slot) -> bool:
	if slot == null or not slot.can_be_healed() or not slot.is_diseased():
		return false
	slot.del_status(Model.ST_DISEASED)
	return true


## Rebuild already-active Demoralize after a source leaves or loses its item.
## Each target keeps only sources recorded when Demoralize activated, so units
## deployed after that activation stay clean. A Diseased source keeps its
## already-active contribution until its side's next attack phase.
func refresh_demoralize_from(source_actor: Model.Actor) -> void:
	var foes: Model.Actor = eng.enemy if source_actor == eng.own else eng.own
	var live_values: Dictionary = {}
	for source in source_actor.battle_slot:
		if source == null or source.monster == null or source.is_dead():
			continue
		if source.has_power("demoralize"):
			var value: int = source.get_power_value("demoralize")
			if value > 0:
				live_values[source.get_instance_id()] = value
	for foe in foes.battle_slot:
		if foe == null or foe.monster == null:
			continue
		var entry = foe.status_map.get(Model.ST_DEMORALIZED)
		if not (entry is Dictionary):
			continue
		var applied = entry.get("sources")
		if not (applied is Dictionary):
			continue
		var kept: Dictionary = {}
		var best := 0
		for source_id in applied:
			if live_values.has(source_id):
				var value := int(live_values[source_id])
				kept[source_id] = value
				best = maxi(best, value)
		if kept.is_empty():
			foe.del_status(Model.ST_DEMORALIZED)
		else:
			foe.status_map[Model.ST_DEMORALIZED] = {"round": 1, "value": best, "sources": kept}


## Record one Demoralize source on each current foe. A foe deployed later has
## no entry until the source side's next attack phase.
func _apply_demoralize_aura(foes: Model.Actor, source_slot: Model.Slot, value: int) -> void:
	var source_id: int = source_slot.get_instance_id()
	for foe in foes.battle_slot:
		if foe == null or foe.monster == null or foe.is_dead() or foe.has_power("immunity"):
			continue
		var sources: Dictionary = {}
		var entry = foe.status_map.get(Model.ST_DEMORALIZED)
		if entry is Dictionary and entry.get("sources") is Dictionary:
			sources = entry["sources"].duplicate()
		sources[source_id] = value
		var best := 0
		for applied_value in sources.values():
			best = maxi(best, int(applied_value))
		foe.status_map[Model.ST_DEMORALIZED] = {"round": 1, "value": best, "sources": sources}


## Recalculate foe-facing antimagic. Immunity blocks the effect on that foe.
func _apply_foe_aura(foes: Model.Actor, status: String, value: int) -> void:
	for foe in foes.battle_slot:
		if foe != null and foe.monster != null and not foe.is_dead() and not foe.has_power("immunity"):
			foe.set_status(status, 1, maxi(foe.get_status_value(status), value))


## Auras refresh before each attack phase. Rally and Demoralize activate only
## for the acting side and stay until that side's next attack phase, so units
## deployed since the enemy last attacked act before Demoralize applies.
## Antimagic, Charge and Cautious keep their per-phase refresh.
func prepare_attack_auras(attacking: Model.Actor) -> void:
	var defending: Model.Actor = eng.enemy if attacking == eng.own else eng.own
	for actor in [eng.own, eng.enemy]:
		for slot in actor.battle_slot:
			if slot == null:
				continue
			slot.used_onslaught = false
			for name in Model.PHASE_AURAS:
				slot.del_status(name)
	for slot in attacking.battle_slot:
		if slot != null:
			slot.del_status(Model.ST_RALLIED)
	for slot in defending.battle_slot:
		if slot != null:
			slot.del_status(Model.ST_DEMORALIZED)
	_apply_side_auras(attacking, defending, true)
	_apply_shared_auras(defending, attacking, false)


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


## Decay counts down at the start of its controller's preparation. When the
## count reaches zero, the item is removed and a destroy event is returned.
func tick_item_decay(actor: Model.Actor) -> Array:
	var events: Array = []
	for slot in actor.battle_slot:
		if slot == null or slot.item == null or slot.item_decay <= 0:
			continue
		slot.item_decay -= 1
		if slot.item_decay <= 0:
			slot.clean_item()
			refresh_demoralize_from(actor)
			events.append({"type": "destroy", "tar_user_id": actor.user_id, "tar_pos": slot.pos})
	return events


## Apply the acting side's Rally and Demoralize, then shared auras.
func _apply_side_auras(actor: Model.Actor, foes: Model.Actor, activate_charge: bool) -> void:
	for slot in actor.battle_slot:
		if slot == null or slot.monster == null or slot.is_dead():
			continue
		if slot.has_power("rally"):
			var v: int = slot.get_power_value("rally")
			for ally in actor.battle_slot:
				if ally != null and ally.monster != null and not ally.is_dead():
					ally.set_status(Model.ST_RALLIED, 1, maxi(ally.get_status_value(Model.ST_RALLIED), v))
		if slot.has_power("demoralize") and not slot.is_diseased():
			_apply_demoralize_aura(foes, slot, slot.get_power_value("demoralize"))
	_apply_shared_auras(actor, foes, activate_charge)


## Refresh Antimagic, Charge and Cautious for the given side.
func _apply_shared_auras(actor: Model.Actor, foes: Model.Actor, activate_charge: bool) -> void:
	# dup-ok: separate shared-aura pass over the same active slots as _apply_side_auras
	for slot in actor.battle_slot:
		if slot == null or slot.monster == null or slot.is_dead():
			continue
		if slot.has_power("antimagic"):
			_apply_foe_aura(foes, Model.ST_ANTIMAGICD, slot.get_power_value("antimagic"))
		if activate_charge and slot.has_power("charge") and not slot.used_charge:
			slot.used_charge = true
			var v: int = slot.get_power_value("charge")
			slot.set_status(Model.ST_CHARGED, 1, maxi(slot.get_status_value(Model.ST_CHARGED), v))
		if slot.has_power("cautious"):
			slot.set_status(Model.ST_CAUTIOUS, 1, 1)
