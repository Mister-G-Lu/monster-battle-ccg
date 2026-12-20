extends RefCounted

## Single-player battle engine — port of the original Lua rules onto
## the deck-wipeout win condition (a side loses when it has zero monsters
## left in hand, draw pile, and board).
##
## Design contract:
##   * the engine is a plain object: no scene tree, no wall clock, no tweens;
##   * every mutation happens inside a handle_* call, which appends the same
##     cmd_battle_* command stream the UI animates (take_commands());
##   * randomness comes from one seeded RandomNumberGenerator, so the same
##     seed + action list always replays to the same command log.
##
## Positions are 0-based: battle slot 0 is the front engagement slot, 1/2
## are the back-row support slots; hand positions are 0..3.

const Model = preload("res://scripts/core/battle_model.gd")
const BattleAI = preload("res://scripts/core/battle_ai.gd")

const MAX_ROUNDS := 50
const STARTING_CRYSTALS := 3
const ROUND_CRYSTAL_GAIN := 3
const HAND_SIZE := Model.HAND_SIZE
const SLOT_COUNT := Model.SLOT_COUNT

## Sacrifice (immolation) crystal gain by card type — CARD_IMMOLATION_CRYSTAL.
const IMMOLATION := {"monster": 2, "armor": 1, "equip": 1, "consume": 1, "battle": 1}

## Card kinds: "all" flag (bit 6 = 64) lets an equip attach to any monster.
const KIND_ALL_FLAG := 1 << 6

## Shared combat and scripted-power numbers (see CARD_DESIGN.md).
const BREAKER_ARMOR_MULTIPLIER := 1.5
const COUNTER_DAMAGE_RATIO := 0.5
const OVERGROWTH_DOUBLE_ROUND := 5
const OVERGROWTH_MAX_SAPLINGS := 2
const TOKEN_UID_MIN := 1000
const TOKEN_UID_MAX := 9999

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
var _ai: BattleAI = null

var emitted: Array = []


func _init(card_defs: Dictionary, battle_opts: Dictionary, seed_value: int) -> void:
	cards = card_defs
	opts = battle_opts
	rng.seed = seed_value
	battle_id = str(opts.get("battle_id", "offline"))
	var power_opt = opts.get("enemy_power", {})
	enemy_power = power_opt.duplicate(true) if power_opt is Dictionary else {}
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
	# Baseline for below-half powers comes from this battle's opening deck,
	# never from a previous battle or a caller-provided override.
	if not enemy_power.is_empty():
		enemy_power["start_total"] = maxi(1, enemy.get_monster_total())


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
	own.cur_crystal = STARTING_CRYSTALS + maxi(0, int(opts.get("player_crystal_bonus", 0)))
	enemy.cur_crystal = STARTING_CRYSTALS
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
	match str(card.get("type", "")):
		"monster":
			return _move_monster(actor, card, src_pos, target_pos)
		"equip", "armor":
			return _move_equipment(actor, card, src_pos, target_pos, is_enemy)
		"consume":
			return _move_consume(actor, card, src_pos, target_pos, is_enemy)
	return "battle_deploy_hand_null"


func _move_monster(actor: Model.Actor, card: Dictionary, src_pos: int, target_pos: int) -> String:
	var allow_pos := actor.get_cur_monster_slot_pos()
	if allow_pos < 0 or target_pos > allow_pos:
		return "battle_deploy_slot_full"
	_deploy_monster(actor, card, target_pos)
	actor.cur_crystal -= int(card.get("cost", 0))
	var new_card = actor.draw_card("monster")
	actor.set_hand_card(src_pos, new_card)
	_push_move_command(actor, src_pos, actor.user_id, target_pos, new_card)
	return ""


func _move_equipment(actor: Model.Actor, card: Dictionary, src_pos: int, target_pos: int, is_enemy: bool) -> String:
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
	_equip_item(target_slot, card)
	actor.cur_crystal -= int(card.get("cost", 0))
	var new_item = actor.draw_card("item")
	actor.set_hand_card(src_pos, new_item)
	_push_move_command(actor, src_pos, target_slot.actor.user_id, target_slot.pos, new_item)
	return ""


