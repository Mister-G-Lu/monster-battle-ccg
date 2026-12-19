extends Node

## Sequential battle command player. It drains the engine command stream one
## command at a time, drives board/HUD/effects collaborators, and emits
## `playback_finished` and `battle_over` for the presenter to forward.

signal playback_finished()
signal battle_over(winner: String)

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleBoardView = preload("res://scripts/ui/battle_board_view.gd")
const BattleHudView = preload("res://scripts/ui/battle_hud_view.gd")
const BattleEffects = preload("res://scripts/ui/battle_effects.gd")
const Sfx = preload("res://scripts/ui/sfx.gd")

const MUTED := Color("#9aabc6")
const C_BLUE := BattleEffects.FX_BLUE
const C_RED := BattleEffects.FX_RED
const C_GOLD := BattleEffects.FX_GOLD
const C_GREEN := BattleEffects.FX_GREEN
const C_PURPLE := BattleEffects.FX_PURPLE

var engine: BattleEngine = null
var board: BattleBoardView = null
var hud: BattleHudView = null
var effects: BattleEffects = null
var speed := 1.0
var busy := false

var _queue: Array = []
var _playing := false
var _returning: Dictionary = {}


func bind(new_board: BattleBoardView, new_hud: BattleHudView, new_effects: BattleEffects) -> void:
	board = new_board
	hud = new_hud
	effects = new_effects
	board.unit_shifted.connect(_on_unit_shifted)
	board.unit_removed.connect(_on_unit_removed)


func setup(new_engine: BattleEngine) -> void:
	engine = new_engine
	_queue.clear()
	_returning.clear()
	_playing = false
	busy = false


func _on_unit_shifted(side: String, unit: Control) -> void:
	if _returning.has(unit):
		_returning[unit]["from"] = board.unit_origin(side, unit.pos)


func _on_unit_removed(unit: Control) -> void:
	_returning.erase(unit)


## Enqueue engine commands; drains one at a time with tweens.
func enqueue(commands: Array) -> void:
	if commands.is_empty():
		playback_finished.emit()
		return
	_queue.append_array(commands)
	if _playing:
		return
	_playing = true
	busy = true
	_drain()


func clear_pending() -> void:
	_queue.clear()
	_playing = false
	busy = false


func _drain() -> void:
	while not _queue.is_empty():
		var cmd: Dictionary = _queue.pop_front()
		await _play_command(cmd)
	_playing = false
	busy = false
	_sync_from_engine()
	playback_finished.emit()


# ------------------------------------------------------------- cmd handlers

func _play_command(cmd: Dictionary) -> void:
	var cmd_name := str(cmd.get("cmd", ""))
	var data: Dictionary = cmd.get("data", {}) if cmd.get("data", {}) is Dictionary else {}
	match cmd_name:
		"cmd_battle_start":
			hud.set_status(str(data.get("subtitle", "")) if data.has("subtitle") else "Battle joined.")
		"cmd_battle_init":
			_apply_init(data)
		"cmd_battle_round":
			_apply_round(data)
		"cmd_battle_prepa":
			await _apply_prepa(data)
		"cmd_battle_phase":
			var player_attack := _side_of(str(data.get("user_id", ""))) == "player"
			hud.set_status("Your creatures attack." if player_attack else "Enemy creatures attack.")
			effects.show_banner("YOUR ATTACK" if player_attack else "ENEMY ATTACK", C_BLUE if player_attack else C_RED, 0.18, false)
		"cmd_battle_move":
			await _apply_move(data)
		"cmd_battle_punish":
			await _apply_punish(data)
		"cmd_battle_discard":
			await _apply_discard(data)
		"cmd_battle_attack":
			await _apply_attack(data)
		"cmd_battle_sync":
			await _apply_sync(data)
		"cmd_battle_over":
			await _apply_over(data)
		"cmd_battle_standby":
			pass
		_:
			push_warning("battle_playback: unknown command %s" % cmd_name)


