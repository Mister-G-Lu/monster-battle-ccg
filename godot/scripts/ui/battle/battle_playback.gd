extends Node

## Sequential battle command player. It drains the engine command stream one
## command at a time, runs command handlers, synchronizes HUD/board state and
## emits `playback_finished` and `battle_over` for the presenter to forward.
## Event-level animation and lunge state live in BattleEventAnimator.

signal playback_finished()
signal battle_over(winner: String)

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleBoardView = preload("res://scripts/ui/battle/battle_board_view.gd")
const BattleHudView = preload("res://scripts/ui/battle/battle_hud_view.gd")
const BattleEffects = preload("res://scripts/ui/battle/battle_effects.gd")
const BattleLog = preload("res://scripts/ui/battle/battle_log.gd")
const BattleEventAnimator = preload("res://scripts/ui/battle/battle_event_animator.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")

const MUTED := Color("#9aabc6")
const C_BLUE := BattleEffects.FX_BLUE
const C_RED := BattleEffects.FX_RED

var engine: BattleEngine = null
var board: BattleBoardView = null
var hud: BattleHudView = null
var effects: BattleEffects = null
var battle_log: BattleLog = null
var animator: BattleEventAnimator = null
var speed := 1.0:
	set(value):
		speed = value
		if animator != null:
			animator.speed = value
var busy := false

var _queue: Array = []
var _playing := false


func _init() -> void:
	animator = BattleEventAnimator.new()
	animator.name = "EventAnimator"
	add_child(animator)


func bind(new_board: BattleBoardView, new_hud: BattleHudView, new_effects: BattleEffects, new_log: BattleLog) -> void:
	board = new_board
	hud = new_hud
	effects = new_effects
	battle_log = new_log
	animator.bind_views(new_board, new_hud, new_effects, new_log)


func setup(new_engine: BattleEngine) -> void:
	engine = new_engine
	animator.setup(new_engine)
	_queue.clear()
	_playing = false
	busy = false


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
		_store_hand(side, hand)
		hud.set_monster_total(side, int(info.get("monster_len", 0)) + _hand_monster_count(hand))
		hud.set_crystal_count(side, BattleEngine.STARTING_CRYSTALS)
	hud.render_crystals()
	hud.render_hand(engine, -1, {"own": [], "enemy": []}, not busy, false, board.frames)


func _apply_round(data: Dictionary) -> void:
	var value := int(data.get("round", 1))
	if hud.round_label != null:
		hud.round_label.text = "ROUND %02d / %02d" % [value, int(engine.opts.get("max_rounds", 50))]


func _apply_prepa(data: Dictionary) -> void:
	var side := _side_of(str(data.get("user_id", "")))
	hud.set_crystal_count(side, int(data.get("sync_crystal", hud.crystal_count(side))))
	hud.render_crystals()
	if side == "player":
		if engine.round == 1:
			hud.set_status("Deploy or equip, then end the turn. The enemy attacks first.")
		else:
			hud.set_status("Play cards, then end the turn to auto-attack.")
		battle_log.turn("player", int(hud.crystals["player"]))
		Sfx.play(self, "turn", -8.0, 1.05)
		await effects.show_banner("YOUR TURN", C_BLUE, 0.08)
	else:
		hud.set_status("Enemy turn…")
		battle_log.turn("enemy")
		Sfx.play(self, "turn", -8.0, 0.92)
		await effects.show_banner("ENEMY TURN", C_RED, 0.08)


func _apply_move(data: Dictionary) -> void:
	var src_side := _side_of(str(data.get("src_user_id", "")))
	var desc_side := _side_of(str(data.get("desc_user_id", "")))
	var src_pos := int(data.get("src_hand_pos", -1))
	var target_pos := int(data.get("desc_slot_pos", -1))
	var new_card = data.get("new_card", null)
	var played = hud.hand_cards[src_side][src_pos] if src_pos >= 0 and src_pos < 4 else null
	hud.set_crystal_count(src_side, int(data.get("sync_crystal", hud.crystal_count(src_side))))
	hud.render_crystals()

	if played is Dictionary and not played.is_empty():
		battle_log.card_played(src_side, played)
	# Clear the hand slot before the fly/attach animation starts so the played
	# card never lingers as a ghost behind the moving copy.
	hud.set_hand(src_side, src_pos, new_card)
	if played is Dictionary and not played.is_empty():
		if str(played.get("type", "")) == "monster":
			await animator.animate_deploy(src_side, desc_side, src_pos, target_pos, played)
		else:
			await animator.animate_attach(src_side, desc_side, src_pos, target_pos, played)


## Turn skipped with no creature on the board: the engine sacrificed one of
## our cards (deck first, then hand). Show it and keep hud totals in step.
func _apply_punish(data: Dictionary) -> void:
	var side := _side_of(str(data.get("user_id", "")))
	var card = data.get("card", null)
	var from := str(data.get("from", ""))
	var card_name := str(card.get("name", "a card")) if card is Dictionary else "a card"
	var place := "hand" if from == "hand" else "deck"
	if from == "monster_deck":
		hud.adjust_monster_total(side, -1)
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
			hud.adjust_monster_total(side, -1)
	var owner_word := "your" if side == "player" else "the enemy"
	var notice := "NO CREATURE ON THE FIELD — %s was sacrificed from %s %s." % [card_name, owner_word, place]
	battle_log.no_creature(card_name, owner_word, place)
	hud.set_status(notice)
	effects.spawn_number(animator.crystal_float_anchor(), "-1 CARD", C_RED, true)
	Sfx.play(self, "error", -4.0)
	await effects.show_banner("HAND PENALTY" if place == "hand" else "DECK PENALTY", C_RED, 0.45)


