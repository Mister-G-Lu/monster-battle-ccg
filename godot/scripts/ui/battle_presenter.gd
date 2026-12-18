extends Node

## Plays the engine's cmd_battle_* command stream as fast, smooth tweens.
##
## The engine mutates its state synchronously; this presenter catches up the
## visuals command by command, then does a silent authoritative sync from
## the engine when the queue drains (so playback drift can never corrupt
## game state). Timing targets (base, before the FAST multiplier):
##   deploy fly 0.18s · lane shift 0.13s · melee lunge 0.08s (the hit lands
##   at impact, return 0.11s) · death fade 0.12s · banners ~0.27s ·
##   damage numbers float 0.50s (async)
## Every duration scales with `speed` (FAST = 0.4).

signal hand_card_pressed(hand_index: int)
signal hand_drag_started(hand_index: int)
signal slot_pressed(side: String, pos: int)
signal hand_dropped(hand_index: int, side: String, pos: int, card_uid: String)
signal playback_finished()
signal battle_over(winner: String)

const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const CrystalGem = preload("res://scripts/ui/crystal_gem.gd")
const UnitView = preload("res://scripts/ui/unit_view.gd")
const Sfx = preload("res://scripts/ui/sfx.gd")

const TEXT := Color("#edf3ff")
const MUTED := Color("#9aabc6")
const C_BLUE := Color("#76bbff")
const C_RED := Color("#ff7a83")
const C_GOLD := Color("#f1c66d")
const C_GREEN := Color("#64daa2")
const C_PURPLE := Color("#c79bff")

var engine: BattleEngine = null

# Layout references assigned by main.gd before setup().
var hand_buttons: Array = []
var frames := {"player": [], "enemy": []}
var board_layer: Control = null
var crystal_host: CrystalGem = null
var forces := {"player": null, "enemy": null}
var piles_label := {"player": null, "enemy": null}
var round_label: Label = null
var status_label: Label = null
var enemy_info_label: Label = null
var log_box: VBoxContainer = null
var banner_host: Control = null

# Visual state tracked during playback.
var hand_cards := {"player": [null, null, null, null], "enemy": [null, null, null, null]}
var piles := {"player": {"monster": 0, "item": 0}, "enemy": {"monster": 0, "item": 0}}
var totals := {"player": 0, "enemy": 0}
var crystals := {"player": 0, "enemy": 0}
var units := {"player": [null, null, null], "enemy": [null, null, null]}

var busy := false
var speed := 1.0

var _queue: Array = []
var _playing := false
var _seen_max := {"player": 0, "enemy": 0}
var _returning: Dictionary = {}
var _banner_tween: Tween = null
var _shake_tween: Tween = null
var _crystal_tween: Tween = null


# ---------------------------------------------------------------- lifecycle

func setup(new_engine: BattleEngine) -> void:
	engine = new_engine
	for side in ["player", "enemy"]:
		for unit in units[side]:
			if unit != null and is_instance_valid(unit):
				unit.queue_free()
	units = {"player": [null, null, null], "enemy": [null, null, null]}
	hand_cards = {"player": [null, null, null, null], "enemy": [null, null, null, null]}
	_seen_max = {"player": 0, "enemy": 0}
	_playing = false
	busy = false
	_queue.clear()
	_returning.clear()
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if _crystal_tween != null and _crystal_tween.is_valid():
		_crystal_tween.kill()
	if crystal_host != null:
		crystal_host.set_value(0)
		crystal_host.scale = Vector2.ONE
	if banner_host != null:
		var panel = banner_host.get_node_or_null("Panel")
		if panel != null:
			panel.visible = false
	if board_layer != null:
		board_layer.position = Vector2.ZERO
	_connect_once()


func _connect_once() -> void:
	for index in range(hand_buttons.size()):
		var button = hand_buttons[index]
		if not button.card_selected.is_connected(_on_hand_pressed):
			button.card_selected.connect(_on_hand_pressed)
		if not button.card_drag_started.is_connected(_on_hand_drag):
			button.card_drag_started.connect(_on_hand_drag)
	for side in ["player", "enemy"]:
		for frame in frames[side]:
			if not frame.slot_clicked.is_connected(_on_slot_pressed):
				frame.slot_clicked.connect(_on_slot_pressed)
			if not frame.card_dropped.is_connected(_on_slot_dropped):
				frame.card_dropped.connect(_on_slot_dropped)


func _on_hand_pressed(index: int) -> void:
	hand_card_pressed.emit(index)


func _on_hand_drag(index: int) -> void:
	hand_drag_started.emit(index)


func _on_slot_pressed(side: String, pos: int) -> void:
	slot_pressed.emit(side, pos)


func _on_slot_dropped(hand_index: int, side: String, pos: int, uid: String) -> void:
	hand_dropped.emit(hand_index, side, pos, uid)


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


func _drain() -> void:
	while not _queue.is_empty():
		var cmd: Dictionary = _queue.pop_front()
		await _play_command(cmd)
	_playing = false
	busy = false
	_sync_from_engine()
	playback_finished.emit()


