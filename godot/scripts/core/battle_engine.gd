extends RefCounted

## Single-player battle engine — port of src/manager/offline_battle.lua onto
## the deck-wipeout win condition (a side loses when it has zero monsters
## left in hand, draw pile, and board).
##
## Design contract (same as the Lua engine and docs/NEW_GAME_FRAMEWORK.md):
##   * the engine is a plain object: no scene tree, no wall clock, no tweens;
##   * every mutation happens inside a handle_* call, which appends the same
##     cmd_battle_* command stream the UI animates (take_commands());
##   * randomness comes from one seeded RandomNumberGenerator, so the same
##     seed + action list always replays to the same command log.
##
## Positions are 0-based: battle slot 0 is the front engagement slot, 1/2
## are the back-row support slots; hand positions are 0..3.

const Model = preload("res://scripts/core/battle_model.gd")

const MAX_ROUNDS := 50
const HAND_SIZE := Model.HAND_SIZE
const SLOT_COUNT := Model.SLOT_COUNT

## Sacrifice (immolation) crystal gain by card type — CARD_IMMOLATION_CRYSTAL.
const IMMOLATION := {"monster": 2, "armor": 1, "equip": 1, "consume": 1, "battle": 1}

## Card kinds: "all" flag (bit 6 = 64) lets an equip attach to any monster.
const KIND_ALL_FLAG := 1 << 6

var cards: Dictionary = {}
var opts: Dictionary = {}
var rng := RandomNumberGenerator.new()

var battle_id: String = "offline"
var round: int = 0
var is_over: bool = false
var win_user_id: String = ""
var own: Model.Actor
var enemy: Model.Actor
var enemy_power: Dictionary = {}

var emitted: Array = []


func _init(card_defs: Dictionary, battle_opts: Dictionary, seed_value: int) -> void:
	cards = card_defs
	opts = battle_opts
	rng.seed = seed_value
	battle_id = str(opts.get("battle_id", "offline"))
	enemy_power = opts.get("enemy_power", {}) if opts.get("enemy_power", {}) is Dictionary else {}
	own = Model.Actor.new()
	own.user_id = str(opts.get("own_user_id", "player"))
	own.user_name = str(opts.get("own_name", "You"))
	enemy = Model.Actor.new()
	enemy.user_id = "enemy"
	enemy.user_name = str(opts.get("enemy_name", "Enemy"))
	enemy.is_ai = true
	_load_actor(own, opts.get("player_deck", {}), "player")
	_load_actor(enemy, opts.get("enemy_deck", {}), "enemy")
	own.strength = _calc_strength(own)
	enemy.strength = _calc_strength(enemy)
	enemy.arena_level = int(opts.get("enemy_arena_level", 1))


## ---------------------------------------------------------------- commands

func take_commands() -> Array:
	var out: Array = emitted.duplicate(true)
	emitted.clear()
	return out


func _push(name: String, data: Dictionary) -> void:
	emitted.append({"cmd": name, "data": data})


## ------------------------------------------------------------------- flow

func start() -> void:
	round = 1
	own.cur_crystal = 1
	enemy.cur_crystal = 1
	_push("cmd_battle_start", {
		"battle_id": battle_id,
		"battle_type": str(opts.get("battle_type", "pve")),
		"battle_object_type": str(opts.get("battle_object_type", "pve")),
		"title": str(opts.get("title", "Battle")),
	})
	_push("cmd_battle_init", {
		"first_actor": own.user_id,
		"player1": _build_actor_message(own),
		"player2": _build_actor_message(enemy),
	})
	_push("cmd_battle_round", {"round": round})
	_begin_prep(own.user_id)


func _begin_prep(user_id: String) -> void:
	var actor := own if user_id == own.user_id else enemy
	actor.is_sacrifice = true
	_push("cmd_battle_prepa", {
		"user_id": actor.user_id,
		"sync_crystal": actor.cur_crystal,
		"is_sacrifice": true,
	})


## Win/loss: deck wipeout. A side loses the moment it has zero monsters
## anywhere (hand + draw pile + board). Checked in the Lua order: the
## player's wipeout is evaluated first.
func check_game_over() -> bool:
	if is_over:
		return true
	if own.get_monster_total() <= 0:
		_finish("enemy")
		return true
	if enemy.get_monster_total() <= 0:
		_finish(own.user_id)
		return true
	return false


func _finish(winner: String) -> void:
	is_over = true
	win_user_id = winner
	_push("cmd_battle_over", {
		"win_user_id": winner,
		"reward_info": {},
		"mvp_card_info": {},
	})


## ------------------------------------------------------- player requests

