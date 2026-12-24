extends Node

## Visual execution of battle event payloads. BattlePlayback keeps the command
## queue, command handlers and authoritative catch-up sync; this helper owns
## attack event playback, lunge state and movement/effect tweens. It reads the
## engine only to resolve command sides and never mutates engine state.

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleBoardView = preload("res://scripts/ui/battle/battle_board_view.gd")
const BattleHudView = preload("res://scripts/ui/battle/battle_hud_view.gd")
const BattleEffects = preload("res://scripts/ui/battle/battle_effects.gd")
const BattleLog = preload("res://scripts/ui/battle/battle_log.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")

const C_BLUE := BattleEffects.FX_BLUE
const C_RED := BattleEffects.FX_RED
const C_GOLD := BattleEffects.FX_GOLD
const C_GREEN := BattleEffects.FX_GREEN
const C_PURPLE := BattleEffects.FX_PURPLE

var engine: BattleEngine = null
var board: BattleBoardView = null  # dup-ok: shared playback collaborator field
var hud: BattleHudView = null
var effects: BattleEffects = null
var battle_log: BattleLog = null
var speed := 1.0
var _returning: Dictionary = {}


func bind_views(
	new_board: BattleBoardView, new_hud: BattleHudView, new_effects: BattleEffects, new_log: BattleLog
) -> void:
	board = new_board
	hud = new_hud
	effects = new_effects
	battle_log = new_log
	board.unit_shifted.connect(_on_unit_shifted)
	board.unit_removed.connect(forget_unit)


func setup(new_engine: BattleEngine) -> void:
	engine = new_engine
	_returning.clear()


func _on_unit_shifted(side: String, unit: Control) -> void:
	if _returning.has(unit):
		_returning[unit]["from"] = board.unit_origin(side, unit.pos)


## Drop lunge tracking for a unit that was rebuilt or moved by a sync.
func forget_unit(unit: Control) -> void:
	_returning.erase(unit)


## Play one attack command's event list, pairing melee anim events with lunges.
func play_attack(events: Array) -> void:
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
				await wait(0.04)
			continue
		await play_event(event)
	await _return_lungers()


func play_event(event: Dictionary) -> void:
	var type := str(event.get("type", ""))
	match type:
		"anim":
			await _play_anim(event)
		"damage":
			apply_damage(event)
			_schedule_returns()
			await get_tree().process_frame
		"heal":
			apply_heal(event)
			await get_tree().process_frame
		"armor":
			apply_armor(event)
			await get_tree().process_frame
		"dead":
			await apply_dead(event)
		"status":
			apply_status(event)
			await get_tree().process_frame
		"status_clear":
			apply_status_clear(event)
			await get_tree().process_frame
		"crystal":
			apply_crystal(event)
			await get_tree().process_frame
		"armor_block":
			effects.spawn_number(_event_position(event), "BLOCKED", C_BLUE)
			Sfx.play(self, "status", -4.0)
			await wait(0.05)
		"destroy":
			apply_destroy(event)
			await wait(0.05)
		"unsummon":
			await apply_unsummon(event)
		"swap":
			await apply_swap(event)
		_:
			await wait(0.02)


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
		battle_log.attack(
			str(attacker.card.get("name", "?")),
			str(target.card.get("name", "?")),
			power,
			int(event.get("value", 0))
		)
	match power:
		"melee":
			# Real melee pairs are handled in play_attack so the hit lands
			# at the point of impact instead of after the attacker returns.
			await wait(0.04)
		"ranged":
			if attacker != null and target != null:
				Sfx.play(self, "ranged", -3.0, randf_range(0.94, 1.06))
				await effects.projectile(attacker, target, Color("#ffd27a"))
			else:
				await wait(0.05)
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
				await wait(0.04)
		_:
			# thorns / counter / reflect / chance / entangle / crystal taps
			if target != null:
				effects.flash(target, C_RED, 0.08)
			if attacker != null and power in ["thorns", "counter", "reflect"]:
				effects.flash(attacker, Color("#ffb3a0"), 0.08)
			await wait(0.05)


func apply_damage(event: Dictionary) -> void:
	var side := _side_for(str(event.get("tar_user_id", "")))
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


func apply_heal(event: Dictionary) -> void:
	var unit = _unit_of(event.get("tar_user_id", ""), int(event.get("tar_pos", -1)))
	var value := int(event.get("value", 0))
	if unit != null:
		unit.set_hp(unit.hp + value)
		effects.flash(unit, C_GREEN, 0.12)
	effects.spawn_number(_event_position(event), "+%d" % value, C_GREEN)
	Sfx.play(self, "heal", -5.0, randf_range(0.96, 1.05))