func _apply_discard(data: Dictionary) -> void:
	var src_side := _side_of(str(data.get("src_user_id", "")))
	if src_side == "player":
		hud.set_status("YOUR TURN — sacrifice complete")
	hud.set_crystal_count(src_side, int(data.get("sync_crystal", hud.crystal_count(src_side))))
	hud.render_crystals()
	for info in data.get("discard_info_list", []):
		if info is not Dictionary:
			continue
		var pos := int(info.get("pos", -1))
		var new_card = info.get("new_card", null)
		if bool(info.get("is_hand", true)):
			var played = hud.hand_cards[src_side][pos] if pos >= 0 and pos < 4 else null
			if played is Dictionary:
				battle_log.sacrificed_card(src_side, str(played.get("name", "a card")))
			hud.set_hand(src_side, pos, new_card)
			if played is Dictionary and str(played.get("type", "")) == "monster":
				hud.adjust_monster_total(src_side, -1)
		else:
			var unit = board.units[src_side][pos]
			if unit != null:
				battle_log.sacrificed_unit(src_side, str(unit.card.get("name", "a unit")))
				await board.kill_unit(src_side, pos)
				# Board sacrifices always remove a monster (items never sit alone).
				hud.adjust_monster_total(src_side, -1)
			await board.compact(src_side)


func _apply_attack(data: Dictionary) -> void:
	var events: Array = data.get("event_list", [])
	await animator.play_attack(events)


func _apply_sync(data: Dictionary) -> void:
	for info in data.get("sync_actor_list", []):
		if info is not Dictionary:
			continue
		var side := _side_of(str(info.get("user_id", "")))
		var hand: Array = _hand_from_cards(info.get("hand_card_list", []), true)
		_store_hand(side, hand)
		var total := int(info.get("monster_len", 0)) + _hand_monster_count(hand)
		for slot_info in info.get("battle_slot_list", []):
			total += 1
		hud.set_monster_total(side, total)
		hud.set_crystal_count(side, int(info.get("crystal", hud.crystal_count(side))))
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
					board.clear_unit(side, pos)
				var fresh := board.spawn_unit(side, pos, monster, hp, armor, null)
				await animator.fade_in_unit(fresh)
			else:
				unit.set_hp(hp)
				unit.set_armor(armor)
				if unit.pos != pos:
					unit.pos = pos
					unit.position = board.unit_origin(side, pos)
					animator.forget_unit(unit)
				var item = slot_info.get("item", null)
				if item is Dictionary:
					unit.attach_item(item)
		for pos in range(3):
			if not seen.has(pos) and board.units[side][pos] != null:
				board.units[side][pos].queue_free()
				board.clear_unit(side, pos)
	hud.render_crystals()


func _apply_over(data: Dictionary) -> void:
	await animator.wait(0.12)
	var winner := str(data.get("win_user_id", ""))
	var timeout := str(data.get("reason", "")) == BattleEngine.END_TIMEOUT
	var outcome := battle_log.result(
		winner, engine.own.user_id, timeout,
		engine.own.get_monster_total(), engine.enemy.get_monster_total()
	)
	var log_line := str(outcome.get("log", ""))
	var sound := str(outcome.get("sound", ""))
	if not sound.is_empty():
		Sfx.play(self, sound, -3.0)
	hud.set_status(log_line)
	battle_log.line(log_line)
	var banner_color: Color = outcome.get("color", MUTED)
	await effects.show_banner(str(outcome.get("banner", "DEFEAT")), banner_color, 0.42)
	battle_over.emit(winner)


## Authoritative catch-up once the queue drains.
func _sync_from_engine() -> void:
	if engine == null:
		return
	hud.update_enemy_info(engine)
	for side in ["player", "enemy"]:
		var actor = engine.own if side == "player" else engine.enemy
		var hand: Array = [null, null, null, null]
		for index in range(4):
			hand[index] = actor.get_hand_card(index)
		_store_hand(side, hand)
		hud.set_monster_total(side, actor.get_monster_total())
		hud.set_crystal_count(side, actor.cur_crystal)
		for pos in range(3):
			var slot = actor.get_battle_card(pos)
			var unit = board.units[side][pos]
			if slot != null and slot.monster != null:
				if unit == null or unit.uid != str(slot.monster.get("uid", "")):
					if unit != null:
						unit.queue_free()
					board.spawn_unit(side, pos, slot.monster, slot.cur_hp, slot.cur_ad, slot.item)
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
						animator.forget_unit(unit)
			elif unit != null:
				unit.queue_free()
				board.clear_unit(side, pos)
	hud.render_crystals()
	board.prune_orphans()
	if hud.round_label != null:
		hud.round_label.text = "ROUND %02d / %02d" % [engine.round, int(engine.opts.get("max_rounds", 50))]


# ------------------------------------------------------------------- timing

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


func _store_hand(side: String, hand: Array) -> void:
	hud.set_hand_snapshot(side, hand)


func _side_of(user_id: String) -> String:
	if engine != null and user_id == engine.own.user_id:
		return "player"
	return "enemy"