## Deploy / equip / consume a hand card. Returns "" or a Lua error code.
func handle_move(req: Dictionary) -> String:
	if is_over:
		return "battle_is_null"
	var src_pos := int(req.get("src_pos", -1))
	var is_enemy := bool(req.get("is_enemy", false))
	var target_pos := int(req.get("target_pos", -1))
	var actor := own
	var card = actor.get_hand_card(src_pos)
	if card == null:
		return "battle_deploy_hand_null"
	if actor.cur_crystal < int(card.get("cost", 0)):
		return "battle_crystal_not_enough"
	if target_pos < 0 or target_pos >= SLOT_COUNT:
		return "battle_deploy_slot_full"

	var card_type := str(card.get("type", ""))
	if card_type == "monster":
		var allow_pos := actor.get_cur_monster_slot_pos()
		if allow_pos < 0 or target_pos > allow_pos:
			return "battle_deploy_slot_full"
		_deploy_monster(actor, card, target_pos)
		actor.cur_crystal -= int(card.get("cost", 0))
		var new_card = actor.draw_card("monster")
		actor.set_hand_card(src_pos, new_card)
		_push("cmd_battle_move", {
			"src_user_id": actor.user_id,
			"src_hand_pos": src_pos,
			"desc_user_id": actor.user_id,
			"desc_slot_pos": target_pos,
			"sync_crystal": actor.cur_crystal,
			"new_card": new_card,
		})
		return ""

	if card_type == "equip" or card_type == "armor":
		var target_slot = enemy.get_battle_card(target_pos) if is_enemy else actor.get_battle_card(target_pos)
		if target_slot == null or target_slot.monster == null:
			return "equip_target_card_is_null"
		var kind := int(card.get("kind", 0))
		if (kind & KIND_ALL_FLAG) == 0:
			var monster_kind := int(target_slot.monster.get("kind", 0))
			if (monster_kind & kind) != kind:
				return "battle_monster_kind_not_match"
		_equip_item(target_slot, card)
		actor.cur_crystal -= int(card.get("cost", 0))
		var new_item = actor.draw_card("item")
		actor.set_hand_card(src_pos, new_item)
		_push("cmd_battle_move", {
			"src_user_id": actor.user_id,
			"src_hand_pos": src_pos,
			"desc_user_id": target_slot.actor.user_id,
			"desc_slot_pos": target_slot.pos,
			"sync_crystal": actor.cur_crystal,
			"new_card": new_item,
		})
		return ""

	if card_type == "consume":
		var power_list: Array = card.get("power_list", [])
		# Client-side DoHandCard gating: the first power (in list order) that
		# matches the chosen side decides, and a lone crystal power is not a
		# spell — it is sacrifice fuel ("extra_crystal_use_desc").
		var power_count := 0
		var is_crystal_power := false
		var can_use := false
		for power in power_list:
			if power is not Dictionary:
				continue
			power_count += 1
			var pname := str(power.get("name", ""))
			if pname == "crystal":
				is_crystal_power = true
			var ptarget := str(power.get("target_type", ""))
			if (ptarget == "enemy" and is_enemy) or (ptarget == "own" and not is_enemy) or ptarget == "all":
				can_use = true
				break
		if is_crystal_power and power_count == 1:
			return "extra_crystal_use_desc"
		if not can_use:
			return "battle_consume_deploy_target_fail"
		var target_slot = enemy.get_battle_card(target_pos) if is_enemy else actor.get_battle_card(target_pos)
		if target_slot == null or target_slot.monster == null:
			return "battle_consume_deploy_target_fail"
		if target_slot.has_power("immunity"):
			return "battle_immunity_consume_card"
		var effects := _apply_card_powers(card, target_slot, actor, target_slot.actor.user_id)
		actor.cur_crystal -= int(card.get("cost", 0))
		var new_spell = actor.draw_card("item")
		actor.set_hand_card(src_pos, new_spell)
		_push("cmd_battle_move", {
			"src_user_id": actor.user_id,
			"src_hand_pos": src_pos,
			"desc_user_id": target_slot.actor.user_id,
			"desc_slot_pos": target_slot.pos,
			"sync_crystal": actor.cur_crystal,
			"new_card": new_spell,
		})
		if not effects.is_empty():
			_push("cmd_battle_attack", {"event_list": effects, "is_fight_stage": false})
		check_game_over()
		return ""
	return "battle_deploy_hand_null"


## Sacrifice (immolation): discard a hand card or a board monster for
## crystal. Once per prep phase (actor.is_sacrifice).
func handle_sacrifice(req: Dictionary) -> String:
	if is_over:
		return "battle_is_null"
	if not own.is_sacrifice:
		return "sacrifice_error"
	var is_hand := bool(req.get("is_hand", true))
	var pos := int(req.get("pos", -1))
	var actor := own
	var discard_info_list: Array = []
	var crystal_gain := 0

	if is_hand:
		var card = actor.get_hand_card(pos)
		if card == null:
			return "battle_deploy_hand_null"
		crystal_gain = int(IMMOLATION.get(str(card.get("type", "")), 1))
		for power in card.get("power_list", []):
			if power is Dictionary and str(power.get("name", "")) == "crystal":
				crystal_gain += int(power.get("value", 0))
		var new_card = actor.draw_card(str(card.get("type", "")))
		actor.set_hand_card(pos, new_card)
		discard_info_list.append({"is_hand": true, "pos": pos, "new_card": new_card})
	else:
		var slot = actor.get_battle_card(pos)
		if slot == null:
			return "battle_slot_null"
		crystal_gain = int(IMMOLATION.get("battle", 1))
		discard_info_list.append({"is_hand": false, "pos": pos, "new_card": null})
		actor.battle_slot[pos] = null
		actor.compact_slots()

	actor.cur_crystal += crystal_gain
	actor.is_sacrifice = false
	_push("cmd_battle_discard", {
		"src_user_id": actor.user_id,
		"discard_info_list": discard_info_list,
		"sync_crystal": actor.cur_crystal,
		"effect_list": [],
		"is_sacrifice": false,
	})
	check_game_over()
	return ""


## End the player's turn: enemy prep + scripted power + AI, then combat,
## then the next round begins.
func handle_attack() -> String:
	if is_over:
		return "battle_is_null"
	if check_game_over():
		return ""
	if round >= MAX_ROUNDS:
		# Long wars are decided by whoever still holds more monsters.
		if own.get_monster_total() >= enemy.get_monster_total():
			_finish(own.user_id)
		else:
			_finish("enemy")
		return ""
	enemy.is_sacrifice = true
	_push("cmd_battle_prepa", {
		"user_id": enemy.user_id,
		"sync_crystal": enemy.cur_crystal,
		"is_sacrifice": true,
	})
	_fire_enemy_power()
	if check_game_over():
		return ""
	_ai_do_prep()
	_run_combat()
	if is_over:
		return ""
	round += 1
	own.cur_crystal += 1
	enemy.cur_crystal += 1
	_push("cmd_battle_round", {"round": round})
	_begin_prep(own.user_id)
	return ""


func handle_surrender() -> String:
	if is_over:
		return "battle_is_null"
	_finish("enemy")
	return ""


## ------------------------------------------------------------ targeting UI

