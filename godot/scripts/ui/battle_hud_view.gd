extends RefCounted

## Owns battle HUD state (hand, totals, crystals) and small widgets.
## Playback updates state through its setters; only the crystal widget
## owns its short scale tween, and the presenter injects widgets.

const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const CrystalGem = preload("res://scripts/ui/crystal_gem.gd")

const MUTED := Color("#9aabc6")

var hand_buttons: Array = []
var round_label: Label = null
var status_label: Label = null
var enemy_info_label: Label = null
var log_box: VBoxContainer = null
var crystal_host: CrystalGem = null

var hand_cards := {"player": [null, null, null, null], "enemy": [null, null, null, null]}
var totals := {"player": 0, "enemy": 0}
var crystals := {"player": 0, "enemy": 0}

var speed := 1.0
var _crystal_tween: Tween = null


func reset_hud() -> void:
	hand_cards = {"player": [null, null, null, null], "enemy": [null, null, null, null]}
	totals = {"player": 0, "enemy": 0}
	crystals = {"player": 0, "enemy": 0}
	if _crystal_tween != null and _crystal_tween.is_valid():
		_crystal_tween.kill()
	_crystal_tween = null
	if crystal_host != null:
		crystal_host.set_value(0)
		crystal_host.scale = Vector2.ONE


## Render the hand and target masks. `interactive` is false while playback
## is running; in sacrifice mode held cards become selectable regardless.
func render_hand(
	engine: BattleEngine,
	selected: int,
	targets: Dictionary,
	interactive: bool,
	sacrifice_mode: bool,
	target_frames: Dictionary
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
	set_targets(targets if selected >= 0 else {"own": [], "enemy": []}, target_frames)


func set_targets(targets: Dictionary, target_frames: Dictionary) -> void:
	var own_targets: Array = targets.get("own", [])
	var enemy_targets: Array = targets.get("enemy", [])
	for pos in range(3):
		target_frames["player"][pos].set_targetable(pos in own_targets)
		target_frames["enemy"][pos].set_targetable(pos in enemy_targets)


func set_status(text_value: String) -> void:
	if status_label != null:
		status_label.text = text_value


## Append one battle log line (newest on top, clipped to 8 lines).
func log_line(line: String) -> void:
	if log_box == null:
		return
	var label := UIFactory.label(line, 9, MUTED)
	log_box.add_child(label)
	log_box.move_child(label, 0)
	while log_box.get_child_count() > 8:
		var oldest := log_box.get_child(log_box.get_child_count() - 1)
		log_box.remove_child(oldest)
		oldest.queue_free()


func set_hand(side: String, pos: int, card) -> void:
	if pos < 0 or pos >= 4:
		return
	hand_cards[side][pos] = card
	if side == "player":
		var view = hand_buttons[pos]
		# During playback show the incoming card non-interactively; main
		# re-renders with full interaction once the queue drains.
		view.configure(card if card is Dictionary else {}, pos, false, false, true)


func set_hand_snapshot(side: String, cards: Array) -> void:
	hand_cards[side] = cards


func set_monster_total(side: String, value: int) -> void:
	totals[side] = maxi(0, value)


func adjust_monster_total(side: String, delta: int) -> void:
	totals[side] = maxi(0, int(totals[side]) + delta)


func set_crystal_count(side: String, value: int) -> void:
	crystals[side] = maxi(0, value)


func adjust_crystal_count(side: String, delta: int) -> void:
	crystals[side] = maxi(0, int(crystals[side]) + delta)


func crystal_count(side: String) -> int:
	return int(crystals[side])


func render_crystals() -> void:
	if crystal_host == null:
		return
	var value := int(crystals["player"])
	var changed := value != int(crystal_host.value)
	crystal_host.set_value(value)
	if not changed or not crystal_host.is_inside_tree():
		return
	if _crystal_tween != null and _crystal_tween.is_valid():
		_crystal_tween.kill()
	crystal_host.scale = Vector2(1.16, 1.16)
	crystal_host.pivot_offset = crystal_host.size * 0.5
	_crystal_tween = crystal_host.create_tween()
	_crystal_tween.tween_property(crystal_host, "scale", Vector2.ONE, 0.16 * speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func update_enemy_info(engine: BattleEngine) -> void:
	if enemy_info_label == null:
		return
	var equipment: int = engine.enemy.get_equipment_total()
	enemy_info_label.text = "ENEMY   ·   %d MONSTERS   ·   %d EQUIP   ·   %d OTHER" % [
		engine.enemy.get_monster_total(), equipment, engine.enemy.get_item_total() - equipment
	]