# ---------------------------------------------------------------- rendering

## Main calls this after selection/target changes. `interactive` is false
## while a batch of commands is still playing. In sacrifice mode any held
## card becomes selectable regardless of cost or targets.
func render_hand(
	selected: int, targets: Dictionary, interactive: bool, sacrifice_mode: bool = false
) -> void:
	var affordable_mask: Array = []
	var playable_mask: Array = []
	for index in range(4):
		var card = hand_cards["player"][index]  # may be null when the slot is empty
		var playable := false
		var affordable := false
		if card is Dictionary and not card.is_empty():
			affordable = crystals["player"] >= int(card.get("cost", 0))
			if sacrifice_mode:
				playable = interactive
				affordable = true
			else:
				playable = interactive and affordable and engine.can_play(index)
		playable_mask.append(playable)
		affordable_mask.append(affordable)
	for index in range(4):
		var card = hand_cards["player"][index]
		var view = hand_buttons[index]
		view.configure(
			card if card is Dictionary else {},
			index,
			index == selected and interactive,
			playable_mask[index],
			affordable_mask[index]
		)
	set_targets(targets if selected >= 0 else {"own": [], "enemy": []})


func set_targets(targets: Dictionary) -> void:
	var own_targets: Array = targets.get("own", [])
	var enemy_targets: Array = targets.get("enemy", [])
	for pos in range(3):
		frames["player"][pos].set_targetable(pos in own_targets)
		frames["enemy"][pos].set_targetable(pos in enemy_targets)


func set_status(text_value: String) -> void:
	if status_label != null:
		status_label.text = text_value


## Append one line to the battle log (newest on top, clipped to 8 lines).
func _log(line: String) -> void:
	if log_box == null:
		return
	var label := UIFactory.label(line, 9, MUTED)
	log_box.add_child(label)
	log_box.move_child(label, 0)
	while log_box.get_child_count() > 8:
		var oldest := log_box.get_child(log_box.get_child_count() - 1)
		log_box.remove_child(oldest)
		oldest.queue_free()


# ------------------------------------------------------------- cmd handlers

func _play_command(cmd: Dictionary) -> void:
	var cmd_name := str(cmd.get("cmd", ""))
	var data: Dictionary = cmd.get("data", {}) if cmd.get("data", {}) is Dictionary else {}
	match cmd_name:
		"cmd_battle_start":
			set_status(str(data.get("subtitle", "")) if data.has("subtitle") else "Battle joined.")
		"cmd_battle_init":
			_apply_init(data)
		"cmd_battle_round":
			_apply_round(data)
		"cmd_battle_prepa":
			await _apply_prepa(data)
		"cmd_battle_phase":
			var player_attack := _side_of(str(data.get("user_id", ""))) == "player"
			set_status("Your creatures attack." if player_attack else "Enemy creatures attack.")
			_show_banner("YOUR ATTACK" if player_attack else "ENEMY ATTACK", C_BLUE if player_attack else C_RED, 0.18, false)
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
			push_warning("battle_presenter: unknown command %s" % name)


func _apply_init(data: Dictionary) -> void:
	for info in [data.get("player1", {}), data.get("player2", {})]:
		if info is not Dictionary:
			continue
		var side := _side_of(str(info.get("user_id", "")))
		var hand: Array = [null, null, null, null]
		for card in info.get("hand_card", []):
			if card is Dictionary:
				var pos := int(card.get("hand_pos", -1))
				if pos >= 0 and pos < 4:
					hand[pos] = card
		hand_cards[side] = hand
		piles[side] = {
			"monster": int(info.get("monster_len", 0)),
			"item": int(info.get("item_len", 0)),
		}
		var total := int(info.get("monster_len", 0))
		for card in hand:
			if card is Dictionary and str(card.get("type", "")) == "monster":
				total += 1
		totals[side] = total
		crystals[side] = BattleEngine.STARTING_CRYSTALS
	_render_piles("player")
	_render_piles("enemy")
	_render_forces("player")
	_render_forces("enemy")
	_render_crystals()
	render_hand(-1, {"own": [], "enemy": []}, not busy)


func _apply_round(data: Dictionary) -> void:
	var value := int(data.get("round", 1))
	if round_label != null:
		round_label.text = "ROUND %02d / %02d" % [value, int(engine.opts.get("max_rounds", 50))]


func _apply_prepa(data: Dictionary) -> void:
	var side := _side_of(str(data.get("user_id", "")))
	crystals[side] = int(data.get("sync_crystal", crystals[side]))
	_render_crystals()
	if side == "player":
		if engine.round == 1:
			set_status("Deploy or equip, then end the turn. The enemy attacks first.")
		else:
			set_status("Play cards, then end the turn to auto-attack.")
		_log("— Your turn · %d crystal —" % crystals["player"])
		Sfx.play(self, "turn", -8.0, 1.05)
		await _show_banner("YOUR TURN", C_BLUE, 0.08)
	else:
		set_status("Enemy turn…")
		_log("— Enemy turn —")
		Sfx.play(self, "turn", -8.0, 0.92)
		await _show_banner("ENEMY TURN", C_RED, 0.08)


