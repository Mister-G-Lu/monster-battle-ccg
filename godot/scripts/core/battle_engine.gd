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
##   * rules live in focused collaborators (status, combat, deployment,
##     encounter) and this class keeps the facade and command contract.
##
## Positions are 0-based: battle slot 0 is the front engagement slot, 1/2
## are the back-row support slots; hand positions are 0..3.

const Model = preload("res://scripts/core/battle_model.gd")
const BattleAI = preload("res://scripts/core/battle_ai.gd")
const BattleCombatResolver = preload("res://scripts/core/battle_combat_resolver.gd")
const BattleDeploymentSystem = preload("res://scripts/core/battle_deployment_system.gd")
const BattleEncounterSystem = preload("res://scripts/core/battle_encounter_system.gd")
const BattleStatusSystem = preload("res://scripts/core/battle_status_system.gd")

const MAX_ROUNDS := 50
const END_WIPEOUT := "wipeout"
const END_TIMEOUT := "timeout"
const END_SURRENDER := "surrender"
const END_HYDRA_SLAIN := "hydra_slain"
const HYDRA_CARD_ID := "990001"
const HYDRA_MAX_HP := 100
const STARTING_CRYSTALS := 3
const ROUND_CRYSTAL_GAIN := 3
const HAND_SIZE := Model.HAND_SIZE
const SLOT_COUNT := Model.SLOT_COUNT

## Sacrifice (immolation) crystal gain by card type — CARD_IMMOLATION_CRYSTAL.
const IMMOLATION := {"monster": 2, "armor": 1, "equip": 1, "consume": 1, "battle": 1}

## Facade constants kept for callers (AI and tests); systems own the values.
const KIND_ALL_FLAG := BattleDeploymentSystem.KIND_ALL_FLAG
const BREAKER_ARMOR_MULTIPLIER := BattleCombatResolver.BREAKER_ARMOR_MULTIPLIER
const COUNTER_DAMAGE_RATIO := BattleCombatResolver.COUNTER_DAMAGE_RATIO

var cards: Dictionary = {}
var opts: Dictionary = {}
var rng := RandomNumberGenerator.new()

var battle_id: String = "offline"
var round: int = 0
var is_over: bool = false
var win_user_id: String = ""
var end_reason: String = ""
var own: Model.Actor
var enemy: Model.Actor
var enemy_power: Dictionary = {}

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
	if _is_hydra_fight():
		_prepare_hydra_board()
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


## ------------------------------------------------------------ collaborators

# Helpers hold a strong reference back to the engine while they run and are
# never cached on the engine, so the object graph stays acyclic (see ADR-0006).
func _combat() -> BattleCombatResolver:
	return BattleCombatResolver.new(self)


func _deployment() -> BattleDeploymentSystem:
	return BattleDeploymentSystem.new(self)


func _encounter() -> BattleEncounterSystem:
	return BattleEncounterSystem.new(self)


func _status() -> BattleStatusSystem:
	return BattleStatusSystem.new(self)


## ------------------------------------------------------------------- hydra

func _is_hydra_fight() -> bool:
	return str(enemy_power.get("id", "")) == "hydra" or bool(opts.get("hydra_fight", false))


## The Chromatic Hydra opens on the front slot with its persisted HP total.
## Its encounter deck holds only the boss card; tokens come from its power.
func _prepare_hydra_board() -> void:
	var hydra_card: Dictionary = {}
	for i in range(HAND_SIZE):
		var held = enemy.get_hand_card(i)
		if held is Dictionary and str(held.get("id", "")) == HYDRA_CARD_ID:
			hydra_card = held
			enemy.set_hand_card(i, null)
			break
	if hydra_card.is_empty():
		for pile in [enemy.monster_card, enemy.item_card]:
			for i in range(pile.size()):
				if str(pile[i].get("id", "")) == HYDRA_CARD_ID:
					hydra_card = pile.pop_at(i)
					break
			if not hydra_card.is_empty():
				break
	if hydra_card.is_empty() and cards.has(HYDRA_CARD_ID):
		hydra_card = _make_card_instance(cards[HYDRA_CARD_ID], "enemy_hydra", enemy.user_id)
	enemy.monster_card = []
	enemy.item_card = []
	enemy.hand_card = [null, null, null, null]
	if hydra_card.is_empty():
		return
	hydra_card["hand_pos"] = -1
	_deploy_monster(enemy, hydra_card, 0)
	var boss := _hydra_boss_slot()
	if boss == null:
		return
	var max_hp := maxi(1, int(hydra_card.get("hp", HYDRA_MAX_HP)))
	var start_hp := int(opts.get("hydra_start_hp", enemy_power.get("start_hp", max_hp)))
	boss.cur_hp = clampi(start_hp, 1, max_hp)
	enemy_power["max_hp"] = max_hp
	enemy_power["initial_hp"] = boss.cur_hp
	enemy_power["boss_dead"] = false