## Whether the hand card can be played at all (crystal + a legal target
## exists). Mirrors Lua IsOperation.
func can_play(hand_pos: int) -> bool:
	var card = own.get_hand_card(hand_pos)
	if card == null:
		return false
	if own.cur_crystal < int(card.get("cost", 0)):
		return false
	var card_type := str(card.get("type", ""))
	if card_type == "monster":
		return own.get_cur_monster_slot_pos() >= 0
	if card_type == "consume":
		var power_list: Array = card.get("power_list", [])
		if power_list.is_empty():
			return false
		if power_list.size() == 1 and str(power_list[0].get("name", "")) == "crystal":
			return false
		for slot in own.battle_slot + enemy.battle_slot:
			if slot != null and slot.monster != null:
				return true
		return false
	# equips need one own monster
	for slot in own.battle_slot:
		if slot != null and slot.monster != null:
			return true
	return false


## Legal drop targets for a hand card: {"own": [...], "enemy": [...]}.
## Mirrors Lua GetPlaceSlotPos (monster: 0..first-empty inclusive).
func get_place_slots(hand_pos: int) -> Dictionary:
	var result := {"own": [], "enemy": []}
	if not can_play(hand_pos):
		return result
	var card = own.get_hand_card(hand_pos)
	if card == null:
		return result
	var card_type := str(card.get("type", ""))
	if card_type == "monster":
		var allow := own.get_cur_monster_slot_pos()
		for i in range(allow + 1):
			result["own"].append(i)
	elif card_type == "consume":
		var power_list: Array = card.get("power_list", [])
		if power_list.is_empty():
			return result
		var target_type := str(power_list[0].get("target_type", ""))
		if target_type == "enemy" or target_type == "all":
			for i in range(SLOT_COUNT):
				var slot = enemy.battle_slot[i]
				if slot != null and slot.monster != null:
					result["enemy"].append(i)
		if target_type == "own" or target_type == "all":
			for i in range(SLOT_COUNT):
				var slot = own.battle_slot[i]
				if slot != null and slot.monster != null:
					result["own"].append(i)
	else:  # equip / armor: own monsters the kind matches
		var kind := int(card.get("kind", 0))
		for i in range(SLOT_COUNT):
			var slot = own.battle_slot[i]
			if slot == null or slot.monster == null:
				continue
			if (kind & KIND_ALL_FLAG) != 0 or (int(slot.monster.get("kind", 0)) & kind) == kind:
				result["own"].append(i)
	return result


## -------------------------------------------------------- deployment utils

## Deploy a monster, shifting an occupied target's residents right (Lua
## DeployMonster). Slots stay left-filled: the caller guarantees
## target_pos <= first empty slot.
func _deploy_monster(actor: Model.Actor, card: Dictionary, target_pos: int) -> void:
	var existing = actor.battle_slot[target_pos]
	if existing != null and existing.monster != null:
		for i in range(SLOT_COUNT - 2, target_pos - 1, -1):
			if actor.battle_slot[i] != null:
				actor.battle_slot[i].pos = i + 1
				actor.battle_slot[i + 1] = actor.battle_slot[i]
				actor.battle_slot[i] = null
	var slot = Model.Slot.new()
	slot.actor = actor
	slot.pos = target_pos
	slot.set_monster(card)
	actor.battle_slot[target_pos] = slot


func _equip_item(slot: Model.Slot, card: Dictionary) -> void:
	slot.set_item(card)


# =========================================================== card powers ====

