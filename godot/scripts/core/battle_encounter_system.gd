extends RefCounted

## Scripted enemy encounter powers and their damage modifier hook.
## The engine creates this collaborator per call and never caches it, so its
## strong engine reference stays acyclic. Use BattleEngine as the facade.

const Model = preload("res://scripts/core/battle_model.gd")

const OVERGROWTH_DOUBLE_ROUND := 5
const OVERGROWTH_MAX_SAPLINGS := 2
const TOKEN_UID_MIN := 1000
const TOKEN_UID_MAX := 9999

var eng = null


func _init(engine_ref) -> void:
	eng = engine_ref


## Tiers 3-5 set round_shift = 1 so enemy powers start one round earlier.
func _round_shift() -> int:
	return maxi(0, int(eng.enemy_power.get("round_shift", 0))) if eng.enemy_power is Dictionary else 0


## Board-only subset of the Lua campaign powers (FireCampaignPower), adapted
## to the deck-wipeout mode. There is no hero HP: "below half HP" means the
## enemy holds fewer than half of its starting monsters (deck + hand + board).
## Configured per encounter as setup.enemy_power = {"id": "muster", ...}.
## Runtime state (start_total and one-shot flags) lives on the engine's copy only.
func fire_enemy_power() -> void:
	if eng.enemy_power.is_empty():
		return
	var board_changed := false
	match str(eng.enemy_power.get("id", "")):
		"muster":
			board_changed = fire_muster()
		"plunder":
			fire_plunder()
		"bloodlust":
			board_changed = fire_bloodlust()
		"overgrowth":
			board_changed = fire_overgrowth()
		"flamewave":
			board_changed = fire_flamewave()
		"toll":
			board_changed = fire_toll()
	if board_changed:
		eng._push_board_sync()


## Warding reduces strong enemy damage taken from melee, ranged and magic hits.
func reduce_incoming_damage(target_slot: Model.Slot, src_slot: Model.Slot, damage_type: String, damage: int) -> int:
	if str(eng.enemy_power.get("id", "")) == "warding" and target_slot.actor == eng.enemy and src_slot != null and damage_type in ["melee", "ranged", "magic"] and damage >= 3:
		return damage - 1
	return damage


func fire_muster() -> bool:
	var first := maxi(1, 3 - _round_shift())
	if eng.round != first and eng.round != first + 1:
		return false
	if summon_token(eng.enemy, "whelp"):
		return true
	# A full board has no lane for the Whelp. The horn rallies the pack instead.
	if eng.enemy.get_cur_monster_slot_pos() >= 0:
		return false
	return add_enemy_board_attack(1)


func fire_plunder() -> void:
	if eng.round < maxi(1, 2 - _round_shift()) or eng.own.cur_crystal <= 0:
		return
	eng.own.cur_crystal -= 1
	eng.enemy.cur_crystal += 1
	eng._push("cmd_battle_attack", {
		"event_list": [{"type": "crystal", "tar_user_id": eng.own.user_id, "value": -1}],
		"is_fight_stage": false,
	})


func fire_bloodlust() -> bool:
	if eng.round < maxi(1, 4 - _round_shift()) or bool(eng.enemy_power.get("used", false)):
		return false
	eng.enemy_power["used"] = true
	return add_enemy_board_attack(1)


func fire_overgrowth() -> bool:
	# "Still fed" = the enemy has cards left in deck or hand. Cap total
	# Saplings per battle so tokens cannot stall the enemy deck forever.
	var hand_count: int = eng.enemy.hand_card.filter(func(card): return card != null).size()
	var still_fed: bool = (eng.enemy.monster_card.size() + eng.enemy.item_card.size() + hand_count) > 0
	var double_round := maxi(1, OVERGROWTH_DOUBLE_ROUND - _round_shift())
	var count: int = OVERGROWTH_MAX_SAPLINGS if still_fed and eng.round >= double_round else (1 if still_fed else 0)
	var grown := int(eng.enemy_power.get("saplings_grown", 0))
	var summoned := false
	for _i in range(count):
		if grown >= OVERGROWTH_MAX_SAPLINGS or not summon_token(eng.enemy, "sapling"):
			break
		grown += 1
		summoned = true
	if summoned:
		eng.enemy_power["saplings_grown"] = grown
	return summoned


## Burn every player board unit. Armor absorbs the hit first (Flame Wave).
func damage_own_board(amount: int, armor_first: bool = false) -> void:
	var events: Array = []
	# Snapshot the board: a death compacts eng.own.battle_slot mid-loop.
	for slot in eng._all_slots(eng.own):
		if slot.monster != null:
			eng._damage_slot(slot, amount, events, null, "others", armor_first)
	if not events.is_empty():
		eng._push("cmd_battle_attack", {"event_list": events, "is_fight_stage": false})


func fire_flamewave() -> bool:
	var first_wave := maxi(1, 3 - _round_shift())
	if eng.round >= first_wave and (eng.round - first_wave) % 3 == 0:
		damage_own_board(1, true)
	return mark_below_half_once("enraged") and add_enemy_board_attack(1)


func fire_toll() -> bool:
	if eng.round >= maxi(1, 3 - _round_shift()):
		var events: Array = []
		var front: Model.Slot = eng._get_front_slot(eng.own)
		var drained: int = 0
		if front != null and front.monster != null:
			drained = eng._damage_slot(front, 1, events)
		if drained > 0:
			var wounded: Model.Slot = most_wounded_slot(eng.enemy)
			if wounded != null:
				eng._heal_slot(wounded, 1, events)
		if not events.is_empty():
			eng._push("cmd_battle_attack", {"event_list": events, "is_fight_stage": false})
	if not mark_below_half_once("eclipse_used"):
		return false
	var summoned := 0
	for _i in range(2):
		if not summon_token(eng.enemy, "wraith"):
			break
		summoned += 1
	return summoned > 0


## True when the enemy holds fewer than half of its starting monsters.
func enemy_below_half() -> bool:
	var start_total := maxi(1, int(eng.enemy_power.get("start_total", 1)))
	return eng.enemy.get_monster_total() * 2 < start_total


## Mark a one-shot below-half enemy power and return true only the first time.
func mark_below_half_once(key: String) -> bool:
	if bool(eng.enemy_power.get(key, false)) or not enemy_below_half():
		return false
	eng.enemy_power[key] = true
	return true


func count_tokens(actor: Model.Actor, card_id: String) -> int:
	var count := 0
	for slot in actor.battle_slot:
		if slot != null and slot.monster != null and str(slot.monster.get("id", "")) == card_id:
			count += 1
	return count


func most_wounded_slot(actor: Model.Actor) -> Model.Slot:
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
## first empty slot. Returns false when the card or board is unavailable.
func summon_token(actor: Model.Actor, token_key: String) -> bool:
	var token_def: Dictionary = eng.cards.get("tok_" + token_key, {})
	if token_def.is_empty():
		return false
	var pos := actor.get_cur_monster_slot_pos()
	if pos < 0:
		return false
	var uid := "tok_%s_%d_%d" % [token_key, eng.round, eng.rng.randi_range(TOKEN_UID_MIN, TOKEN_UID_MAX)]
	var card: Dictionary = eng._make_card_instance(token_def, uid, actor.user_id)
	eng._deploy_monster(actor, card, pos)
	return true


## Permanently raise every enemy creature's attack; false when board empty.
func add_enemy_board_attack(amount: int) -> bool:
	var n := 0
	for slot in eng.enemy.battle_slot:
		if slot != null and slot.monster != null:
			slot.add_attack(amount)
			n += 1
	return n > 0