func _hydra_boss_slot() -> Model.Slot:
	for slot in enemy.battle_slot:
		if slot != null and slot.monster != null and str(slot.monster.get("id", "")) == HYDRA_CARD_ID:
			return slot
	return null


func _is_hydra_boss(slot: Model.Slot) -> bool:
	return (
		_is_hydra_fight() and slot != null and slot.actor == enemy
		and slot.monster != null and str(slot.monster.get("id", "")) == HYDRA_CARD_ID
	)


func _hydra_boss_slain() -> bool:
	if not _is_hydra_fight():
		return false
	return bool(enemy_power.get("boss_dead", false)) or _hydra_boss_slot() == null


## Persisted HP still on the boss this battle (0 once slain).
func hydra_hp_remaining() -> int:
	if not _is_hydra_fight() or bool(enemy_power.get("boss_dead", false)):
		return 0
	var boss := _hydra_boss_slot()
	if boss == null:
		return 0
	return clampi(boss.cur_hp, 0, maxi(1, int(enemy_power.get("max_hp", HYDRA_MAX_HP))))


## Damage this battle took off the Hydra's opening HP.
func hydra_damage_dealt() -> int:
	if not _is_hydra_fight():
		return 0
	var initial_hp := int(enemy_power.get("initial_hp", enemy_power.get("start_hp", HYDRA_MAX_HP)))
	return maxi(0, initial_hp - hydra_hp_remaining())


## ------------------------------------------------------------------- flow

func start() -> void:
	round = 1
	own.cur_crystal = maxi(
		0,
		STARTING_CRYSTALS + maxi(0, int(opts.get("player_crystal_bonus", 0)))
		- maxi(0, int(opts.get("player_crystal_penalty", 0)))
	)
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
	_tick_item_decay(actor)
	actor.is_sacrifice = true
	_push("cmd_battle_prepa", {
		"user_id": actor.user_id,
		"sync_crystal": actor.cur_crystal,
		"is_sacrifice": true,
	})


func _tick_item_decay(actor: Model.Actor) -> void:
	var events: Array = _status().tick_item_decay(actor)
	if not events.is_empty():
		_push("cmd_battle_attack", {"event_list": events, "is_fight_stage": false})


## Win/loss: deck wipeout. A side loses the moment it has zero monsters
## anywhere (hand + draw pile + board). Checked in the Lua order: the
## player's wipeout is evaluated first.
func check_game_over() -> bool:
	if is_over:
		return true
	if own.get_monster_total() <= 0:
		_finish("enemy", END_WIPEOUT)
		return true
	if _hydra_boss_slain():
		_finish(own.user_id, END_HYDRA_SLAIN)
		return true
	if enemy.get_monster_total() <= 0:
		_finish(own.user_id, END_WIPEOUT)
		return true
	return false


func _finish(winner: String, reason: String) -> void:
	is_over = true
	win_user_id = winner
	end_reason = reason
	_push("cmd_battle_over", {
		"win_user_id": winner,
		"reason": reason,
		"reward_info": {},
		"mvp_card_info": {},
	})


## ------------------------------------------------------- player requests

## Deploy / equip / consume a hand card. Returns "" or a Lua error code.
func handle_move(req: Dictionary) -> String:
	return _deployment().handle_move_request(req)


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
		_status().refresh_demoralize_from(actor)

	actor.cur_crystal += crystal_gain
	actor.is_sacrifice = false
	_push("cmd_battle_discard", {
		"src_user_id": actor.user_id,
		"discard_info_list": discard_info_list,
		"sync_crystal": actor.cur_crystal,
		"effect_list": [],
		"is_sacrifice": false,
	})
	_after_sacrifice(actor)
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
		# The Hydra fight is to the death: surviving the clock is never a win.
		if _is_hydra_fight():
			_finish("enemy", END_TIMEOUT)
			return ""
		# Time limit: the player wins when they outnumber the enemy or tie
		# (survived). With fewer monsters they lose and must retry the encounter.
		if own.get_monster_total() >= enemy.get_monster_total():
			_finish(own.user_id, END_TIMEOUT)
		else:
			_finish("enemy", END_TIMEOUT)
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
	_begin_prep(enemy.user_id)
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
	_finish("enemy", END_SURRENDER)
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
		# Normal turns end by wipeout before this fallback when no monster
		# exists anywhere; keep it for direct calls and rule completeness.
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
	return _deployment().can_play_hand_card(hand_pos)


## Legal drop targets for a hand card: {"own": [...], "enemy": [...]}.
## Mirrors Lua GetPlaceSlotPos (monster: 0..first-empty inclusive).
func get_place_slots(hand_pos: int) -> Dictionary:
	return _deployment().place_slots(hand_pos)


## -------------------------------------------------------- engine facades

## Deployment helpers kept for BattleAI and tests; deployment rules live in
## BattleDeploymentSystem.
func _deploy_monster(actor: Model.Actor, card: Dictionary, target_pos: int) -> void:
	_deployment().deploy_monster(actor, card, target_pos)