func _apply_init(data: Dictionary) -> void:
	for info in [data.get("player1", {}), data.get("player2", {})]:
		if info is not Dictionary:
			continue
		var side := _side_of(str(info.get("user_id", "")))
		var hand: Array = _hand_from_cards(info.get("hand_card", []), false)
		_store_hand_and_piles(side, hand, info)
		hud.totals[side] = int(info.get("monster_len", 0)) + _hand_monster_count(hand)
		hud.crystals[side] = BattleEngine.STARTING_CRYSTALS
	hud.render_crystals()
	hud.render_hand(engine, -1, {"own": [], "enemy": []}, not busy)


func _apply_round(data: Dictionary) -> void:
	var value := int(data.get("round", 1))
	if hud.round_label != null:
		hud.round_label.text = "ROUND %02d / %02d" % [value, int(engine.opts.get("max_rounds", 50))]


func _apply_prepa(data: Dictionary) -> void:
	var side := _side_of(str(data.get("user_id", "")))
	hud.crystals[side] = int(data.get("sync_crystal", hud.crystals[side]))
	hud.render_crystals()
	if side == "player":
		if engine.round == 1:
			hud.set_status("Deploy or equip, then end the turn. The enemy attacks first.")
		else:
			hud.set_status("Play cards, then end the turn to auto-attack.")
		hud.log_line("— Your turn · %d crystal —" % hud.crystals["player"])
		Sfx.play(self, "turn", -8.0, 1.05)
		await effects.show_banner("YOUR TURN", C_BLUE, 0.08)
	else:
		hud.set_status("Enemy turn…")
		hud.log_line("— Enemy turn —")
		Sfx.play(self, "turn", -8.0, 0.92)
		await effects.show_banner("ENEMY TURN", C_RED, 0.08)


func _apply_move(data: Dictionary) -> void:
	var src_side := _side_of(str(data.get("src_user_id", "")))
	var desc_side := _side_of(str(data.get("desc_user_id", "")))
	var src_pos := int(data.get("src_hand_pos", -1))
	var target_pos := int(data.get("desc_slot_pos", -1))
	var new_card = data.get("new_card", null)
	var played = hud.hand_cards[src_side][src_pos] if src_pos >= 0 and src_pos < 4 else null
	hud.crystals[src_side] = int(data.get("sync_crystal", hud.crystals[src_side]))
	hud.render_crystals()

	if played is Dictionary and not played.is_empty():
		var verb := "deployed"
		match str(played.get("type", "")):
			"equip", "armor":
				verb = "equipped"
			"consume":
				verb = "used"
		hud.log_line(
			"%s %s %s."
			% ["You" if src_side == "player" else "Enemy", verb, str(played.get("name", "a card"))]
		)
		if str(played.get("type", "")) == "monster":
			await _animate_deploy(src_side, desc_side, src_pos, target_pos, played)
		else:
			await _animate_attach(src_side, desc_side, src_pos, target_pos, played)
	hud.set_hand(src_side, src_pos, new_card)