## Apply a consume card's powers to a target slot; returns the event list
## (Lua ApplyCardPowers).
func _apply_card_powers(card: Dictionary, target_slot: Model.Slot, caster_actor: Model.Actor, _target_user_id: String) -> Array:
	var events: Array = []
	var power_list: Array = card.get("power_list", [])
	for power in power_list:
		if power is not Dictionary:
			continue
		var name := str(power.get("name", ""))
		var value := int(power.get("value", 0))
		var tid: String = target_slot.actor.user_id
		var tpos: int = target_slot.pos
		match name:
			"damage":
				events.append({"type": "anim", "tar_user_id": tid, "tar_pos": tpos, "power_name": name, "src_user_id": caster_actor.user_id, "src_pos": 0, "value": value})
				events.append({"type": "damage", "tar_user_id": tid, "tar_pos": tpos, "value": value})
				_damage_slot(target_slot, value, events)
			"damage_all":
				# Hits every unit on the anchored side. (The Lua engine calls
				# GetAllEnemySlots here, which — because offensive AoE anchors
				# on an enemy slot — returns the CASTER's own board: a latent
				# self-hit bug. heal_all already uses the anchor's side, so we
				# port the design intent, not the bug.)
				for ts in _all_slots(target_slot.actor):
					events.append({"type": "anim", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": name, "src_user_id": caster_actor.user_id, "src_pos": 0, "value": value})
					events.append({"type": "damage", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "value": value})
					_damage_slot(ts, value, events)
			"heal":
				events.append({"type": "anim", "tar_user_id": tid, "tar_pos": tpos, "power_name": name, "src_user_id": caster_actor.user_id, "src_pos": 0, "value": value})
				_heal_slot(target_slot, value, events)
			"heal_all":
				for ts in _all_slots(target_slot.actor):
					events.append({"type": "anim", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": name, "src_user_id": caster_actor.user_id, "src_pos": 0, "value": value})
					_heal_slot(ts, value, events)
			"entangle":
				if rng.randi_range(1, 100) <= 50 and not target_slot.is_status(Model.ST_ENTANGLED):
					target_slot.set_status(Model.ST_ENTANGLED, 1, 1)
					events.append({"type": "anim", "tar_user_id": tid, "tar_pos": tpos, "power_name": name, "src_user_id": caster_actor.user_id, "src_pos": 0, "value": value})
					events.append({"type": "status", "tar_user_id": tid, "tar_pos": tpos, "power_name": Model.ST_ENTANGLED, "round": 1, "value": 1})
			"silence":
				# Same anchor-side semantics as damage_all (see note there).
				for ts in _all_slots(target_slot.actor):
					if not ts.has_power("immunity"):
						ts.set_status(Model.ST_SILENCED, 1, 1)
						events.append({"type": "status", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": Model.ST_SILENCED, "round": 1, "value": 1})
			"chance":
				# Random victim among the anchored side (see damage_all note).
				var targets := _all_slots(target_slot.actor)
				if not targets.is_empty():
					var ts = targets[rng.randi_range(0, targets.size() - 1)]
					var dmg := maxi(1, int(floor(value * (0.7 + rng.randf() * 0.6))))
					events.append({"type": "anim", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": name, "src_user_id": caster_actor.user_id, "src_pos": 0, "value": dmg})
					events.append({"type": "damage", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "value": dmg})
					_damage_slot(ts, dmg, events)
			"crystal", "draft":
				caster_actor.cur_crystal += value
				events.append({"type": "crystal", "tar_user_id": caster_actor.user_id, "value": value})
			"swap":
				# Swap the front enemy slot with a random back-row slot.
				var act = target_slot.actor
				var front = act.get_battle_card(0)
				var back_candidates: Array = []
				for i in range(1, SLOT_COUNT):
					var s = act.get_battle_card(i)
					if s != null:
						back_candidates.append(s)
				if front != null and not back_candidates.is_empty():
					var back = back_candidates[rng.randi_range(0, back_candidates.size() - 1)]
					var back_pos: int = back.pos
					act.battle_slot[0] = act.battle_slot[back_pos]
					act.battle_slot[back_pos] = front
					act.battle_slot[0].pos = 0
					act.battle_slot[back_pos].pos = back_pos
					events.append({"type": "swap", "tar_user_id": act.user_id, "src_pos": 0, "tar_pos": back_pos})
			"destroy":
				if target_slot.cur_ad > 0:
					target_slot.cur_ad = 0
					target_slot.clean_item()
					events.append({"type": "destroy", "tar_user_id": tid, "tar_pos": tpos})
			"unsummon":
				var act = target_slot.actor
				act.battle_slot[target_slot.pos] = null
				act.compact_slots()
				if target_slot.monster != null:
					act.monster_card.append(target_slot.monster)
				events.append({"type": "unsummon", "tar_user_id": tid, "tar_pos": tpos})
			"disarm":
				if target_slot.cur_ad > 0:
					target_slot.clean_item()
					events.append({"type": "destroy", "tar_user_id": tid, "tar_pos": tpos})
			"boost", "armor":
				target_slot.cur_ad += value
				events.append({"type": "armor", "tar_user_id": tid, "tar_pos": tpos, "value": value})
	return events


func _all_slots(actor: Model.Actor) -> Array:
	var list: Array = []
	for slot in actor.battle_slot:
		if slot != null:
			list.append(slot)
	return list


func _heal_slot(slot: Model.Slot, value: int, events: Array) -> void:
	if slot == null or slot.monster == null:
		return
	var healed := mini(value, int(slot.monster.get("hp", 1)) - slot.cur_hp)
	if healed > 0:
		slot.cur_hp += healed
		events.append({"type": "heal", "tar_user_id": slot.actor.user_id, "tar_pos": slot.pos, "value": healed})


## Deal damage to a slot: shield/mshield/armor layers, death, overkill-free
## (deck-wipeout has no hero to spill into), killer gains +1 crystal.
func _damage_slot(slot: Model.Slot, damage: int, events: Array, src_slot: Model.Slot = null, damage_type: String = "others") -> int:
	if slot == null or slot.monster == null or slot.is_dead():
		return 0
	var tid: String = slot.actor.user_id
	var tpos: int = slot.pos
	var dealt := 0

	if damage_type == "magic":
		var reflect := slot.get_power_value("reflect")
		if reflect > 0 and rng.randi_range(1, 100) <= 75 and src_slot != null:
			events.append({"type": "anim", "tar_user_id": tid, "tar_pos": tpos, "power_name": "reflect", "src_user_id": src_slot.actor.user_id, "src_pos": src_slot.pos, "value": damage})
			events.append({"type": "damage", "tar_user_id": src_slot.actor.user_id, "tar_pos": src_slot.pos, "value": damage})
			_damage_slot(src_slot, damage, events, null, "magic")
			return damage
		damage = maxi(0, damage - slot.get_power_value("mshield"))
	elif damage_type == "melee" or damage_type == "ranged":
		damage = maxi(0, damage - slot.get_power_value("shield"))

	# Armor absorbs physical damage (breaker hits it 1.5x as hard).
	if (damage_type == "melee" or damage_type == "ranged") and slot.cur_ad > 0:
		var breaker := 0
		if src_slot != null:
			breaker = src_slot.get_power_value("breaker")
		var armor_dmg := damage
		if breaker > 0:
			armor_dmg = int(floor(armor_dmg * 1.5))
		var absorbed := mini(slot.cur_ad, armor_dmg)
		slot.cur_ad -= absorbed
		events.append({"type": "armor", "tar_user_id": tid, "tar_pos": tpos, "value": -absorbed})
		dealt += absorbed
		if slot.cur_ad <= 0:
			slot.clean_item()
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
		if src_slot != null:
			# Killer's spoils: +1 crystal.
			src_slot.actor.cur_crystal += 1
			events.append({"type": "crystal", "tar_user_id": src_slot.actor.user_id, "value": 1})
	return dealt


# ================================================================= combat ===

## Run one combat pass: round-start buffs, then every ready attacker in
## snapshot order (player side first), then the wipeout check.
func _run_combat() -> void:
	var events: Array = []
	_apply_round_start_powers()

	var own_list := _collect_attackers(own)
	var enemy_list := _collect_attackers(enemy)

	for attacker in own_list:
		if attacker.monster != null and not attacker.is_dead():
			_slot_attack(attacker, events)
		if is_over:
			break
	for attacker in enemy_list:
		if attacker.monster != null and not attacker.is_dead():
			_slot_attack(attacker, events)
		if is_over:
			break

	if not is_over:
		check_game_over()

	if not events.is_empty() and not is_over:
		_push("cmd_battle_attack", {"event_list": events, "is_fight_stage": true})


func _collect_attackers(actor: Model.Actor) -> Array:
	var list: Array = []
	for slot in actor.battle_slot:
		if slot != null and slot.monster != null and not slot.is_dead():
			list.append(slot)
	return list


## One slot attacks with its powers (Lua SlotAttack): magic first (opposite
## slot, else front-most), then front melee (or reach), then back-row ranged
## (diagonal, with aggro/stealth/armor-block rules). In deck-wipeout mode an
## attack with no blocker simply whiffs (no face damage).
func _slot_attack(attacker: Model.Slot, events: Array) -> void:
	if attacker.monster == null or attacker.is_dead():
		return
	if not attacker.can_attack():
		return
	var defenders := enemy if attacker.actor == own else own

	var magic := attacker.get_magic_strength()
	if magic > 0 and not attacker.is_silenced():
		var target = defenders.get_battle_card(attacker.pos)
		if target == null:
			target = _get_front_slot(defenders)
		if target != null and target.monster != null:
			events.append({"type": "anim", "tar_user_id": target.actor.user_id, "tar_pos": target.pos, "power_name": "magic", "src_user_id": attacker.actor.user_id, "src_pos": attacker.pos, "value": magic})
			_damage_slot(target, magic, events, attacker, "magic")
			_after_hit(attacker, target, events, "magic", magic)
		return

	var has_melee := attacker.get_melee_strength() > 0
	var can_melee := attacker.pos == 0 or attacker.has_power("reach")
	if has_melee and can_melee:
		var target = defenders.get_battle_card(0)
		if target == null:
			target = _get_front_slot(defenders)
		if target != null and target.monster != null:
			var dmg := attacker.get_melee_strength()
			events.append({"type": "anim", "tar_user_id": target.actor.user_id, "tar_pos": target.pos, "power_name": "melee", "src_user_id": attacker.actor.user_id, "src_pos": attacker.pos, "value": dmg})
			_damage_slot(target, dmg, events, attacker, "melee")
			_after_hit(attacker, target, events, "melee", dmg)
			# Thrash: follow-up hit on a random back-row enemy.
			if attacker.has_power("thrash"):
				var backs: Array = []
				for i in range(1, SLOT_COUNT):
					var s = defenders.battle_slot[i]
					if s != null and s.monster != null:
						backs.append(s)
				if not backs.is_empty() and target.monster != null and not target.is_dead():
					var ts = backs[rng.randi_range(0, backs.size() - 1)]
					var tdmg := attacker.get_power_value("thrash")
					events.append({"type": "anim", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": "thrash", "src_user_id": attacker.actor.user_id, "src_pos": attacker.pos, "value": tdmg})
					_damage_slot(ts, tdmg, events, attacker, "melee")
			# Trample: every back-row enemy after the front hit.
			if attacker.has_power("trample") and attacker.pos == 0:
				var tdmg := attacker.get_power_value("trample")
				for i in range(1, SLOT_COUNT):
					var s = defenders.battle_slot[i]
					if s != null and s.monster != null:
						events.append({"type": "anim", "tar_user_id": s.actor.user_id, "tar_pos": s.pos, "power_name": "trample", "src_user_id": attacker.actor.user_id, "src_pos": attacker.pos, "value": tdmg})
						_damage_slot(s, tdmg, events, attacker, "melee")
		return

	var ranged := attacker.get_ranged_strength()
	if ranged > 0 and attacker.pos != 0:
		var diag := 2 if attacker.pos == 1 else 1
		var target = defenders.get_battle_card(diag)
		if target == null or target.monster == null:
			target = _get_front_slot(defenders)
		if target != null and target.monster != null:
			# Aggro (taunt) redirects ranged fire.
			var aggros: Array = []
			for slot in defenders.battle_slot:
				if slot != null and slot.monster != null and slot.has_power("aggro"):
					aggros.append(slot)
			if not aggros.is_empty():
				target = aggros[rng.randi_range(0, aggros.size() - 1)]
			# Stealth: back-row stealth cannot be targeted by ranged.
			if target.has_power("stealth") and target.pos != 0:
				target = _get_front_slot(defenders)
			if target != null and target.monster != null:
				var dmg := attacker.get_ranged_strength()
				var blocked := false
				if (
					target.cur_ad > 0
					and rng.randi_range(1, 100) <= 25
					and not attacker.has_power("breaker")
				):
					blocked = true
					events.append({"type": "armor_block", "tar_user_id": target.actor.user_id, "tar_pos": target.pos})
				if not blocked:
					events.append({"type": "anim", "tar_user_id": target.actor.user_id, "tar_pos": target.pos, "power_name": "ranged", "src_user_id": attacker.actor.user_id, "src_pos": attacker.pos, "value": dmg})
					_damage_slot(target, dmg, events, attacker, "ranged")
					_after_hit(attacker, target, events, "ranged", dmg)
		return


func _get_front_slot(actor: Model.Actor) -> Model.Slot:
	for slot in actor.battle_slot:
		if slot != null and slot.monster != null:
			return slot
	return null


## Reactive on-hit powers: thorns, counter, disease, disarm, drain crystal.
func _after_hit(attacker: Model.Slot, target: Model.Slot, events: Array, attack_type: String, dmg: int) -> void:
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
		_damage_slot(attacker, td, events, target, "melee")

	if not target_cautious and target.has_power("counter") and attack_type == "melee":
		if rng.randi_range(1, 100) <= 50 and attacker.monster != null and not attacker.is_dead():
			events.append({"type": "anim", "tar_user_id": attacker.actor.user_id, "tar_pos": attacker.pos, "power_name": "counter", "src_user_id": target.actor.user_id, "src_pos": target.pos, "value": dmg})
			_damage_slot(attacker, dmg, events, target, "melee")

	if (attack_type == "melee" or attack_type == "ranged") and attacker.has_power("disease"):
		if not target.has_power("immunity"):
			target.set_status(Model.ST_DISEASED, 2, 1)
			events.append({"type": "status", "tar_user_id": target.actor.user_id, "tar_pos": target.pos, "power_name": Model.ST_DISEASED, "round": 2, "value": 1})

	if attacker.has_power("disarm") and target.cur_ad > 0:
		target.clean_item()
		events.append({"type": "destroy", "tar_user_id": target.actor.user_id, "tar_pos": target.pos})


## Round-start: expire temporary buffs, tick persistent statuses, re-apply
## aura powers (rally / demoralize / antimagic / charge / cautious).
func _apply_round_start_powers() -> void:
	for actor in [own, enemy]:
		for slot in actor.battle_slot:
			if slot == null:
				continue
			for name in Model.ROUND_BUFFS:
				slot.del_status(name)
			var expired: Array = []
			for name in slot.status_map:
				var status: Dictionary = slot.status_map[name]
				status["round"] = int(status.get("round", 1)) - 1
				if int(status["round"]) <= 0:
					expired.append(name)
			for name in expired:
				slot.status_map.erase(name)
	_apply_auras(own, enemy)
	_apply_auras(enemy, own)


func _apply_auras(actor: Model.Actor, foes: Model.Actor) -> void:
	for slot in actor.battle_slot:
		if slot == null or slot.monster == null:
			continue
		if slot.has_power("rally"):
			var v: int = slot.get_power_value("rally")
			for ally in actor.battle_slot:
				if ally != null and ally.monster != null:
					ally.set_status(Model.ST_RALLIED, 1, maxi(ally.get_status_value(Model.ST_RALLIED), v))
		if slot.has_power("demoralize"):
			var v: int = slot.get_power_value("demoralize")
			for foe in foes.battle_slot:
				if foe != null and foe.monster != null and not foe.has_power("immunity"):
					foe.set_status(Model.ST_DEMORALIZED, 1, maxi(foe.get_status_value(Model.ST_DEMORALIZED), v))
		if slot.has_power("antimagic"):
			var v: int = slot.get_power_value("antimagic")
			for foe in foes.battle_slot:
				if foe != null and foe.monster != null and not foe.has_power("immunity"):
					foe.set_status(Model.ST_ANTIMAGICD, 1, maxi(foe.get_status_value(Model.ST_ANTIMAGICD), v))
		if slot.has_power("charge") and not slot.used_charge:
			slot.used_charge = true
			var v: int = slot.get_power_value("charge")
			slot.set_status(Model.ST_CHARGED, 1, maxi(slot.get_status_value(Model.ST_CHARGED), v))
		if slot.has_power("cautious"):
			slot.set_status(Model.ST_CAUTIOUS, 1, 1)


# ============================================== enemy scripted encounter power

## Board-only subset of the Lua campaign powers (FireCampaignPower), adapted
## to the deck-wipeout mode: no hero HP, so Gathering Power / Overgrowth's
## hero heal / Umbral Toll are left to the hero-duel milestone. Configured
## per encounter as setup.enemy_power = {"id": "muster", ...}.
func _fire_enemy_power() -> void:
	if enemy_power.is_empty():
		return
	var id := str(enemy_power.get("id", ""))
	var board_changed := false
	match id:
		"muster":
			if round == 3 or round == 4:
				if _summon_token(enemy, "whelp"):
					board_changed = true
		"plunder":
			if round >= 2 and own.cur_crystal > 0:
				own.cur_crystal -= 1
				_push("cmd_battle_attack", {
					"event_list": [{"type": "crystal", "tar_user_id": own.user_id, "value": -1}],
					"is_fight_stage": false,
				})
		"bloodlust":
			if round >= 4 and not bool(enemy_power.get("used", false)):
				enemy_power["used"] = true
				board_changed = _add_enemy_board_attack(1)
		"overgrowth":
			# "still fed" = the enemy has any cards left in deck OR hand.
			var hand_count := 0
			for card in enemy.hand_card:
				if card != null:
					hand_count += 1
			var still_fed := (enemy.monster_card.size() + enemy.item_card.size() + hand_count) > 0
			var count := 0
			if still_fed:
				count = 2 if round >= 5 else 1
			var summoned := false
			for _i in range(count):
				if not _summon_token(enemy, "sapling"):
					break
				summoned = true
			board_changed = summoned
		"hunger":
			if round >= 4:
				var events: Array = []
				for slot in own.battle_slot:
					if slot != null and slot.monster != null:
						_damage_slot(slot, 1, events)
				if not events.is_empty():
					_push("cmd_battle_attack", {"event_list": events, "is_fight_stage": false})
		"flamewave":
			if round >= 3 and round % 3 == 0:
				var events: Array = []
				for slot in own.battle_slot:
					if slot != null and slot.monster != null:
						_damage_slot(slot, 2, events)
				if not events.is_empty():
					_push("cmd_battle_attack", {"event_list": events, "is_fight_stage": false})
	if board_changed:
		_push_board_sync()


## Summon a scripted token (Sapling / Beast Whelp / Wraithguard) into the
## first empty slot. Returns false when the board is full.
func _summon_token(actor: Model.Actor, token_key: String) -> bool:
	var token_def: Dictionary = cards.get("tok_" + token_key, {})
	if token_def.is_empty():
		return false
	var pos := actor.get_cur_monster_slot_pos()
	if pos < 0:
		return false
	var uid := "tok_%s_%d_%d" % [token_key, round, rng.randi_range(1000, 9999)]
	var card := _make_card_instance(token_def, uid, actor.user_id)
	_deploy_monster(actor, card, pos)
	return true


## Permanently raise every enemy creature's attack; false when board empty.
func _add_enemy_board_attack(amount: int) -> bool:
	var n := 0
	for slot in enemy.battle_slot:
		if slot != null and slot.monster != null:
			slot.add_attack(amount)
			n += 1
	return n > 0


## Full board re-sync so the UI reveals summoned tokens (cmd_battle_sync).
func _push_board_sync() -> void:
	_push("cmd_battle_sync", {
		"sync_actor_list": [_actor_info(own), _actor_info(enemy)],
	})


func _actor_info(actor: Model.Actor) -> Dictionary:
	var slots: Array = []
	for i in range(SLOT_COUNT):
		var slot = actor.battle_slot[i]
		if slot != null and slot.monster != null:
			slots.append({
				"pos": i,
				"monster": slot.monster,
				"item": slot.item,
				"cur_hp": slot.cur_hp,
				"cur_ad": slot.cur_ad,
			})
	var hand: Array = []
	for card in actor.hand_card:
		if card != null:
			hand.append(card)
	return {
		"user_id": actor.user_id,
		"crystal": actor.cur_crystal,
		"monster_len": actor.monster_card.size(),
		"item_len": actor.item_card.size(),
		"hand_card_list": hand,
		"battle_slot_list": slots,
	}


# ==================================================================== AI ====

## Enemy prep (Lua AIDoPrep): sacrifice unaffordable cards, deploy the
## cheapest affordable monsters, equip compatible gear, heal wounded allies.
func _ai_do_prep() -> void:
	var actor := enemy

	# Phase 0: sacrifice the most expensive card we cannot afford (max 4).
	for _iter in range(4):
		var sacrifice_idx := -1
		var sacrifice_cost := -1
		for i in range(HAND_SIZE):
			var c = actor.get_hand_card(i)
			if c != null and int(c.get("cost", 0)) > actor.cur_crystal:
				if int(c.get("cost", 0)) > sacrifice_cost:
					sacrifice_idx = i
					sacrifice_cost = int(c.get("cost", 0))
		if sacrifice_idx < 0:
			break
		var card = actor.get_hand_card(sacrifice_idx)
		var gain := int(IMMOLATION.get(str(card.get("type", "")), 1))
		for power in card.get("power_list", []):
			if power is Dictionary and str(power.get("name", "")) == "crystal":
				gain += int(power.get("value", 0))
		var new_card = actor.draw_card(str(card.get("type", "")))
		actor.set_hand_card(sacrifice_idx, new_card)
		actor.cur_crystal += gain
		_push("cmd_battle_discard", {
			"src_user_id": actor.user_id,
			"discard_info_list": [{"is_hand": true, "pos": sacrifice_idx, "new_card": new_card}],
			"sync_crystal": actor.cur_crystal,
			"effect_list": [],
			"is_sacrifice": false,
		})

	# Phase 1: deploy the cheapest affordable monsters while slots remain.
	for _iter in range(8):
		var slot_pos := actor.get_cur_monster_slot_pos()
		if slot_pos < 0:
			break
		var best_idx := -1
		var best_cost := 999999
		for i in range(HAND_SIZE):
			var c = actor.get_hand_card(i)
			if (
				c != null
				and str(c.get("type", "")) == "monster"
				and int(c.get("cost", 0)) <= actor.cur_crystal
				and actor.cur_crystal > 0
				and int(c.get("cost", 0)) < best_cost
			):
				best_idx = i
				best_cost = int(c.get("cost", 0))
		if best_idx < 0:
			break
		var card = actor.get_hand_card(best_idx)
		_deploy_monster(actor, card, slot_pos)
		actor.cur_crystal = maxi(0, actor.cur_crystal - int(card.get("cost", 0)))
		var new_card = actor.draw_card("monster")
		actor.set_hand_card(best_idx, new_card)
		_push("cmd_battle_move", {
			"src_user_id": actor.user_id,
			"src_hand_pos": best_idx,
			"desc_user_id": actor.user_id,
			"desc_slot_pos": slot_pos,
			"sync_crystal": actor.cur_crystal,
			"new_card": new_card,
		})

	# Phase 2: equip the first compatible affordable item.
	for _iter in range(8):
		var best_idx := -1
		var best_slot = null
		for i in range(HAND_SIZE):
			var c = actor.get_hand_card(i)
			if c == null or int(c.get("cost", 0)) > actor.cur_crystal or actor.cur_crystal <= 0:
				continue
			var ctype := str(c.get("type", ""))
			if ctype != "equip" and ctype != "armor":
				continue
			for j in range(SLOT_COUNT):
				var s = actor.battle_slot[j]
				if s == null or s.monster == null or s.item != null:
					continue
				var kind := int(c.get("kind", 0))
				if (kind & KIND_ALL_FLAG) != 0 or (int(s.monster.get("kind", 0)) & kind) == kind:
					best_idx = i
					best_slot = s
					break
			if best_idx >= 0:
				break
		if best_idx < 0:
			break
		var card = actor.get_hand_card(best_idx)
		_equip_item(best_slot, card)
		actor.cur_crystal = maxi(0, actor.cur_crystal - int(card.get("cost", 0)))
		var new_card = actor.draw_card("item")
		actor.set_hand_card(best_idx, new_card)
		_push("cmd_battle_move", {
			"src_user_id": actor.user_id,
			"src_hand_pos": best_idx,
			"desc_user_id": actor.user_id,
			"desc_slot_pos": best_slot.pos,
			"sync_crystal": actor.cur_crystal,
			"new_card": new_card,
		})

	# Phase 3: use healing consumables on wounded allies.
	for _iter in range(8):
		var use_idx := -1
		var use_slot = null
		for i in range(HAND_SIZE):
			var c = actor.get_hand_card(i)
			if c == null or int(c.get("cost", 0)) > actor.cur_crystal or actor.cur_crystal <= 0:
				continue
			if str(c.get("type", "")) != "consume":
				continue
			var is_heal := false
			for power in c.get("power_list", []):
				if power is Dictionary and (str(power.get("name", "")) == "heal" or str(power.get("name", "")) == "heal_all"):
					is_heal = true
					break
			if not is_heal:
				continue
			for j in range(SLOT_COUNT):
				var s = actor.battle_slot[j]
				if s != null and s.monster != null and s.cur_hp < int(s.monster.get("hp", 1)):
					use_idx = i
					use_slot = s
					break
			if use_idx >= 0:
				break
		if use_idx < 0:
			break
		var card = actor.get_hand_card(use_idx)
		var effects := _apply_card_powers(card, use_slot, actor, actor.user_id)
		actor.cur_crystal = maxi(0, actor.cur_crystal - int(card.get("cost", 0)))
		var new_card = actor.draw_card("item")
		actor.set_hand_card(use_idx, new_card)
		_push("cmd_battle_move", {
			"src_user_id": actor.user_id,
			"src_hand_pos": use_idx,
			"desc_user_id": actor.user_id,
			"desc_slot_pos": use_slot.pos,
			"sync_crystal": actor.cur_crystal,
			"new_card": new_card,
		})
		if not effects.is_empty():
			_push("cmd_battle_attack", {"event_list": effects, "is_fight_stage": false})
		if check_game_over():
			return


# ============================================================ deck loading ===

func _load_actor(actor: Model.Actor, deck: Dictionary, side: String) -> void:
	if deck is not Dictionary:
		deck = {}
	var monster_ids: Array = deck.get("monsters", [])
	var item_ids: Array = deck.get("items", [])
	actor.monster_card = []
	actor.item_card = []
	var serial := 0
	for card_id in monster_ids:
		serial += 1
		var def: Dictionary = cards.get(str(card_id), {})
		if not def.is_empty():
			actor.monster_card.append(_make_card_instance(def, "%s_%03d" % [side, serial], actor.user_id))
	serial = 0
	for card_id in item_ids:
		serial += 1
		var def: Dictionary = cards.get(str(card_id), {})
		if not def.is_empty():
			actor.item_card.append(_make_card_instance(def, "%s_i%03d" % [side, serial], actor.user_id))
	_shuffle(actor.monster_card)
	_shuffle(actor.item_card)
	# Initial hand: 2 monsters + 2 items (Lua load_actor).
	actor.set_hand_card(0, actor.draw_card("monster"))
	actor.set_hand_card(1, actor.draw_card("monster"))
	actor.set_hand_card(2, actor.draw_card("item"))
	actor.set_hand_card(3, actor.draw_card("item"))


func _make_card_instance(definition: Dictionary, uid: String, user_id: String) -> Dictionary:
	var power_list: Array = []
	for power in definition.get("power_list", []):
		if power is Dictionary:
			power_list.append(power.duplicate(true))
	return {
		"uid": uid,
		"id": str(definition.get("id", "unknown")),
		"name": str(definition.get("name", uid)),
		"type": str(definition.get("type", "monster")),
		"quality": str(definition.get("quality", "normal")),
		"kind": int(definition.get("kind", 0)),
		"kind_list": (definition.get("kind_list", []) as Array).duplicate(),
		"level": int(definition.get("level", 1)),
		"cost": int(definition.get("cost", 0)),
		"hp": int(definition.get("hp", 0)),
		"score": int(definition.get("score", 0)),
		"art_key": str(definition.get("art_key", "")),
		"tint": str(definition.get("tint", "#75839a")),
		"description": str(definition.get("description", "")),
		"power_list": power_list,
		"hand_pos": -1,
		"user_id": user_id,
	}


func _calc_strength(actor: Model.Actor) -> int:
	var s := 0
	for c in actor.monster_card + actor.item_card:
		if c is Dictionary:
			s += int(c.get("score", 0))
	for c in actor.hand_card:
		if c is Dictionary:
			s += int(c.get("score", 0))
	return s


func _shuffle(items: Array) -> void:
	for index in range(items.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var temporary = items[index]
		items[index] = items[swap_index]
		items[swap_index] = temporary


func _build_actor_message(actor) -> Dictionary:
	var hand: Array = []
	for i in range(HAND_SIZE):
		var c = actor.get_hand_card(i)
		if c != null:
			c["hand_pos"] = i
			hand.append(c)
	return {
		"user_id": actor.user_id,
		"user_name": actor.user_name,
		"arena_level": actor.arena_level,
		"strength": actor.strength,
		"monster_len": actor.monster_card.size(),
		"item_len": actor.item_card.size(),
		"hand_card": hand,
	}


# ================================================================= content ===

## Validate card definitions + an encounter setup before a battle starts.
static func validate_content(cards: Dictionary, setup: Dictionary) -> Array:
	var errors: Array[String] = []
	if cards.is_empty():
		errors.append("At least one card definition is required")
	for id in cards:
		var card: Dictionary = cards[id]
		if str(card.get("id", "")) != str(id):
			errors.append("Card key/id mismatch: %s" % str(id))
		var card_type := str(card.get("type", ""))
		if card_type != "monster" and card_type != "equip" and card_type != "armor" and card_type != "consume":
			errors.append("Card %s has an unknown type" % str(id))
		if card_type == "monster" and int(card.get("hp", 0)) <= 0:
			errors.append("Card %s needs positive health" % str(id))
		if int(card.get("cost", -1)) < 0:
			errors.append("Card %s needs nonnegative cost" % str(id))
	for side in ["player_deck", "enemy_deck"]:
		var deck = setup.get(side, null)
		if deck is not Dictionary:
			errors.append("Encounter needs a %s object" % side)
			continue
		var monsters: Array = deck.get("monsters", [])
		var items: Array = deck.get("items", [])
		if monsters.is_empty():
			errors.append("%s needs at least one monster" % side)
		for card_id in monsters:
			var card = cards.get(str(card_id), null)
			if card == null:
				errors.append("Unknown card %s in %s" % [str(card_id), side])
			elif str(card.get("type", "")) != "monster":
				errors.append("Card %s in %s.monsters is not a monster" % [str(card_id), side])
			elif side == "player_deck" and str(card.get("pool", "player")) != "player":
				errors.append("Card %s is not in the player card pool" % str(card_id))
		for card_id in items:
			var card = cards.get(str(card_id), null)
			if card == null:
				errors.append("Unknown card %s in %s" % [str(card_id), side])
			elif str(card.get("type", "")) == "monster":
				errors.append("Card %s in %s.items is a monster" % [str(card_id), side])
			elif side == "player_deck" and str(card.get("pool", "player")) != "player":
				errors.append("Card %s is not in the player card pool" % str(card_id))
	if int(setup.get("max_rounds", 0)) <= 0:
		errors.append("max_rounds must be positive")
	return errors