func apply_armor(event: Dictionary) -> void:
	var side := _side_for(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var value := int(event.get("value", 0))
	var unit = board.units[side][pos]
	if unit != null:
		unit.set_armor(unit.armor + value)
		if unit.armor <= 0:
			unit.detach_item()
	effects.spawn_number(_event_position(event), "%+d ARMOR" % value, C_BLUE)


func apply_status(event: Dictionary) -> void:
	var side := _side_for(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = board.units[side][pos]
	if unit != null:
		var sname := str(event.get("power_name", ""))
		var statuses: Dictionary = unit.statuses.duplicate()
		statuses[sname] = int(event.get("round", 1))
		unit.set_statuses(statuses)
		effects.spawn_number(_event_position(event), sname.to_upper(), C_PURPLE)
		Sfx.play(self, "status", -6.0)


func apply_status_clear(event: Dictionary) -> void:
	var side := _side_for(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = board.units[side][pos] if pos >= 0 and pos < 3 else null
	if unit == null:
		return
	var sname := str(event.get("power_name", ""))
	if sname.is_empty() or not unit.statuses.has(sname):
		return
	var statuses: Dictionary = unit.statuses.duplicate()
	statuses.erase(sname)
	unit.set_statuses(statuses)
	effects.spawn_number(_event_position(event), "CURED", C_GREEN)
	Sfx.play(self, "status", -6.0)


func apply_crystal(event: Dictionary) -> void:
	var side := _side_for(str(event.get("tar_user_id", "")))
	var delta := int(event.get("value", 0))
	hud.adjust_crystal_count(side, delta)
	hud.render_crystals()
	if side == "player":
		effects.spawn_number(crystal_float_anchor(), "%+d" % delta, Color("#7ee0ff"))
		Sfx.play(self, "crystal" if delta >= 0 else "status", -5.0)


func apply_dead(event: Dictionary) -> void:
	var side := _side_for(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = board.units[side][pos] if pos >= 0 and pos < 3 else null
	if unit != null:
		battle_log.destroyed(str(unit.card.get("name", "A unit")))
		var tint := Color(str(unit.card.get("tint", "#d8aa5c")))
		effects.burst(board.unit_position(side, pos), tint.lerp(C_GOLD, 0.4), 9, 62.0)
		Sfx.play(self, "death", -3.0, randf_range(0.92, 1.08))
		effects.shake(6.0)
	await board.kill_unit(side, pos)
	hud.adjust_monster_total(side, -1)
	await board.compact(side)


func apply_destroy(event: Dictionary) -> void:
	var unit = _unit_of(event.get("tar_user_id", ""), int(event.get("tar_pos", -1)))
	if unit != null:
		unit.detach_item()
		unit.set_armor(0)
		var pos := int(event.get("tar_pos", -1))
		effects.spawn_number(
			board.unit_position(_side_for(str(event.get("tar_user_id", ""))), pos),
			"SHATTERED",
			C_BLUE
		)
		Sfx.play(self, "status", -5.0)


func apply_unsummon(event: Dictionary) -> void:
	var side := _side_for(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = board.units[side][pos]
	Sfx.play(self, "spell", -6.0, 0.82)
	if unit != null:
		var tw := create_tween()
		tw.tween_property(unit, "modulate:a", 0.0, _dur(0.12))
		tw.parallel().tween_property(unit, "position", unit.position + Vector2(0, 26), _dur(0.12))
		tw.tween_callback(unit.queue_free)
		await tw.finished
		board.clear_unit(side, pos)
	hud.adjust_monster_total(side, 1)
	await board.compact(side)


func apply_swap(event: Dictionary) -> void:
	var side := _side_for(str(event.get("tar_user_id", "")))
	var src_pos := int(event.get("src_pos", -1))
	var tar_pos := int(event.get("tar_pos", -1))
	if not board.swap_unit_slots(side, src_pos, tar_pos):
		return
	var a = board.units[side][tar_pos]
	var b = board.units[side][src_pos]
	var pos_a := board.unit_origin(side, src_pos)
	var pos_b := board.unit_origin(side, tar_pos)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(a, "position", pos_b, _dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(b, "position", pos_a, _dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


## Pop a freshly spawned unit in after an authoritative board sync.
func fade_in_unit(unit: Control) -> void:
	unit.modulate.a = 0.0
	unit.scale = Vector2(0.82, 0.82)
	var tw := create_tween()
	tw.tween_property(unit, "modulate:a", 1.0, _dur(0.14))
	tw.parallel().tween_property(unit, "scale", Vector2.ONE, _dur(0.16)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished


func animate_deploy(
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


func animate_attach(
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
		await wait(0.03)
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
	battle_log.attack(
		str(attacker.card.get("name", "?")),
		str(target.card.get("name", "?")),
		"melee",
		int(event.get("value", 0))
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
	await wait(0.14)


func _reset_z(unit) -> void:
	if is_instance_valid(unit):
		unit.z_index = 0


# ------------------------------------------------------------------- timing

func wait(base: float) -> void:
	var duration := _dur(base)
	if duration <= 0.005:
		await get_tree().process_frame
		return
	await get_tree().create_timer(duration).timeout


func _dur(base: float) -> float:
	return base * speed


# ------------------------------------------------------------------ lookups

func _side_for(user_id: String) -> String:
	var own_id := str(engine.own.user_id) if engine != null else ""
	return "player" if user_id == own_id else "enemy"


func _unit_of(user_id: String, pos: int) -> Control:
	if pos < 0 or pos >= 3:
		return null
	return board.units[_side_for(str(user_id))][pos]


func _event_position(event: Dictionary) -> Vector2:
	var side := _side_for(str(event.get("tar_user_id", "")))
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


func crystal_float_anchor() -> Vector2:
	if hud.crystal_host == null:
		return Vector2.ZERO
	var local := hud.crystal_host.gem_top_center() - Vector2(0, 34)
	var world := hud.crystal_host.get_global_transform() * local
	return board.to_board(world)