func _equip_item(slot: Model.Slot, card: Dictionary) -> void:
	_deployment().equip_item(slot, card)


## Consume powers and combat helpers kept for BattleAI and tests; resolution
## lives in BattleCombatResolver and BattleStatusSystem.
func _apply_card_powers(card: Dictionary, target_slot: Model.Slot, caster_actor: Model.Actor, _target_user_id: String) -> Array:
	return _combat().apply_card_powers(card, target_slot, caster_actor, _target_user_id)


func _anim_event(caster_actor: Model.Actor, tar_user_id: String, tar_pos: int, power_name: String, value: int) -> Dictionary:
	return _combat().anim_event(caster_actor, tar_user_id, tar_pos, power_name, value)


func _all_slots(actor: Model.Actor) -> Array:
	return actor.battle_slot.filter(func(slot): return slot != null)


func _damage_slot(slot: Model.Slot, damage: int, events: Array, src_slot: Model.Slot = null, damage_type: String = "others", armor_first: bool = false) -> int:
	return _combat().damage_slot(slot, damage, events, src_slot, damage_type, armor_first)


func _trigger_spoils(actor: Model.Actor) -> Array:
	return _combat().trigger_spoils(actor)


func _after_sacrifice(actor: Model.Actor) -> void:
	var spoils_events: Array = _trigger_spoils(actor)
	if not spoils_events.is_empty():
		_push("cmd_battle_attack", {"event_list": spoils_events, "is_fight_stage": false})
	check_game_over()


func _run_attack_phase(actor: Model.Actor) -> void:
	_combat().run_attack_phase(actor)


func _slot_attack_magic(attacker: Model.Slot, defenders: Model.Actor, events: Array) -> bool:
	return _combat().slot_attack_magic(attacker, defenders, events)


func _get_front_slot(actor: Model.Actor) -> Model.Slot:
	return _combat().get_front_slot(actor)


func _prepare_attack_auras(attacking: Model.Actor) -> void:
	_status().prepare_attack_auras(attacking)


## Scripted encounter helpers kept for tests; mechanics live in
## BattleEncounterSystem.
func _fire_enemy_power() -> void:
	_encounter().fire_enemy_power()


func _count_tokens(actor: Model.Actor, card_id: String) -> int:
	return _encounter().count_tokens(actor, card_id)


func _enemy_below_half() -> bool:
	return _encounter().enemy_below_half()


func _summon_token(actor: Model.Actor, token_key: String) -> bool:
	return _encounter().summon_token(actor, token_key)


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


# Do not cache the helper on the engine: BattleAI holds a strong engine
# reference, so an engine-side cache would form a RefCounted cycle and leak.
func _ai_helper() -> BattleAI:
	return BattleAI.new(self)


# ============================================================ deck loading ===

# dup-ok: monster and item loading loops mirror the same deck schema with different slot fields
func _load_actor(actor: Model.Actor, deck: Variant, side: String) -> void:
	if deck is not Dictionary:
		deck = {}
	var monster_ids: Array = deck.get("monsters", [])
	var item_ids: Array = deck.get("items", [])
	actor.monster_card = []
	actor.item_card = []
	var serial := 0
	var hp_bonus := maxi(0, int(opts.get("enemy_hp_bonus", 0))) if side == "enemy" else 0
	for card_id in monster_ids:
		serial += 1
		var def: Dictionary = cards.get(str(card_id), {})
		if side == "player":
			def = _forged_card_def(def, str(card_id))
		if not def.is_empty():
			var card: Dictionary = _make_card_instance(def, "%s_%03d" % [side, serial], actor.user_id)
			card["hp"] = int(card.get("hp", 0)) + hp_bonus
			actor.monster_card.append(card)
	serial = 0
	for card_id in item_ids:
		serial += 1
		var def: Dictionary = cards.get(str(card_id), {})
		if side == "player":
			def = _forged_card_def(def, str(card_id))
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


## Campaign Forge camp reward: a forged player card enters every later battle
## with +2 HP (extra durability for equips and +2 armor for armor cards) and
## costs 1 less (never below 0).
func _forged_card_def(def: Dictionary, card_id: String) -> Dictionary:
	var upgrades = opts.get("player_upgrades", {})
	if def.is_empty() or not (upgrades is Dictionary) or int(upgrades.get(card_id, 0)) <= 0:
		return def
	if not def.has("hp"):
		return def
	var forged: Dictionary = def.duplicate(true)
	forged["hp"] = int(forged.get("hp", 0)) + 2
	if forged.has("cost"):
		forged["cost"] = maxi(0, int(forged.get("cost", 0)) - 1)
	return forged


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
	var instance := {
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
	var lore := str(definition.get("lore", ""))
	if not lore.is_empty():
		instance["lore"] = lore
	if not definition.has("hp"):
		instance.erase("hp")
	return instance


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