func _move_consume(actor: Model.Actor, card: Dictionary, src_pos: int, target_pos: int, is_enemy: bool) -> String:
	var gating_error := _consume_gating_error(card, is_enemy)
	if not gating_error.is_empty():
		return gating_error
	var target_slot = enemy.get_battle_card(target_pos) if is_enemy else actor.get_battle_card(target_pos)
	if target_slot == null or target_slot.monster == null:
		return "battle_consume_deploy_target_fail"
	if target_slot.has_power("immunity"):
		return "battle_immunity_consume_card"
	var effects := _apply_card_powers(card, target_slot, actor, target_slot.actor.user_id)
	actor.cur_crystal -= int(card.get("cost", 0))
	var new_spell = actor.draw_card("item")
	actor.set_hand_card(src_pos, new_spell)
	_push_move_command(actor, src_pos, target_slot.actor.user_id, target_slot.pos, new_spell)
	if not effects.is_empty():
		_push("cmd_battle_attack", {"event_list": effects, "is_fight_stage": false})
	check_game_over()
	return ""


## Client-side DoHandCard gating: the first power (in list order) that matches
## the chosen side decides, and a lone crystal power is sacrifice fuel.
func _consume_gating_error(card: Dictionary, is_enemy: bool) -> String:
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


func _push_move_command(actor: Model.Actor, src_pos: int, desc_user_id: String, desc_slot_pos: int, new_card: Variant) -> void:
	_push("cmd_battle_move", {
		"src_user_id": actor.user_id,
		"src_hand_pos": src_pos,
		"desc_user_id": desc_user_id,
		"desc_slot_pos": desc_slot_pos,
		"sync_crystal": actor.cur_crystal,
		"new_card": new_card,
	})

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


## End player preparation. The opening deployment is followed by the enemy's
## attack. On subsequent turns, the player attacks after preparing, then the
## enemy prepares and attacks before control returns to the player.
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
	if _get_front_slot(own) == null:
		# Skipping a turn with no creature on the board is punished.
		_punish_empty_board()
		if is_over:
			return ""
	if round > 1:
		_run_attack_phase(own)
		if is_over:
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
	if is_over:
		return ""
	_run_attack_phase(enemy)
	if is_over:
		return ""
	round += 1
	own.cur_crystal += ROUND_CRYSTAL_GAIN
	enemy.cur_crystal += ROUND_CRYSTAL_GAIN
	_push("cmd_battle_round", {"round": round})
	_begin_prep(own.user_id)
	return ""


func handle_surrender() -> String:
	if is_over:
		return "battle_is_null"
	_finish("enemy")
	return ""


## Ending the turn with no creature on the board forcibly sacrifices one
## card from the player's deck: the next monster in the monster pile, else
## the next card in the item pile, else a card from the hand (creatures
## first). No crystal is gained (unlike immolation).
func _punish_empty_board() -> void:
	var card = null
	var from := ""
	if not own.monster_card.is_empty():
		card = own.monster_card.pop_front()
		from = "monster_deck"
	elif not own.item_card.is_empty():
		card = own.item_card.pop_front()
		from = "item_deck"
	else:
		var hand_pos := -1
		for i in range(HAND_SIZE):
			var held = own.get_hand_card(i)
			if held is Dictionary and str(held.get("type", "")) == "monster":
				hand_pos = i
				break
		if hand_pos < 0:
			for i in range(HAND_SIZE):
				if own.get_hand_card(i) is Dictionary:
					hand_pos = i
					break
		if hand_pos >= 0:
			card = own.get_hand_card(hand_pos)
			own.set_hand_card(hand_pos, null)
			from = "hand"
	_push("cmd_battle_punish", {
		"user_id": own.user_id,
		"card": card,
		"from": from,
		"sync_crystal": own.cur_crystal,
	})
	check_game_over()


## ------------------------------------------------------------ targeting UI

## Whether the hand card can be played at all (crystal + a legal target
## exists). Mirrors Lua IsOperation.
func can_play(hand_pos: int) -> bool:
	var targets := get_place_slots(hand_pos)
	return not targets.own.is_empty() or not targets.enemy.is_empty()