func _animate_deploy(
	src_side: String, desc_side: String, src_pos: int, target_pos: int, played: Dictionary
) -> void:
	Sfx.play(self, "deploy", -4.0, randf_range(0.95, 1.05))
	# The engine shifts residents right when deploying into an occupied slot
	# (DeployMonster); mirror it so no unit view is overwritten or orphaned.
	var shifted := board.shift_residents_right(desc_side, target_pos)
	var unit := board.spawn_unit(desc_side, target_pos, played, int(played.get("hp", 1)), 0, null)
	var target := board.unit_origin(desc_side, target_pos)
	if src_side == "player" and src_pos >= 0 and src_pos < 4:
		# The hand card flies from its button into the slot frame.
		unit.position = _hand_center(src_pos) - unit.size * 0.5
		unit.scale = Vector2(0.72, 0.72)
		unit.modulate.a = 0.85
	else:
		# Enemy deploys drop in from above the enemy row.
		unit.position = target + Vector2(0, -44)
		unit.modulate.a = 0.0
		unit.scale = Vector2(0.86, 0.86)
	var tw := create_tween()
	tw.set_parallel(true)
	for resident in shifted:
		tw.tween_property(resident, "position", board.unit_origin(desc_side, resident.pos), _dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(unit, "position", target, _dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(unit, "scale", Vector2.ONE, _dur(0.20)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(unit, "modulate:a", 1.0, _dur(0.10))
	await tw.finished
	effects.burst(board.unit_position(desc_side, target_pos), C_GOLD if desc_side == "player" else C_RED, 5, 44.0)


func _animate_attach(
	src_side: String, desc_side: String, src_pos: int, target_pos: int, played: Dictionary
) -> void:
	var card_type := str(played.get("type", ""))
	if src_side == "player" and src_pos >= 0 and src_pos < 4:
		var ghost := effects.make_ghost(played, _hand_center(src_pos))
		var target := board.unit_origin(desc_side, target_pos)
		var tw := create_tween()
		tw.tween_property(ghost, "position", target, _dur(0.11)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(ghost, "modulate:a", 0.15, _dur(0.11))
		tw.tween_callback(ghost.queue_free)
		await tw.finished
	else:
		await _wait(0.03)
	if card_type == "equip" or card_type == "armor":
		var unit = board.units[desc_side][target_pos]
		Sfx.play(self, "equip", -4.0, randf_range(0.96, 1.05))
		if unit != null:
			unit.attach_item(played)
			unit.set_armor(int(played.get("hp", 0)) + _boost_value(played))
			await effects.pulse(unit, C_GOLD, 0.10)
	elif card_type == "consume":
		var unit = board.units[desc_side][target_pos]
		Sfx.play(self, "spell", -4.0, randf_range(0.96, 1.05))
		if unit != null:
			effects.burst(board.unit_position(desc_side, target_pos), C_PURPLE, 6, 40.0)
			await effects.pulse(unit, C_PURPLE, 0.09)


## Turn skipped with no creature on the board: the engine sacrificed one of
## our cards (deck first, then hand). Show it and keep hud.piles/hud.totals in step.
func _apply_punish(data: Dictionary) -> void:
	var side := _side_of(str(data.get("user_id", "")))
	var card = data.get("card", null)
	var from := str(data.get("from", ""))
	var card_name := str(card.get("name", "a card")) if card is Dictionary else "a card"
	var place := "hand" if from == "hand" else "deck"
	if from == "monster_deck":
		hud.piles[side]["monster"] = maxi(0, int(hud.piles[side]["monster"]) - 1)
		hud.totals[side] = maxi(0, int(hud.totals[side]) - 1)
	elif from == "item_deck":
		hud.piles[side]["item"] = maxi(0, int(hud.piles[side]["item"]) - 1)
	elif from == "hand" and card is Dictionary:
		var hand_pos := int(card.get("hand_pos", -1))
		if hand_pos < 0 or hand_pos >= 4:
			for index in range(4):
				var held = hud.hand_cards[side][index]
				if held is Dictionary and str(held.get("uid", "")) == str(card.get("uid", "")):
					hand_pos = index
					break
		if hand_pos >= 0 and hand_pos < 4:
			hud.set_hand(side, hand_pos, null)
		if str(card.get("type", "")) == "monster":
			hud.totals[side] = maxi(0, int(hud.totals[side]) - 1)
	var owner_word := "your" if side == "player" else "the enemy"
	var notice := "NO CREATURE ON THE FIELD — %s was sacrificed from %s %s." % [card_name, owner_word, place]
	hud.log_line("No creature on the field — %s was sacrificed from %s %s." % [card_name, owner_word, place])
	hud.set_status(notice)
	effects.spawn_number(_crystal_float_anchor(), "-1 CARD", C_RED, true)
	Sfx.play(self, "error", -4.0)
	await effects.show_banner("HAND PENALTY" if place == "hand" else "DECK PENALTY", C_RED, 0.45)


func _apply_discard(data: Dictionary) -> void:
	var src_side := _side_of(str(data.get("src_user_id", "")))
	if src_side == "player":
		hud.set_status("YOUR TURN — sacrifice complete")
	hud.crystals[src_side] = int(data.get("sync_crystal", hud.crystals[src_side]))
	hud.render_crystals()
	for info in data.get("discard_info_list", []):
		if info is not Dictionary:
			continue
		var pos := int(info.get("pos", -1))
		var new_card = info.get("new_card", null)
		if bool(info.get("is_hand", true)):
			var played = hud.hand_cards[src_side][pos] if pos >= 0 and pos < 4 else null
			if played is Dictionary:
				hud.log_line(
					"%s sacrificed %s."
					% ["You" if src_side == "player" else "Enemy", str(played.get("name", "a card"))]
				)
			hud.set_hand(src_side, pos, new_card)
			if played is Dictionary and str(played.get("type", "")) == "monster":
				hud.totals[src_side] = maxi(0, hud.totals[src_side] - 1)
		else:
			var unit = board.units[src_side][pos]
			if unit != null:
				hud.log_line("%s sacrificed %s on the field." % ["You" if src_side == "player" else "Enemy", str(unit.card.get("name", "a unit"))])
				await board.kill_unit(src_side, pos)
				# Board sacrifices always remove a monster (items never sit alone).
				hud.totals[src_side] = maxi(0, hud.totals[src_side] - 1)
			await board.compact(src_side)


func _apply_attack(data: Dictionary) -> void:
	var events: Array = data.get("event_list", [])
	var index := 0
	while index < events.size():
		var event = events[index]
		index += 1
		if event is not Dictionary:
			continue
		if str(event.get("type", "")) == "anim" and str(event.get("power_name", "")) == "melee":
			var attacker = _unit_of(event.get("src_user_id", ""), int(event.get("src_pos", -1)))
			var target = _unit_of(event.get("tar_user_id", ""), int(event.get("tar_pos", -1)))
			if attacker != null and target != null:
				await _begin_lunge(attacker, target, event)
			else:
				await _wait(0.04)
			continue
		await _play_event(event)
	await _return_lungers()


func _play_event(event: Dictionary) -> void:
	var type := str(event.get("type", ""))
	match type:
		"anim":
			await _play_anim(event)
		"damage":
			_apply_damage(event)
			_schedule_returns()
			await get_tree().process_frame
		"heal":
			_apply_heal(event)
			await get_tree().process_frame
		"armor":
			_apply_armor(event)
			await get_tree().process_frame
		"dead":
			await _apply_dead(event)
		"status":
			_apply_status(event)
			await get_tree().process_frame
		"crystal":
			_apply_crystal(event)
			await get_tree().process_frame
		"armor_block":
			effects.spawn_number(_event_position(event), "BLOCKED", C_BLUE)
			Sfx.play(self, "status", -4.0)
			await _wait(0.05)
		"destroy":
			_apply_destroy(event)
			await _wait(0.05)
		"unsummon":
			await _apply_unsummon(event)
		"swap":
			await _apply_swap(event)
		_:
			await _wait(0.02)


func _play_anim(event: Dictionary) -> void:
	var power := str(event.get("power_name", ""))
	var attacker = _unit_of(event.get("src_user_id", ""), int(event.get("src_pos", -1)))
	var target = _unit_of(event.get("tar_user_id", ""), int(event.get("tar_pos", -1)))
	if power in ["melee", "ranged", "magic", "heal", "heal_all", "damage", "damage_all"]:
		var cue_at := _event_position(event)
		if attacker != null:
			cue_at = board.board_layer.get_global_transform().affine_inverse() * attacker.get_global_rect().get_center()
		effects.action_cue(cue_at, power, int(event.get("value", 0)))
	if attacker != null and target != null and power in ["melee", "ranged", "magic"]:
		hud.log_line(
			"%s → %s · %s %d"
			% [
				str(attacker.card.get("name", "?")),
				str(target.card.get("name", "?")),
				power.to_upper(),
				int(event.get("value", 0)),
			]
		)
	match power:
		"melee":
			# Real melee pairs are handled in _apply_attack so the hit lands
			# at the point of impact instead of after the attacker returns.
			await _wait(0.04)
		"ranged":
			if attacker != null and target != null:
				Sfx.play(self, "ranged", -3.0, randf_range(0.94, 1.06))
				await effects.projectile(attacker, target, Color("#ffd27a"))
			else:
				await _wait(0.05)
		"magic":
			Sfx.play(self, "magic", -4.0, randf_range(0.95, 1.05))
			if target != null:
				await effects.pulse(target, C_PURPLE, 0.10)
			if attacker != null:
				effects.flash(attacker, C_PURPLE, 0.08)
		"heal", "heal_all":
			if target != null:
				await effects.pulse(target, C_GREEN, 0.10)
			else:
				await _wait(0.04)
		_:
			# thorns / counter / reflect / chance / entangle / crystal taps
			if target != null:
				effects.flash(target, C_RED, 0.08)
			if attacker != null and power in ["thorns", "counter", "reflect"]:
				effects.flash(attacker, Color("#ffb3a0"), 0.08)
			await _wait(0.05)


func _apply_damage(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var value := int(event.get("value", 0))
	var unit = board.units[side][pos] if pos >= 0 and pos < 3 else null
	if unit != null and is_instance_valid(unit):
		unit.set_hp(unit.hp - value)
		effects.flash(unit, C_RED, 0.12)
		effects.nudge(unit)
	effects.spawn_number(_event_position(event), "-%d" % value, C_RED, value >= 4)
	Sfx.play(self, "hit", -2.0, randf_range(0.92, 1.08))
	if value >= 4:
		effects.shake(7.0)


func _apply_heal(event: Dictionary) -> void:
	var unit = _unit_of(event.get("tar_user_id", ""), int(event.get("tar_pos", -1)))
	var value := int(event.get("value", 0))
	if unit != null:
		unit.set_hp(unit.hp + value)
		effects.flash(unit, C_GREEN, 0.12)
	effects.spawn_number(_event_position(event), "+%d" % value, C_GREEN)
	Sfx.play(self, "heal", -5.0, randf_range(0.96, 1.05))


func _apply_armor(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var value := int(event.get("value", 0))
	var unit = board.units[side][pos]
	if unit != null:
		unit.set_armor(unit.armor + value)
		if unit.armor <= 0:
			unit.detach_item()
	effects.spawn_number(_event_position(event), "%+d ARMOR" % value, C_BLUE)


func _apply_status(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = board.units[side][pos]
	if unit != null:
		var sname := str(event.get("power_name", ""))
		var statuses: Dictionary = unit.statuses.duplicate()
		statuses[sname] = int(event.get("round", 1))
		unit.set_statuses(statuses)
		effects.spawn_number(_event_position(event), sname.to_upper(), C_PURPLE)
		Sfx.play(self, "status", -6.0)


func _apply_crystal(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var delta := int(event.get("value", 0))
	hud.crystals[side] = maxi(0, hud.crystals[side] + delta)
	hud.render_crystals()
	if side == "player":
		effects.spawn_number(_crystal_float_anchor(), "%+d" % delta, Color("#7ee0ff"))
		Sfx.play(self, "crystal" if delta >= 0 else "status", -5.0)


func _apply_dead(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = board.units[side][pos] if pos >= 0 and pos < 3 else null
	if unit != null:
		hud.log_line("%s was destroyed." % str(unit.card.get("name", "A unit")))
		var tint := Color(str(unit.card.get("tint", "#d8aa5c")))
		effects.burst(board.unit_position(side, pos), tint.lerp(C_GOLD, 0.4), 9, 62.0)
		Sfx.play(self, "death", -3.0, randf_range(0.92, 1.08))
		effects.shake(6.0)
	await board.kill_unit(side, pos)
	hud.totals[side] = maxi(0, hud.totals[side] - 1)
	await board.compact(side)


func _apply_destroy(event: Dictionary) -> void:
	var unit = _unit_of(event.get("tar_user_id", ""), int(event.get("tar_pos", -1)))
	if unit != null:
		unit.detach_item()
		unit.set_armor(0)
		var pos := int(event.get("tar_pos", -1))
		effects.spawn_number(board.unit_position(_side_of(str(event.get("tar_user_id", ""))), pos), "SHATTERED", C_BLUE)
		Sfx.play(self, "status", -5.0)


func _apply_unsummon(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = board.units[side][pos]
	Sfx.play(self, "spell", -6.0, 0.82)
	if unit != null:
		var tw := create_tween()
		tw.tween_property(unit, "modulate:a", 0.0, _dur(0.12))
		tw.parallel().tween_property(unit, "position", unit.position + Vector2(0, 26), _dur(0.12))
		tw.tween_callback(unit.queue_free)
		await tw.finished
		board.units[side][pos] = null
	hud.piles[side]["monster"] = int(hud.piles[side]["monster"]) + 1
	hud.totals[side] = hud.totals[side] + 1
	await board.compact(side)


func _apply_swap(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var src_pos := int(event.get("src_pos", -1))
	var tar_pos := int(event.get("tar_pos", -1))
	var a = board.units[side][src_pos]
	var b = board.units[side][tar_pos]
	if a == null or b == null:
		return
	board.units[side][src_pos] = b
	board.units[side][tar_pos] = a
	a.pos = tar_pos
	b.pos = src_pos
	var pos_a := board.unit_origin(side, src_pos)
	var pos_b := board.unit_origin(side, tar_pos)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(a, "position", pos_b, _dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(b, "position", pos_a, _dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func _apply_sync(data: Dictionary) -> void:
	for info in data.get("sync_actor_list", []):
		if info is not Dictionary:
			continue
		var side := _side_of(str(info.get("user_id", "")))
		var hand: Array = _hand_from_cards(info.get("hand_card_list", []), true)
		_store_hand_and_piles(side, hand, info)
		var total := int(info.get("monster_len", 0)) + _hand_monster_count(hand)
		for slot_info in info.get("battle_slot_list", []):
			total += 1
		hud.totals[side] = total
		hud.crystals[side] = int(info.get("crystal", hud.crystals[side]))
		# Rebuild board.units authoritatively; pop new ones in.
		var seen: Dictionary = {}
		for slot_info in info.get("battle_slot_list", []):
			if slot_info is not Dictionary:
				continue
			var pos := int(slot_info.get("pos", -1))
			if pos < 0 or pos >= 3:
				continue
			seen[pos] = true
			var monster: Dictionary = slot_info.get("monster", {})
			var hp := int(slot_info.get("cur_hp", 0))
			var armor := int(slot_info.get("cur_ad", 0))
			var unit = board.units[side][pos]
			if unit == null or unit.uid != str(monster.get("uid", "")):
				if unit != null:
					unit.queue_free()
					board.units[side][pos] = null
				var fresh := board.spawn_unit(side, pos, monster, hp, armor, null)
				fresh.modulate.a = 0.0
				fresh.scale = Vector2(0.82, 0.82)
				var tw := create_tween()
				tw.tween_property(fresh, "modulate:a", 1.0, _dur(0.14))
				tw.parallel().tween_property(fresh, "scale", Vector2.ONE, _dur(0.16)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				await tw.finished
			else:
				unit.set_hp(hp)
				unit.set_armor(armor)
				if unit.pos != pos:
					unit.pos = pos
					unit.position = board.unit_origin(side, pos)
					_returning.erase(unit)
				var item = slot_info.get("item", null)
				if item is Dictionary:
					unit.attach_item(item)
		for pos in range(3):
			if not seen.has(pos) and board.units[side][pos] != null:
				board.units[side][pos].queue_free()
				board.units[side][pos] = null
	hud.render_crystals()


func _apply_over(data: Dictionary) -> void:
	await _wait(0.12)
	var winner := str(data.get("win_user_id", ""))
	var text := "DEFEAT"
	var color := C_RED
	var log_line := "Defeat — your forces are wiped out."
	if winner == engine.own.user_id:
		text = "VICTORY"
		color = C_GOLD
		log_line = "Victory — the enemy deck is wiped out!"
		Sfx.play(self, "victory", -3.0)
	elif winner == "draw":
		text = "DRAW"
		color = MUTED
		log_line = "Draw."
	else:
		Sfx.play(self, "defeat", -3.0)
	hud.set_status(log_line)
	hud.log_line(log_line)
	await effects.show_banner(text, color, 0.42)
	battle_over.emit(winner)


## Dash into the target and stay there for the following damage event; the
## return tween starts on impact, so damage, flash and sound land together.
func _begin_lunge(attacker: Control, target: Control, event: Dictionary) -> void:
	if _returning.has(attacker):
		await _return_lunger(attacker)
	var from: Vector2 = attacker.position
	var delta: Vector2 = target.position - from
	var direction := delta.normalized() if delta.length() > 1.0 else Vector2.RIGHT
	var offset := direction * minf(78.0, maxf(36.0, delta.length() * 0.42))
	attacker.z_index = 4
	_returning[attacker] = {"from": from}
	var cue_at := board.board_layer.get_global_transform().affine_inverse() * attacker.get_global_rect().get_center()
	effects.action_cue(cue_at, "melee", int(event.get("value", 0)))
	hud.log_line(
		"%s → %s · MELEE %d"
		% [
			str(attacker.card.get("name", "?")),
			str(target.card.get("name", "?")),
			int(event.get("value", 0)),
		]
	)
	Sfx.play(self, "melee", -4.0, randf_range(0.94, 1.06))
	var tw := create_tween()
	tw.tween_property(attacker, "position", from + offset, _dur(0.08)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(attacker, "scale", Vector2(1.05, 1.05), _dur(0.08))
	await tw.finished


func _schedule_returns() -> void:
	if _returning.is_empty():
		return
	for unit in _returning.keys():
		var info: Dictionary = _returning[unit]
		_returning.erase(unit)
		if not is_instance_valid(unit):
			continue
		var tw := create_tween()
		tw.tween_interval(_dur(0.03))
		tw.tween_property(unit, "position", info.from, _dur(0.11)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(unit, "scale", Vector2.ONE, _dur(0.11)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_reset_z.bind(unit))


func _return_lunger(unit: Control) -> void:
	if not _returning.has(unit):
		return
	var info: Dictionary = _returning[unit]
	_returning.erase(unit)
	if not is_instance_valid(unit):
		return
	var tw := create_tween()
	tw.tween_property(unit, "position", info.from, _dur(0.07)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(unit, "scale", Vector2.ONE, _dur(0.07))
	await tw.finished
	unit.z_index = 0


func _return_lungers() -> void:
	if _returning.is_empty():
		return
	_schedule_returns()
	# Full return tween: 0.03 impact hold + 0.11 slide back.
	await _wait(0.14)


func _reset_z(unit) -> void:
	if is_instance_valid(unit):
		unit.z_index = 0


## Authoritative catch-up once the queue drains.
func _sync_from_engine() -> void:
	if engine == null:
		return
	if hud.enemy_info_label != null:
		var equipment: int = engine.enemy.get_equipment_total()
		hud.enemy_info_label.text = "ENEMY   ·   %d MONSTERS   ·   %d EQUIP   ·   %d OTHER" % [
			engine.enemy.get_monster_total(), equipment, engine.enemy.get_item_total() - equipment
		]
	for side in ["player", "enemy"]:
		var actor = engine.own if side == "player" else engine.enemy
		var hand: Array = [null, null, null, null]
		for index in range(4):
			hand[index] = actor.get_hand_card(index)
		hud.hand_cards[side] = hand
		hud.piles[side] = {"monster": actor.monster_card.size(), "item": actor.item_card.size()}
		hud.totals[side] = actor.get_monster_total()
		hud.crystals[side] = actor.cur_crystal
		for pos in range(3):
			var slot = actor.get_battle_card(pos)
			var unit = board.units[side][pos]
			if slot != null and slot.monster != null:
				if unit == null or unit.uid != str(slot.monster.get("uid", "")):
					if unit != null:
						unit.queue_free()
					board.units[side][pos] = board.spawn_unit(side, pos, slot.monster, slot.cur_hp, slot.cur_ad, slot.item)
				else:
					unit.set_hp(slot.cur_hp)
					unit.set_armor(slot.cur_ad)
					if slot.item != null:
						unit.attach_item(slot.item)
					else:
						unit.detach_item()
					unit.set_statuses(slot.status_map.duplicate())
					if unit.pos != pos or unit.position != board.unit_origin(side, pos):
						unit.pos = pos
						unit.position = board.unit_origin(side, pos)
						_returning.erase(unit)
			elif unit != null:
				unit.queue_free()
				board.units[side][pos] = null
	hud.render_crystals()
	board.prune_orphans()
	if hud.round_label != null:
		hud.round_label.text = "ROUND %02d / %02d" % [engine.round, int(engine.opts.get("max_rounds", 50))]




# ------------------------------------------------------------------- timing

func _dur(base: float) -> float:
	return base * speed


func _wait(base: float) -> void:
	var duration := _dur(base)
	if duration <= 0.005:
		await get_tree().process_frame
		return
	await get_tree().create_timer(duration).timeout


# ------------------------------------------------------------------ lookups

## Build a four-slot hand. Initial state uses explicit hand_pos only; sync
## snapshots pack cards without hand_pos into the first free slot.
func _hand_from_cards(cards: Array, pack_missing_pos: bool) -> Array:
	var hand: Array = [null, null, null, null]
	for card in cards:
		if not (card is Dictionary):
			continue
		var pos := int(card.get("hand_pos", -1))
		if pos < 0 and pack_missing_pos:
			pos = 0
			while pos < 4 and hand[pos] != null:
				pos += 1
		if pos >= 0 and pos < 4:
			hand[pos] = card
	return hand


func _hand_monster_count(hand: Array) -> int:
	var count := 0
	for card in hand:
		if card is Dictionary and str(card.get("type", "")) == "monster":
			count += 1
	return count


func _store_hand_and_piles(side: String, hand: Array, info: Dictionary) -> void:
	hud.hand_cards[side] = hand
	hud.piles[side] = {
		"monster": int(info.get("monster_len", 0)),
		"item": int(info.get("item_len", 0)),
	}


func _side_of(user_id: String) -> String:
	if engine != null and user_id == engine.own.user_id:
		return "player"
	return "enemy"


func _unit_of(user_id: String, pos: int):
	if pos < 0 or pos >= 3:
		return null
	return board.units[_side_of(user_id)][pos]


func _event_position(event: Dictionary) -> Vector2:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	if pos >= 0 and pos < 3:
		return board.unit_position(side, pos)
	return board.board_layer.size * 0.5


## Extra armor granted by an equip's "boost" power (Slot.SetItem).
func _boost_value(card: Dictionary) -> int:
	for power in card.get("power_list", []):
		if power is Dictionary and str(power.get("name", "")) == "boost":
			return int(power.get("value", 0))
	return 0


func _hand_center(pos: int) -> Vector2:
	var button: Control = hud.hand_buttons[pos]
	return board.control_center(button)


func _crystal_float_anchor() -> Vector2:
	if hud.crystal_host == null:
		return Vector2.ZERO
	var local := hud.crystal_host.gem_top_center() - Vector2(0, 34)
	var world := hud.crystal_host.get_global_transform() * local
	return board.to_board(world)
