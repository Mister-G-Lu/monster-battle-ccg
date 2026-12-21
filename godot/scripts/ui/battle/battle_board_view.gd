extends Node

## Owns the battlefield unit views, slot geometry and board movement tweens.
## The presenter injects it as a child node and forwards its public layout
## fields, so existing callers keep the same presenter API.

signal unit_shifted(side: String, unit: Control)
signal unit_removed(unit: Control)

const UnitView = preload("res://scripts/ui/battle/unit_view.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")

var board_layer: Control = null
var frames: Dictionary = {"player": [], "enemy": []}
var units: Dictionary = {"player": [null, null, null], "enemy": [null, null, null]}
var speed := 1.0
var stats_scale := 1


func _dur(base: float) -> float:
	return base * speed


func clear_units() -> void:
	for side in ["player", "enemy"]:
		for unit in units[side]:
			if unit != null and is_instance_valid(unit):
				unit_removed.emit(unit)
				unit.queue_free()
	units = {"player": [null, null, null], "enemy": [null, null, null]}


func spawn_unit(side: String, pos: int, card: Dictionary, hp: int, armor: int, item) -> Control:
	var unit = UnitView.new()
	unit.stats_scale = stats_scale
	board_layer.add_child(unit)
	# Never leave an untracked view behind if a slot is overwritten.
	var stale = units[side][pos]
	if stale != null and is_instance_valid(stale) and stale != unit:
		unit_removed.emit(stale)
		stale.queue_free()
	unit.configure(card, side, pos, hp, armor)
	if item is Dictionary:
		unit.attach_item(item)
	_place_unit(unit, side, pos)
	units[side][pos] = unit
	return unit


func clear_unit(side: String, pos: int) -> void:
	if side not in units or pos < 0 or pos >= 3:
		return
	units[side][pos] = null


## Resize and restyle every live unit when the Settings dialog changes the
## monster stats size.
func apply_stats_scale(scale: int) -> void:
	stats_scale = clampi(int(scale), 1, PlaybackSettings.MAX_STATS_SCALE)
	for side in ["player", "enemy"]:
		for pos in range(3):
			var unit = units[side][pos]
			if unit == null or not is_instance_valid(unit):
				continue
			unit.set_stats_scale(stats_scale)
			_place_unit(unit, side, pos)


## Size and center one unit panel on its slot frame.
func _place_unit(unit: Control, side: String, pos: int) -> void:
	var side_frames: Array = frames.get(side, [])
	if pos < 0 or pos >= side_frames.size() or not (side_frames[pos] is Control):
		return
	unit.size = unit_size(side_frames[pos])
	unit.pivot_offset = unit.size * 0.5
	unit.position = unit_origin(side, pos)


## Swap two live views and keep each view's pos in step with the engine.
func swap_unit_slots(side: String, pos_a: int, pos_b: int) -> bool:
	if side not in units or pos_a < 0 or pos_a >= 3 or pos_b < 0 or pos_b >= 3:
		return false
	var a = units[side][pos_a]
	var b = units[side][pos_b]
	if a == null or b == null:
		return false
	units[side][pos_a] = b
	units[side][pos_b] = a
	a.pos = pos_b
	b.pos = pos_a
	return true


func kill_unit(side: String, pos: int) -> void:
	var unit = units[side][pos]
	if unit == null:
		return
	units[side][pos] = null
	unit_removed.emit(unit)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(unit, "modulate:a", 0.0, _dur(0.12))
	tw.tween_property(unit, "scale", Vector2(0.80, 0.80), _dur(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(unit, "position", unit.position + Vector2(0, -10), _dur(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	unit.queue_free()


## Stable left-fill of every surviving unit (engine CompactSlots): the slot
## list and each view's pos always match the engine, whatever gaps exist.
func compact(side: String) -> void:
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
			unit_shifted.emit(side, unit)
			moved.append(unit)
	if moved.is_empty():
		return
	var tw := create_tween()
	tw.set_parallel(true)
	for unit in moved:
		tw.tween_property(unit, "position", unit_origin(side, unit.pos), _dur(0.13)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished


## Move residents one slot right when deploying on top of them, matching
## engine _deploy_monster. Returns the moved views for the slide tween.
func shift_residents_right(side: String, target_pos: int) -> Array:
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
		unit_shifted.emit(side, resident)
		moved.append(resident)
	units[side][target_pos] = null
	return moved


## Free any unit view on the board that is no longer tracked by units[].
func prune_orphans() -> void:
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


func unit_position(side: String, pos: int) -> Vector2:
	var frame: Control = frames[side][pos]
	var center := frame.get_global_rect().get_center()
	return board_layer.get_global_transform().affine_inverse() * center


## Top-left placement for a unit overlay covering the given frame.
func unit_origin(side: String, pos: int) -> Vector2:
	var frame: Control = frames[side][pos]
	var size := unit_size(frame)
	return unit_position(side, pos) - size * 0.5


func unit_size(frame: Control) -> Vector2:
	var base := Vector2(maxf(120.0, frame.size.x * 0.78), maxf(100.0, frame.size.y * 0.68))
	return UnitView.scaled_panel_size(base, frame.size.x, stats_scale)


func to_board(world_point: Vector2) -> Vector2:
	return board_layer.get_global_transform().affine_inverse() * world_point


func control_center(control: Control) -> Vector2:
	return to_board(control.get_global_rect().get_center())