## Legal drop targets for a hand card: {"own": [...], "enemy": [...]}.
## Mirrors Lua GetPlaceSlotPos (monster: 0..first-empty inclusive).
func get_place_slots(hand_pos: int) -> Dictionary:
	var result := {"own": [], "enemy": []}
	var card = own.get_hand_card(hand_pos)
	if card == null or own.cur_crystal < int(card.get("cost", 0)):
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
		if power_list.size() == 1 and str(power_list[0].get("name", "")) == "crystal":
			return result
		var target_type := str(power_list[0].get("target_type", ""))
		if target_type == "enemy" or target_type == "all":
			for i in range(SLOT_COUNT):
				var slot = enemy.battle_slot[i]
				if slot != null and slot.monster != null and not slot.has_power("immunity"):
					result["enemy"].append(i)
		if target_type == "own" or target_type == "all":
			for i in range(SLOT_COUNT):
				var slot = own.battle_slot[i]
				if slot != null and slot.monster != null and not slot.has_power("immunity"):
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
		if _apply_damage_heal_power(name, value, target_slot, caster_actor, events):
			continue
		_apply_control_power(name, value, target_slot, caster_actor, events)
	return events


func _anim_event(caster_actor: Model.Actor, tar_user_id: String, tar_pos: int, power_name: String, value: int) -> Dictionary:
	return {
		"type": "anim", "tar_user_id": tar_user_id, "tar_pos": tar_pos,
		"power_name": power_name, "src_user_id": caster_actor.user_id,
		"src_pos": 0, "value": value,
	}


func _apply_damage_heal_power(name: String, value: int, target_slot: Model.Slot, caster_actor: Model.Actor, events: Array) -> bool:
	var tid: String = target_slot.actor.user_id
	var tpos: int = target_slot.pos
	match name:
		"damage":
			events.append(_anim_event(caster_actor, tid, tpos, name, value))
			events.append({"type": "damage", "tar_user_id": tid, "tar_pos": tpos, "value": value})
			_damage_slot(target_slot, value, events)
		"damage_all":
			# Hits every unit on the anchored side. The Lua engine called
			# GetAllEnemySlots here and hit the caster's side by mistake; we
			# keep the intended anchor-side behaviour.
			for ts in _all_slots(target_slot.actor):
				events.append(_anim_event(caster_actor, ts.actor.user_id, ts.pos, name, value))
				events.append({"type": "damage", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "value": value})
				_damage_slot(ts, value, events)
		"heal":
			events.append(_anim_event(caster_actor, tid, tpos, name, value))
			_heal_slot(target_slot, value, events)
		"heal_all":
			for ts in _all_slots(target_slot.actor):
				events.append(_anim_event(caster_actor, ts.actor.user_id, ts.pos, name, value))
				_heal_slot(ts, value, events)
		"chance":
			# Random victim among the anchored side (same anchor-side rule above).
			var targets := _all_slots(target_slot.actor)
			if not targets.is_empty():
				var ts = targets[rng.randi_range(0, targets.size() - 1)]
				var dmg := maxi(1, int(floor(value * (0.7 + rng.randf() * 0.6))))
				events.append(_anim_event(caster_actor, ts.actor.user_id, ts.pos, name, dmg))
				events.append({"type": "damage", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "value": dmg})
				_damage_slot(ts, dmg, events)
		_:
			return false
	return true