func _apply_move(data: Dictionary) -> void:
	var src_side := _side_of(str(data.get("src_user_id", "")))
	var desc_side := _side_of(str(data.get("desc_user_id", "")))
	var src_pos := int(data.get("src_hand_pos", -1))
	var target_pos := int(data.get("desc_slot_pos", -1))
	var new_card = data.get("new_card", null)
	var played = hand_cards[src_side][src_pos] if src_pos >= 0 and src_pos < 4 else null
	crystals[src_side] = int(data.get("sync_crystal", crystals[src_side]))
	_render_crystals()

	if played is Dictionary and not played.is_empty():
		var verb := "deployed"
		match str(played.get("type", "")):
			"equip", "armor":
				verb = "equipped"
			"consume":
				verb = "used"
		_log(
			"%s %s %s."
			% ["You" if src_side == "player" else "Enemy", verb, str(played.get("name", "a card"))]
		)
		if str(played.get("type", "")) == "monster":
			await _animate_deploy(src_side, desc_side, src_pos, target_pos, played)
		else:
			await _animate_attach(src_side, desc_side, src_pos, target_pos, played)
	_set_hand(src_side, src_pos, new_card)
	_render_piles(src_side)


func _animate_deploy(
	src_side: String, desc_side: String, src_pos: int, target_pos: int, played: Dictionary
) -> void:
	Sfx.play(self, "deploy", -4.0, randf_range(0.95, 1.05))
	# The engine shifts residents right when deploying into an occupied slot
	# (DeployMonster); mirror it so no unit view is overwritten or orphaned.
	var shifted := _shift_residents_right(desc_side, target_pos)
	var unit := _spawn_unit(desc_side, target_pos, played, int(played.get("hp", 1)), 0, null)
	var target := _unit_origin(desc_side, target_pos)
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
		tw.tween_property(resident, "position", _unit_origin(desc_side, resident.pos), _dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(unit, "position", target, _dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(unit, "scale", Vector2.ONE, _dur(0.20)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(unit, "modulate:a", 1.0, _dur(0.10))
	await tw.finished
	_burst(_unit_position(desc_side, target_pos), C_GOLD if desc_side == "player" else C_RED, 5, 44.0)


func _animate_attach(
	src_side: String, desc_side: String, src_pos: int, target_pos: int, played: Dictionary
) -> void:
	var card_type := str(played.get("type", ""))
	if src_side == "player" and src_pos >= 0 and src_pos < 4:
		var ghost := _make_ghost(played, _hand_center(src_pos))
		var target := _unit_origin(desc_side, target_pos)
		var tw := create_tween()
		tw.tween_property(ghost, "position", target, _dur(0.11)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(ghost, "modulate:a", 0.15, _dur(0.11))
		tw.tween_callback(ghost.queue_free)
		await tw.finished
	else:
		await _wait(0.03)
	if card_type == "equip" or card_type == "armor":
		var unit = units[desc_side][target_pos]
		Sfx.play(self, "equip", -4.0, randf_range(0.96, 1.05))
		if unit != null:
			unit.attach_item(played)
			unit.set_armor(int(played.get("hp", 0)) + _boost_value(played))
			await _pulse(unit, C_GOLD, 0.10)
	elif card_type == "consume":
		var unit = units[desc_side][target_pos]
		Sfx.play(self, "spell", -4.0, randf_range(0.96, 1.05))
		if unit != null:
			_burst(_unit_position(desc_side, target_pos), C_PURPLE, 6, 40.0)
			await _pulse(unit, C_PURPLE, 0.09)


## Turn skipped with no creature on the board: the engine sacrificed one of
## our cards (deck first, then hand). Show it and keep piles/totals in step.
func _apply_punish(data: Dictionary) -> void:
	var side := _side_of(str(data.get("user_id", "")))
	var card = data.get("card", null)
	var from := str(data.get("from", ""))
	var card_name := str(card.get("name", "a card")) if card is Dictionary else "a card"
	var place := "hand" if from == "hand" else "deck"
	if from == "monster_deck":
		piles[side]["monster"] = maxi(0, int(piles[side]["monster"]) - 1)
		totals[side] = maxi(0, int(totals[side]) - 1)
	elif from == "item_deck":
		piles[side]["item"] = maxi(0, int(piles[side]["item"]) - 1)
	elif from == "hand" and card is Dictionary:
		var hand_pos := int(card.get("hand_pos", -1))
		if hand_pos < 0 or hand_pos >= 4:
			for index in range(4):
				var held = hand_cards[side][index]
				if held is Dictionary and str(held.get("uid", "")) == str(card.get("uid", "")):
					hand_pos = index
					break
		if hand_pos >= 0 and hand_pos < 4:
			_set_hand(side, hand_pos, null)
		if str(card.get("type", "")) == "monster":
			totals[side] = maxi(0, int(totals[side]) - 1)
	var owner_word := "your" if side == "player" else "the enemy"
	var notice := "NO CREATURE ON THE FIELD — %s was sacrificed from %s %s." % [card_name, owner_word, place]
	_log("No creature on the field — %s was sacrificed from %s %s." % [card_name, owner_word, place])
	_render_piles(side)
	_render_forces(side)
	set_status(notice)
	_spawn_number(_crystal_float_anchor(), "-1 CARD", C_RED, true)
	Sfx.play(self, "error", -4.0)
	await _show_banner("HAND PENALTY" if place == "hand" else "DECK PENALTY", C_RED, 0.45)


func _apply_discard(data: Dictionary) -> void:
	var src_side := _side_of(str(data.get("src_user_id", "")))
	if src_side == "player":
		set_status("YOUR TURN — sacrifice complete")
	crystals[src_side] = int(data.get("sync_crystal", crystals[src_side]))
	_render_crystals()
	for info in data.get("discard_info_list", []):
		if info is not Dictionary:
			continue
		var pos := int(info.get("pos", -1))
		var new_card = info.get("new_card", null)
		if bool(info.get("is_hand", true)):
			var played = hand_cards[src_side][pos] if pos >= 0 and pos < 4 else null
			if played is Dictionary:
				_log(
					"%s sacrificed %s."
					% ["You" if src_side == "player" else "Enemy", str(played.get("name", "a card"))]
				)
			_set_hand(src_side, pos, new_card)
			if played is Dictionary and str(played.get("type", "")) == "monster":
				totals[src_side] = maxi(0, totals[src_side] - 1)
				_render_forces(src_side)
		else:
			var unit = units[src_side][pos]
			if unit != null:
				_log("%s sacrificed %s on the field." % ["You" if src_side == "player" else "Enemy", str(unit.card.get("name", "a unit"))])
				await _kill_unit(src_side, pos)
				# Board sacrifices always remove a monster (items never sit alone).
				totals[src_side] = maxi(0, totals[src_side] - 1)
				_render_forces(src_side)
			await _compact(src_side)
	_render_piles(src_side)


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
			_spawn_number(_event_position(event), "BLOCKED", C_BLUE)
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
			cue_at = board_layer.get_global_transform().affine_inverse() * attacker.get_global_rect().get_center()
		_action_cue(cue_at, power, int(event.get("value", 0)))
	if attacker != null and target != null and power in ["melee", "ranged", "magic"]:
		_log(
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
				await _projectile(attacker, target, Color("#ffd27a"))
			else:
				await _wait(0.05)
		"magic":
			Sfx.play(self, "magic", -4.0, randf_range(0.95, 1.05))
			if target != null:
				await _pulse(target, C_PURPLE, 0.10)
			if attacker != null:
				_flash(attacker, C_PURPLE, 0.08)
		"heal", "heal_all":
			if target != null:
				await _pulse(target, C_GREEN, 0.10)
			else:
				await _wait(0.04)
		_:
			# thorns / counter / reflect / chance / entangle / crystal taps
			if target != null:
				_flash(target, C_RED, 0.08)
			if attacker != null and power in ["thorns", "counter", "reflect"]:
				_flash(attacker, Color("#ffb3a0"), 0.08)
			await _wait(0.05)


func _apply_damage(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var value := int(event.get("value", 0))
	var unit = units[side][pos] if pos >= 0 and pos < 3 else null
	if unit != null and is_instance_valid(unit):
		unit.set_hp(unit.hp - value)
		_flash(unit, C_RED, 0.12)
		_nudge(unit)
	_spawn_number(_event_position(event), "-%d" % value, C_RED, value >= 4)
	Sfx.play(self, "hit", -2.0, randf_range(0.92, 1.08))
	if value >= 4:
		shake(7.0)


func _apply_heal(event: Dictionary) -> void:
	var unit = _unit_of(event.get("tar_user_id", ""), int(event.get("tar_pos", -1)))
	var value := int(event.get("value", 0))
	if unit != null:
		unit.set_hp(unit.hp + value)
		_flash(unit, C_GREEN, 0.12)
	_spawn_number(_event_position(event), "+%d" % value, C_GREEN)
	Sfx.play(self, "heal", -5.0, randf_range(0.96, 1.05))


func _apply_armor(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var value := int(event.get("value", 0))
	var unit = units[side][pos]
	if unit != null:
		unit.set_armor(unit.armor + value)
		if unit.armor <= 0:
			unit.detach_item()
	_spawn_number(_event_position(event), "%+d ARMOR" % value, C_BLUE)


func _apply_status(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = units[side][pos]
	if unit != null:
		var sname := str(event.get("power_name", ""))
		var statuses: Dictionary = unit.statuses.duplicate()
		statuses[sname] = int(event.get("round", 1))
		unit.set_statuses(statuses)
		_spawn_number(_event_position(event), sname.to_upper(), C_PURPLE)
		Sfx.play(self, "status", -6.0)


func _apply_crystal(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var delta := int(event.get("value", 0))
	crystals[side] = maxi(0, crystals[side] + delta)
	_render_crystals()
	if side == "player":
		_spawn_number(_crystal_float_anchor(), "%+d" % delta, Color("#7ee0ff"))
		Sfx.play(self, "crystal" if delta >= 0 else "status", -5.0)


func _apply_dead(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = units[side][pos] if pos >= 0 and pos < 3 else null
	if unit != null:
		_log("%s was destroyed." % str(unit.card.get("name", "A unit")))
		var tint := Color(str(unit.card.get("tint", "#d8aa5c")))
		_burst(_unit_position(side, pos), tint.lerp(C_GOLD, 0.4), 9, 62.0)
		Sfx.play(self, "death", -3.0, randf_range(0.92, 1.08))
		shake(6.0)
	await _kill_unit(side, pos)
	totals[side] = maxi(0, totals[side] - 1)
	_render_forces(side)
	await _compact(side)


func _apply_destroy(event: Dictionary) -> void:
	var unit = _unit_of(event.get("tar_user_id", ""), int(event.get("tar_pos", -1)))
	if unit != null:
		unit.detach_item()
		unit.set_armor(0)
		var pos := int(event.get("tar_pos", -1))
		_spawn_number(_unit_position(_side_of(str(event.get("tar_user_id", ""))), pos), "SHATTERED", C_BLUE)
		Sfx.play(self, "status", -5.0)


func _apply_unsummon(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	var unit = units[side][pos]
	Sfx.play(self, "spell", -6.0, 0.82)
	if unit != null:
		var tw := create_tween()
		tw.tween_property(unit, "modulate:a", 0.0, _dur(0.12))
		tw.parallel().tween_property(unit, "position", unit.position + Vector2(0, 26), _dur(0.12))
		tw.tween_callback(unit.queue_free)
		await tw.finished
		units[side][pos] = null
	piles[side]["monster"] = int(piles[side]["monster"]) + 1
	totals[side] = totals[side] + 1
	_render_piles(side)
	_render_forces(side)
	await _compact(side)


func _apply_swap(event: Dictionary) -> void:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var src_pos := int(event.get("src_pos", -1))
	var tar_pos := int(event.get("tar_pos", -1))
	var a = units[side][src_pos]
	var b = units[side][tar_pos]
	if a == null or b == null:
		return
	units[side][src_pos] = b
	units[side][tar_pos] = a
	a.pos = tar_pos
	b.pos = src_pos
	var pos_a := _unit_origin(side, src_pos)
	var pos_b := _unit_origin(side, tar_pos)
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
		var hand: Array = [null, null, null, null]
		var monsters := 0
		for card in info.get("hand_card_list", []):
			if card is Dictionary:
				var hand_pos := int(card.get("hand_pos", -1))
				if hand_pos < 0:
					# fall back to insertion order for hand_pos-less cards
					hand_pos = 0
					while hand_pos < 4 and hand[hand_pos] != null:
						hand_pos += 1
				if hand_pos >= 0 and hand_pos < 4:
					hand[hand_pos] = card
		for card in hand:
			if card is Dictionary and str(card.get("type", "")) == "monster":
				monsters += 1
		hand_cards[side] = hand
		piles[side] = {
			"monster": int(info.get("monster_len", 0)),
			"item": int(info.get("item_len", 0)),
		}
		var total := int(info.get("monster_len", 0)) + monsters
		for slot_info in info.get("battle_slot_list", []):
			total += 1
		totals[side] = total
		crystals[side] = int(info.get("crystal", crystals[side]))
		# Rebuild units authoritatively; pop new ones in.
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
			var unit = units[side][pos]
			if unit == null or unit.uid != str(monster.get("uid", "")):
				if unit != null:
					unit.queue_free()
					units[side][pos] = null
				var fresh := _spawn_unit(side, pos, monster, hp, armor, null)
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
					unit.position = _unit_origin(side, pos)
					_returning.erase(unit)
				var item = slot_info.get("item", null)
				if item is Dictionary:
					unit.attach_item(item)
		for pos in range(3):
			if not seen.has(pos) and units[side][pos] != null:
				units[side][pos].queue_free()
				units[side][pos] = null
		_render_piles(side)
		_render_forces(side)
	_render_crystals()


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
	set_status(log_line)
	_log(log_line)
	await _show_banner(text, color, 0.42)
	battle_over.emit(winner)


# ------------------------------------------------------------- unit helpers

func _spawn_unit(side: String, pos: int, card: Dictionary, hp: int, armor: int, item) -> Control:
	var unit = UnitView.new()
	board_layer.add_child(unit)
	# Never leave an untracked view behind if a slot is overwritten.
	var stale = units[side][pos]
	if stale != null and is_instance_valid(stale) and stale != unit:
		stale.queue_free()
	unit.configure(card, side, pos, hp, armor)
	if item is Dictionary:
		unit.attach_item(item)
	var frame: Control = frames[side][pos]
	unit.size = _unit_size(frame)
	unit.pivot_offset = unit.size * 0.5
	unit.position = _unit_origin(side, pos)
	units[side][pos] = unit
	return unit


func _kill_unit(side: String, pos: int) -> void:
	var unit = units[side][pos]
	if unit == null:
		return
	units[side][pos] = null
	_returning.erase(unit)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(unit, "modulate:a", 0.0, _dur(0.12))
	tw.tween_property(unit, "scale", Vector2(0.80, 0.80), _dur(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(unit, "position", unit.position + Vector2(0, -10), _dur(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	unit.queue_free()


## Stable left-fill of every surviving unit (engine CompactSlots): the slot
## list and each view's pos always match the engine, whatever gaps exist.
func _compact(side: String) -> void:
	var order: Array = []
	for pos in range(3):
		if units[side][pos] != null:
			order.append(units[side][pos])
	var moved: Array = []
	for pos in range(3):
		var unit = order[pos] if pos < order.size() else null
		units[side][pos] = unit
		if unit != null and unit.pos != pos:
			unit.pos = pos
			_note_shift(side, unit)
			moved.append(unit)
	if moved.is_empty():
		return
	var tw := create_tween()
	tw.set_parallel(true)
	for unit in moved:
		tw.tween_property(unit, "position", _unit_origin(side, unit.pos), _dur(0.13)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished


## Move residents one slot right when deploying on top of them, matching
## engine _deploy_monster. Returns the moved views for the slide tween.
func _shift_residents_right(side: String, target_pos: int) -> Array:
	var moved: Array = []
	if target_pos < 0 or target_pos >= 2 or units[side][target_pos] == null:
		return moved
	for pos in range(1, target_pos - 1, -1):
		var resident = units[side][pos]
		if resident == null:
			continue
		units[side][pos + 1] = resident
		units[side][pos] = null
		resident.pos = pos + 1
		_note_shift(side, resident)
		moved.append(resident)
	units[side][target_pos] = null
	return moved


## If a shifted unit still owes a lunge return, send it to the new slot.
func _note_shift(side: String, unit: Control) -> void:
	if _returning.has(unit):
		_returning[unit]["from"] = _unit_origin(side, unit.pos)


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
	var cue_at := board_layer.get_global_transform().affine_inverse() * attacker.get_global_rect().get_center()
	_action_cue(cue_at, "melee", int(event.get("value", 0)))
	_log(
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


func _projectile(attacker, target, color: Color) -> void:
	var start: Vector2 = attacker.get_global_rect().get_center()
	var end: Vector2 = target.get_global_rect().get_center()
	_flash(attacker, color, 0.08)
	var dot := ColorRect.new()
	dot.color = color
	dot.size = Vector2(16, 16)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_layer.add_child(dot)
	var from_local := board_layer.get_global_transform().affine_inverse() * start
	var to_local := board_layer.get_global_transform().affine_inverse() * end
	dot.position = from_local - dot.size * 0.5
	var tw := create_tween()
	tw.tween_property(dot, "position", to_local - dot.size * 0.5, _dur(0.14)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(dot.queue_free)
	await tw.finished


## Small rotational wobble on a unit that just took a hit.
func _nudge(unit: Control) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var original: float = unit.rotation
	var tw := create_tween()
	tw.tween_property(unit, "rotation", original + 0.06, _dur(0.03))
	tw.tween_property(unit, "rotation", original - 0.035, _dur(0.05))
	tw.tween_property(unit, "rotation", original, _dur(0.06))


## Brief screen shake on heavy hits and kills. Only the board layer moves, so
## the hand and lane pads stay steady.
func shake(amount: float) -> void:
	if board_layer == null:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_property(board_layer, "position", Vector2(amount * 0.6, -amount * 0.35), _dur(0.03))
	_shake_tween.tween_property(board_layer, "position", Vector2(-amount * 0.5, amount * 0.3), _dur(0.04))
	_shake_tween.tween_property(board_layer, "position", Vector2(amount * 0.25, 0), _dur(0.04))
	_shake_tween.tween_property(board_layer, "position", Vector2.ZERO, _dur(0.05))


## Small outward particle burst for deploys, spells and kills.
func _burst(at: Vector2, color: Color, count: int = 7, spread: float = 54.0) -> void:
	if board_layer == null:
		return
	for _i in range(count):
		var shard := ColorRect.new()
		shard.color = color
		shard.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shard.size = Vector2(randf_range(4.0, 7.0), randf_range(4.0, 7.0))
		shard.position = at - shard.size * 0.5
		shard.rotation = randf() * TAU
		board_layer.add_child(shard)
		var angle := randf() * TAU
		var distance := spread * randf_range(0.45, 1.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "position", shard.position + Vector2(cos(angle), sin(angle)) * distance - Vector2(0, 12), _dur(0.30)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "modulate:a", 0.0, _dur(0.30)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(shard, "rotation", shard.rotation + randf_range(-3.0, 3.0), _dur(0.30))
		tw.tween_property(shard, "scale", Vector2(0.3, 0.3), _dur(0.30))
		tw.chain().tween_callback(shard.queue_free)


func _pulse(unit: Control, color: Color, base: float) -> void:
	var original := unit.modulate
	var flash := original.lerp(color, 0.55)
	var tw := create_tween()
	tw.tween_property(unit, "modulate", flash, _dur(base * 0.4))
	tw.tween_property(unit, "modulate", original, _dur(base * 0.6))
	await tw.finished


func _flash(unit: Control, color: Color, base: float) -> void:
	if unit == null:
		return
	var original := unit.modulate
	unit.modulate = original.lerp(color, 0.5)
	var tw := create_tween()
	tw.tween_property(unit, "modulate", original, _dur(base))


func _action_cue(at: Vector2, power: String, value: int) -> void:
	var label := UIFactory.label("%s  %d" % [power.replace("_", " ").to_upper(), value], 18, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_color_override("font_outline_color", Color("#17201e"))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_layer.add_child(label)
	label.size = Vector2(180, 28)
	label.position = at - Vector2(90, 80)
	var tw := create_tween()
	tw.tween_interval(_dur(0.3))
	tw.tween_property(label, "modulate:a", 0.0, _dur(0.2))
	tw.tween_callback(label.queue_free)


## Spawn a floating combat number (fire and forget — overlaps the action).
func _spawn_number(at: Vector2, text_value: String, color: Color, big: bool = false) -> void:
	var jittered := at + Vector2(randf_range(-14.0, 14.0), randf_range(-6.0, 2.0))
	var label := UIFactory.label(text_value, 30 if big else 22, color, true, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_color_override("font_outline_color", Color("#17201e"))
	label.add_theme_constant_override("outline_size", 5 if big else 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_layer.add_child(label)
	label.size = Vector2(150, 32)
	label.position = jittered - Vector2(75, 16)
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(0.55, 0.55)
	var tw := create_tween()
	tw.tween_property(label, "scale", Vector2.ONE, _dur(0.07)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "position", label.position + Vector2(0, -34), _dur(0.50)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, _dur(0.15))
	tw.tween_callback(label.queue_free)


func _make_ghost(card: Dictionary, at: Vector2) -> Control:
	var ghost := PanelContainer.new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.add_theme_stylebox_override(
		"panel",
		UIFactory.flat_style(Color("#101828"), Color(str(card.get("tint", "#76bbff"))), 10, 2, 6, 4)
	)
	var label := UIFactory.label(str(card.get("name", "Card")), 12, TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	ghost.add_child(label)
	board_layer.add_child(ghost)
	ghost.size = Vector2(140, 40)
	ghost.position = at - ghost.size * 0.5
	return ghost


# ---------------------------------------------------------- state rendering

func _set_hand(side: String, pos: int, card) -> void:
	if pos < 0 or pos >= 4:
		return
	hand_cards[side][pos] = card
	if side == "player":
		var view = hand_buttons[pos]
		# During playback show the incoming card non-interactively; main
		# re-renders with full interaction once the queue drains.
		view.configure(card if card is Dictionary else {}, pos, false, false, true)


func _render_piles(side: String) -> void:
	var label: Label = piles_label[side]
	if label == null:
		return
	var hand_count := 0
	for card in hand_cards[side]:
		if card is Dictionary and not card.is_empty():
			hand_count += 1
	label.text = "M %d   ·   I %d   ·   H %d" % [
		int(piles[side]["monster"]), int(piles[side]["item"]), hand_count
	]


func _render_forces(side: String) -> void:
	var bar = forces[side]
	if bar == null:
		return
	var title := "YOUR FORCES" if side == "player" else "ENEMY FORCES"
	bar.configure(title, int(totals[side]), _initial_total(side), side == "player")


func _initial_total(side: String) -> int:
	# The bar's max never shrinks: keep the larger of current and seen max.
	_seen_max[side] = maxi(int(_seen_max.get(side, 0)), int(totals[side]))
	return int(_seen_max[side])


func _render_crystals() -> void:
	if crystal_host == null:
		return
	var value := int(crystals["player"])
	var changed := value != int(crystal_host.value)
	crystal_host.set_value(value)
	if not changed or not is_inside_tree():
		return
	if _crystal_tween != null and _crystal_tween.is_valid():
		_crystal_tween.kill()
	crystal_host.scale = Vector2(1.16, 1.16)
	crystal_host.pivot_offset = crystal_host.size * 0.5
	_crystal_tween = create_tween()
	_crystal_tween.tween_property(crystal_host, "scale", Vector2.ONE, _dur(0.16)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Free any unit view on the board that is no longer tracked by units[].
func _prune_orphan_units() -> void:
	if board_layer == null:
		return
	var tracked: Array = []
	for side in ["player", "enemy"]:
		for unit in units[side]:
			if unit != null:
				tracked.append(unit)
	for child in board_layer.get_children():
		if child.get_script() == UnitView and not (child in tracked):
			child.queue_free()


## Authoritative catch-up once the queue drains.
func _sync_from_engine() -> void:
	if engine == null:
		return
	if enemy_info_label != null:
		var equipment: int = engine.enemy.get_equipment_total()
		enemy_info_label.text = "ENEMY   ·   %d MONSTERS   ·   %d EQUIP   ·   %d OTHER" % [
			engine.enemy.get_monster_total(), equipment, engine.enemy.get_item_total() - equipment
		]
	for side in ["player", "enemy"]:
		var actor = engine.own if side == "player" else engine.enemy
		var hand: Array = [null, null, null, null]
		for index in range(4):
			hand[index] = actor.get_hand_card(index)
		hand_cards[side] = hand
		piles[side] = {"monster": actor.monster_card.size(), "item": actor.item_card.size()}
		totals[side] = actor.get_monster_total()
		crystals[side] = actor.cur_crystal
		for pos in range(3):
			var slot = actor.get_battle_card(pos)
			var unit = units[side][pos]
			if slot != null and slot.monster != null:
				if unit == null or unit.uid != str(slot.monster.get("uid", "")):
					if unit != null:
						unit.queue_free()
					units[side][pos] = _spawn_unit(side, pos, slot.monster, slot.cur_hp, slot.cur_ad, slot.item)
				else:
					unit.set_hp(slot.cur_hp)
					unit.set_armor(slot.cur_ad)
					if slot.item != null:
						unit.attach_item(slot.item)
					else:
						unit.detach_item()
					unit.set_statuses(slot.status_map.duplicate())
					if unit.pos != pos or unit.position != _unit_origin(side, pos):
						unit.pos = pos
						unit.position = _unit_origin(side, pos)
						_returning.erase(unit)
			elif unit != null:
				unit.queue_free()
				units[side][pos] = null
		_render_piles(side)
		_render_forces(side)
	_render_crystals()
	_prune_orphan_units()
	if round_label != null:
		round_label.text = "ROUND %02d / %02d" % [engine.round, int(engine.opts.get("max_rounds", 50))]


# ------------------------------------------------------------------- timing

func _dur(base: float) -> float:
	return base * speed


func _wait(base: float) -> void:
	var duration := _dur(base)
	if duration <= 0.005:
		await get_tree().process_frame
		return
	await get_tree().create_timer(duration).timeout


func _show_banner(text_value: String, color: Color, hold: float = 0.28, blocking: bool = true) -> void:
	if banner_host == null:
		return
	var panel: PanelContainer = banner_host.get_node_or_null("Panel")
	var label: Label = panel.get_node_or_null("Label") if panel != null else null
	if panel == null or label == null:
		return
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	label.text = text_value
	label.add_theme_color_override("font_color", color)
	panel.add_theme_stylebox_override("panel", UIFactory.flat_style(Color(0.05, 0.07, 0.13, 0.92), color, 14, 2, 26, 10))
	panel.pivot_offset = panel.size * 0.5
	panel.visible = true
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.92, 0.92)
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, _dur(0.08))
	tw.parallel().tween_property(panel, "scale", Vector2.ONE, _dur(0.10)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(_dur(hold))
	tw.tween_property(panel, "modulate:a", 0.0, _dur(0.09))
	tw.tween_callback(func(): panel.visible = false)
	_banner_tween = tw
	if blocking:
		await tw.finished


# ------------------------------------------------------------------ lookups

func _side_of(user_id: String) -> String:
	if engine != null and user_id == engine.own.user_id:
		return "player"
	return "enemy"


func _unit_of(user_id: String, pos: int):
	if pos < 0 or pos >= 3:
		return null
	return units[_side_of(user_id)][pos]


func _event_position(event: Dictionary) -> Vector2:
	var side := _side_of(str(event.get("tar_user_id", "")))
	var pos := int(event.get("tar_pos", -1))
	if pos >= 0 and pos < 3:
		return _unit_position(side, pos)
	return board_layer.size * 0.5


func _unit_position(side: String, pos: int) -> Vector2:
	var frame: Control = frames[side][pos]
	var center := frame.get_global_rect().get_center()
	return board_layer.get_global_transform().affine_inverse() * center


## Top-left placement for a unit overlay covering the given frame.
func _unit_origin(side: String, pos: int) -> Vector2:
	var frame: Control = frames[side][pos]
	var size := _unit_size(frame)
	return _unit_position(side, pos) - size * 0.5


func _unit_size(frame: Control) -> Vector2:
	return Vector2(maxf(120.0, frame.size.x * 0.78), maxf(100.0, frame.size.y * 0.68))


## Extra armor granted by an equip's "boost" power (Slot.SetItem).
func _boost_value(card: Dictionary) -> int:
	for power in card.get("power_list", []):
		if power is Dictionary and str(power.get("name", "")) == "boost":
			return int(power.get("value", 0))
	return 0


func _hand_center(pos: int) -> Vector2:
	var button: Control = hand_buttons[pos]
	var center := button.get_global_rect().get_center()
	return board_layer.get_global_transform().affine_inverse() * center


func _crystal_float_anchor() -> Vector2:
	if crystal_host == null:
		return Vector2.ZERO
	var local := crystal_host.gem_top_center() - Vector2(0, 34)
	var world := crystal_host.get_global_transform() * local
	return board_layer.get_global_transform().affine_inverse() * world