func _apply_control_power(name: String, value: int, target_slot: Model.Slot, caster_actor: Model.Actor, events: Array) -> void:
	var tid: String = target_slot.actor.user_id
	var tpos: int = target_slot.pos
	match name:
		"entangle":
			if rng.randi_range(1, 100) <= 50 and not target_slot.is_status(Model.ST_ENTANGLED):
				target_slot.set_status(Model.ST_ENTANGLED, 1, 1)
				events.append(_anim_event(caster_actor, tid, tpos, name, value))
				events.append({"type": "status", "tar_user_id": tid, "tar_pos": tpos, "power_name": Model.ST_ENTANGLED, "round": 1, "value": 1})
		"silence":
			for ts in _all_slots(target_slot.actor):
				if not ts.has_power("immunity"):
					ts.set_status(Model.ST_SILENCED, 1, 1)
					events.append({"type": "status", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": Model.ST_SILENCED, "round": 1, "value": 1})
		"crystal", "draft":
			caster_actor.cur_crystal += value
			events.append({"type": "crystal", "tar_user_id": caster_actor.user_id, "value": value})
		"swap":
			_swap_front_with_back(target_slot.actor, events)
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
		"disease":
			if not target_slot.has_power("immunity"):
				target_slot.set_status(Model.ST_DISEASED, 2, 1)
				events.append({"type": "status", "tar_user_id": tid, "tar_pos": tpos, "power_name": Model.ST_DISEASED, "round": 2, "value": 1})
		"disease_all":
			for ts in _all_slots(target_slot.actor):
				if not ts.has_power("immunity"):
					ts.set_status(Model.ST_DISEASED, 2, 1)
					events.append({"type": "status", "tar_user_id": ts.actor.user_id, "tar_pos": ts.pos, "power_name": Model.ST_DISEASED, "round": 2, "value": 1})
		"boost", "armor":
			target_slot.cur_ad += value
			events.append({"type": "armor", "tar_user_id": tid, "tar_pos": tpos, "value": value})


func _swap_front_with_back(actor: Model.Actor, events: Array) -> void:
	var front = actor.get_battle_card(0)
	var back_candidates: Array = []
	for i in range(1, SLOT_COUNT):
		var slot = actor.get_battle_card(i)
		if slot != null:
			back_candidates.append(slot)
	if front == null or back_candidates.is_empty():
		return
	var back = back_candidates[rng.randi_range(0, back_candidates.size() - 1)]
	var back_pos: int = back.pos
	actor.battle_slot[0] = actor.battle_slot[back_pos]
	actor.battle_slot[back_pos] = front
	actor.battle_slot[0].pos = 0
	actor.battle_slot[back_pos].pos = back_pos
	events.append({"type": "swap", "tar_user_id": actor.user_id, "src_pos": 0, "tar_pos": back_pos})


func _all_slots(actor: Model.Actor) -> Array:
	return actor.battle_slot.filter(func(slot): return slot != null)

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
	if str(enemy_power.get("id", "")) == "warding" and slot.actor == enemy and src_slot != null and damage_type in ["melee", "ranged", "magic"] and damage >= 3:
		damage -= 1

	if damage_type == "magic":
		var reflect := slot.get_power_value("reflect")
		if reflect > 0 and src_slot != null:
			var reflected := mini(damage, reflect)
			if reflected > 0:
				events.append({"type": "anim", "tar_user_id": tid, "tar_pos": tpos, "power_name": "reflect", "src_user_id": src_slot.actor.user_id, "src_pos": src_slot.pos, "value": reflected})
				events.append({"type": "damage", "tar_user_id": src_slot.actor.user_id, "tar_pos": src_slot.pos, "value": reflected})
				_damage_slot(src_slot, reflected, events, null, "magic")
				damage -= reflected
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
			armor_dmg = int(floor(armor_dmg * BREAKER_ARMOR_MULTIPLIER))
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

## Run one side's attack phase. Units deployed during its preparation can attack.
func _run_attack_phase(actor: Model.Actor) -> void:
	var events: Array = []
	_prepare_attack_auras(actor)
	var attackers := _collect_attackers(actor)
	if not attackers.is_empty():
		_push("cmd_battle_phase", {"user_id": actor.user_id})
	for attacker in attackers:
		if attacker.monster != null and not attacker.is_dead():
			_slot_attack(attacker, events)
		if is_over:
			break

	# Present the final hit before the result screen, even on a wipeout.
	if not events.is_empty():
		_push("cmd_battle_attack", {"event_list": events, "is_fight_stage": true})
	_advance_attack_statuses(actor)
	if not is_over:
		check_game_over()


func _collect_attackers(actor: Model.Actor) -> Array:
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
func _slot_attack(attacker: Model.Slot, events: Array) -> void:
	if attacker.monster == null or attacker.is_dead():
		return
	if not attacker.can_attack():
		return
	var defenders := enemy if attacker.actor == own else own
	if _slot_attack_magic(attacker, defenders, events):
		return
	if _slot_attack_melee(attacker, defenders, events):
		return
	_slot_attack_ranged(attacker, defenders, events)


func _strike_target(attacker: Model.Slot, target: Model.Slot, events: Array, attack_type: String, dmg: int) -> void:
	events.append({
		"type": "anim", "tar_user_id": target.actor.user_id, "tar_pos": target.pos,
		"power_name": attack_type, "src_user_id": attacker.actor.user_id,
		"src_pos": attacker.pos, "value": dmg,
	})
	_damage_slot(target, dmg, events, attacker, attack_type)
	_after_hit(attacker, target, events, attack_type, dmg)


func _slot_attack_magic(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> bool:
	var magic := attacker.get_magic_strength()
	if magic <= 0 or attacker.is_silenced():
		return false
	var target = defenders.get_battle_card(attacker.pos)
	if target == null:
		target = _get_front_slot(defenders)
	if target != null and target.monster != null:
		_strike_target(attacker, target, events, "magic", magic)
	return true


func _slot_attack_melee(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> bool:
	var has_melee := attacker.get_melee_strength() > 0
	var can_melee := attacker.pos == 0 or attacker.has_power("reach")
	if not has_melee or not can_melee:
		return false
	var target = defenders.get_battle_card(0)
	if target == null:
		target = _get_front_slot(defenders)
	if target != null and target.monster != null:
		var dmg := attacker.get_melee_strength()
		_strike_target(attacker, target, events, "melee", dmg)
		if attacker.has_power("thrash"):
			_melee_thrash(attacker, defenders, target, events)
		if attacker.has_power("trample") and attacker.pos == 0:
			_melee_trample(attacker, defenders, events)
	return true


func _melee_thrash(attacker: Model.Slot, defenders: Model.Actor, target: Model.Slot, events: Array) -> void:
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
	_damage_slot(ts, tdmg, events, attacker, "melee")


func _melee_trample(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> void:
	var tdmg := attacker.get_power_value("trample")
	for slot in defenders.battle_slot.slice(1):
		if slot == null or slot.monster == null:
			continue
		events.append({
			"type": "anim", "tar_user_id": slot.actor.user_id, "tar_pos": slot.pos,
			"power_name": "trample", "src_user_id": attacker.actor.user_id,
			"src_pos": attacker.pos, "value": tdmg,
		})
		_damage_slot(slot, tdmg, events, attacker, "melee")


func _slot_attack_ranged(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> void:
	var ranged := attacker.get_ranged_strength()
	if ranged <= 0 or attacker.pos == 0:
		return
	var diag := 2 if attacker.pos == 1 else 1
	var target = defenders.get_battle_card(diag)
	if target == null or target.monster == null:
		target = _get_front_slot(defenders)
	if target == null or target.monster == null:
		return
	var aggros: Array = defenders.battle_slot.filter(func(slot): return slot != null and slot.monster != null and slot.has_power("aggro"))
	if not aggros.is_empty():
		target = aggros[0]
	if target.has_power("stealth") and target.pos != 0:
		target = _get_front_slot(defenders)
	if target != null and target.monster != null:
		_strike_target(attacker, target, events, "ranged", ranged)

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
		if attacker.monster != null and not attacker.is_dead():
			var reflected := maxi(1, int(ceil(float(dmg) * COUNTER_DAMAGE_RATIO)))
			events.append({"type": "anim", "tar_user_id": attacker.actor.user_id, "tar_pos": attacker.pos, "power_name": "counter", "src_user_id": target.actor.user_id, "src_pos": target.pos, "value": reflected})
			_damage_slot(attacker, reflected, events, target, "melee")

	if (attack_type == "melee" or attack_type == "ranged") and attacker.has_power("disease"):
		if not target.has_power("immunity"):
			target.set_status(Model.ST_DISEASED, 2, 1)
			events.append({"type": "status", "tar_user_id": target.actor.user_id, "tar_pos": target.pos, "power_name": Model.ST_DISEASED, "round": 2, "value": 1})

	if attacker.has_power("disarm") and target.cur_ad > 0:
		target.clean_item()
		events.append({"type": "destroy", "tar_user_id": target.actor.user_id, "tar_pos": target.pos})


## Recalculate auras immediately before each side attacks.
func _prepare_attack_auras(attacking: Model.Actor) -> void:
	for actor in [own, enemy]:
		for slot in actor.battle_slot:
			if slot == null:
				continue
			for name in Model.ROUND_BUFFS:
				slot.del_status(name)
	_apply_auras(own, enemy, attacking == own)
	_apply_auras(enemy, own, attacking == enemy)


## A status lasts through its owner's next attack opportunity.
func _advance_attack_statuses(actor: Model.Actor) -> void:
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


func _apply_auras(actor: Model.Actor, foes: Model.Actor, activate_charge := true) -> void:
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
		if activate_charge and slot.has_power("charge") and not slot.used_charge:
			slot.used_charge = true
			var v: int = slot.get_power_value("charge")
			slot.set_status(Model.ST_CHARGED, 1, maxi(slot.get_status_value(Model.ST_CHARGED), v))
		if slot.has_power("cautious"):
			slot.set_status(Model.ST_CAUTIOUS, 1, 1)


# ============================================== enemy scripted encounter power

## Board-only subset of the Lua campaign powers (FireCampaignPower), adapted
## to the deck-wipeout mode. There is no hero HP: "below half HP" means the
## enemy holds fewer than half of its starting monsters (deck + hand + board).
## Configured per encounter as setup.enemy_power = {"id": "muster", ...}.
## Runtime state (start_total and one-shot flags) lives on this copy only.
func _fire_enemy_power() -> void:
	if enemy_power.is_empty():
		return
	var board_changed := false
	match str(enemy_power.get("id", "")):
		"muster":
			board_changed = _fire_muster()
		"plunder":
			_fire_plunder()
		"bloodlust":
			board_changed = _fire_bloodlust()
		"overgrowth":
			board_changed = _fire_overgrowth()
		"hunger":
			_fire_hunger()
		"flamewave":
			board_changed = _fire_flamewave()
		"toll":
			board_changed = _fire_toll()
	if board_changed:
		_push_board_sync()


func _fire_muster() -> bool:
	return (round == 3 or round == 4) and _summon_token(enemy, "whelp")


func _fire_plunder() -> void:
	if round < 2 or own.cur_crystal <= 0:
		return
	own.cur_crystal -= 1
	enemy.cur_crystal += 1
	_push("cmd_battle_attack", {
		"event_list": [{"type": "crystal", "tar_user_id": own.user_id, "value": -1}],
		"is_fight_stage": false,
	})


func _fire_bloodlust() -> bool:
	if round < 4 or bool(enemy_power.get("used", false)):
		return false
	enemy_power["used"] = true
	return _add_enemy_board_attack(1)


func _fire_overgrowth() -> bool:
	# "Still fed" = the enemy has cards left in deck or hand. Cap total
	# Saplings per battle so tokens cannot stall the enemy deck forever.
	var hand_count := enemy.hand_card.filter(func(card): return card != null).size()
	var still_fed := (enemy.monster_card.size() + enemy.item_card.size() + hand_count) > 0
	var count := OVERGROWTH_MAX_SAPLINGS if still_fed and round >= OVERGROWTH_DOUBLE_ROUND else (1 if still_fed else 0)
	var grown := int(enemy_power.get("saplings_grown", 0))
	var summoned := false
	for _i in range(count):
		if grown >= OVERGROWTH_MAX_SAPLINGS or not _summon_token(enemy, "sapling"):
			break
		grown += 1
		summoned = true
	if summoned:
		enemy_power["saplings_grown"] = grown
	return summoned


func _damage_own_board(amount: int) -> void:
	var events: Array = []
	# Snapshot the board: a death compacts own.battle_slot mid-loop.
	for slot in _all_slots(own):
		if slot.monster != null:
			_damage_slot(slot, amount, events)
	if not events.is_empty():
		_push("cmd_battle_attack", {"event_list": events, "is_fight_stage": false})


func _fire_hunger() -> void:
	if round >= 4:
		_damage_own_board(1)


func _fire_flamewave() -> bool:
	if round >= 3 and round % 3 == 0:
		_damage_own_board(2)
	return _mark_below_half_once("enraged") and _add_enemy_board_attack(1)


func _fire_toll() -> bool:
	if round >= 3:
		var events: Array = []
		var front := _get_front_slot(own)
		var drained := 0
		if front != null and front.monster != null:
			drained = _damage_slot(front, 1, events)
		if drained > 0:
			var wounded := _most_wounded_slot(enemy)
			if wounded != null:
				_heal_slot(wounded, 1, events)
		if not events.is_empty():
			_push("cmd_battle_attack", {"event_list": events, "is_fight_stage": false})
	if not _mark_below_half_once("eclipse_used"):
		return false
	var summoned := 0
	for _i in range(2):
		if not _summon_token(enemy, "wraith"):
			break
		summoned += 1
	return summoned > 0

## True when the enemy holds fewer than half of its starting monsters.
func _enemy_below_half() -> bool:
	var start_total := maxi(1, int(enemy_power.get("start_total", 1)))
	return enemy.get_monster_total() * 2 < start_total


## Mark a one-shot below-half enemy power and return true only the first time.
func _mark_below_half_once(key: String) -> bool:
	if bool(enemy_power.get(key, false)) or not _enemy_below_half():
		return false
	enemy_power[key] = true
	return true


func _count_tokens(actor: Model.Actor, card_id: String) -> int:
	var count := 0
	for slot in actor.battle_slot:
		if slot != null and slot.monster != null and str(slot.monster.get("id", "")) == card_id:
			count += 1
	return count


func _most_wounded_slot(actor: Model.Actor) -> Model.Slot:
	var best: Model.Slot = null
	var missing := 0
	for slot in actor.battle_slot:
		if slot == null or slot.monster == null:
			continue
		var gap: int = int(slot.monster.get("hp", 1)) - int(slot.cur_hp)
		if gap > missing:
			missing = gap
			best = slot
	return best


## Summon a scripted token (Sapling / Beast Whelp / Wraithguard) into the
## first empty slot. Returns false when the board is full.
func _summon_token(actor: Model.Actor, token_key: String) -> bool:
	var token_def: Dictionary = cards.get("tok_" + token_key, {})
	if token_def.is_empty():
		return false
	var pos := actor.get_cur_monster_slot_pos()
	if pos < 0:
		return false
	var uid := "tok_%s_%d_%d" % [token_key, round, rng.randi_range(TOKEN_UID_MIN, TOKEN_UID_MAX)]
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

## Choose useful plays and at most one sacrifice during enemy preparation.
func _ai_do_prep() -> void:
	var limit := int(opts.get("enemy_opening_deploy_limit", -1))
	_ai_helper().prep(enemy, own, limit)


func _ai_helper() -> BattleAI:
	if _ai == null:
		_ai = BattleAI.new(self)
	return _ai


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
	Model.shuffle_in_place(actor.monster_card, rng)
	Model.shuffle_in_place(actor.item_card, rng)
	# Campaign opening picks come out of the same piles as ordinary draws.
	var opening: Dictionary = opts.get("opening_hand", {}) if side == "player" else {}
	var opening_monsters: Array = opening.get("monsters", [])
	var opening_items: Array = opening.get("items", [])
	for i in range(2):
		actor.set_hand_card(i, _draw_opening(actor.monster_card, opening_monsters, i))
		actor.set_hand_card(i + 2, _draw_opening(actor.item_card, opening_items, i))


func _draw_opening(pile: Array, picks: Array, index: int) -> Variant:
	if index < picks.size():
		for i in range(pile.size()):
			if str(pile[i].get("id", "")) == str(picks[index]):
				return pile.pop_at(i)
	return pile.pop_front() if not pile.is_empty() else null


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
