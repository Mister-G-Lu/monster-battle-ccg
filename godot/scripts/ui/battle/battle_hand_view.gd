extends Control

## Owns the fanned hand: four CardView slots, rest layout, hover lift and
## pointer re-sync. Main keeps ownership of selection and rules; this view
## only lays out and reports hover/inspect intent.

signal detail_requested(card: Dictionary)

const CardView = preload("res://scripts/ui/cards/card_view.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")

var hand_buttons: Array = []
var rest_positions: Array[Vector2] = []
var rest_rotations: Array[float] = []
var hovered_card := -1
## Optional Callable returning true while input is locked.
var is_locked: Callable = Callable()
var _hover_tweens: Dictionary = {}
var _dragging := false


func _init() -> void:
	name = "CardFan"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(layout_hand)
	for index in range(4):
		var view = CardView.new()
		add_child(view)
		hand_buttons.append(view)
		view.mouse_entered.connect(_on_card_hover.bind(index, true))
		view.mouse_exited.connect(_on_card_hover.bind(index, false))
		view.card_drag_started.connect(_on_card_drag_started)
		view.inspect_requested.connect(_on_inspect_requested)


## While a card is dragged its enlarged hover preview must not cover the
## board drop targets, so the whole hand ignores the pointer until drag end.
func _on_card_drag_started(_index: int) -> void:
	if rest_positions.size() < hand_buttons.size():
		return
	_dragging = true
	hovered_card = -1
	_set_hand_mouse_filter(Control.MOUSE_FILTER_IGNORE)
	for index in range(hand_buttons.size()):
		_kill_hover_tween(index)
		_apply_pose(index, false)


func end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	_set_hand_mouse_filter(Control.MOUSE_FILTER_STOP)


func _apply_pose(index: int, hovered: bool) -> void:
	var card: Control = hand_buttons[index]
	if not is_instance_valid(card):
		return
	card.z_index = 40 if hovered else index
	card.position = rest_positions[index] + Vector2(0.0, -Layout.HOVER_LIFT if hovered else 0.0)
	card.scale = Vector2(Layout.HOVER_SCALE, Layout.HOVER_SCALE) if hovered else Vector2.ONE
	card.rotation = 0.0 if hovered else rest_rotations[index]


func _set_hand_mouse_filter(filter: int) -> void:
	for card in hand_buttons:
		if is_instance_valid(card):
			card.mouse_filter = filter


func _kill_hover_tween(index: int) -> void:
	if not _hover_tweens.has(index):
		return
	var old = _hover_tweens[index]
	if old is Tween and old.is_valid():
		old.kill()
	_hover_tweens.erase(index)


func _clear_hover() -> void:
	if hovered_card < 0 or hovered_card >= hand_buttons.size():
		return
	var previous := hovered_card
	hovered_card = -1
	_snap_to_rest(previous)


## Unscaled card footprint in hand-local coordinates.
func _rest_rect(index: int) -> Rect2:
	var card: Control = hand_buttons[index]
	return Rect2(rest_positions[index], card.size)


## Drop a hovered card straight back to rest so its enlarged hit box cannot
## stay over the board slots or units underneath.
func _snap_to_rest(index: int) -> void:
	if index < 0 or index >= hand_buttons.size() or index >= rest_positions.size() or index >= rest_rotations.size():
		return
	_kill_hover_tween(index)
	_apply_pose(index, false)


## The enlarged hover preview draws over the player row. When the pointer
## leaves the unscaled card footprint it must collapse at once, or the scaled
## card would catch clicks meant for the lane or unit below it.
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion) or _dragging or _input_locked():
		return
	if not is_visible_in_tree() or rest_positions.size() < hand_buttons.size():
		return
	var local := get_global_transform_with_canvas().affine_inverse() * (event as InputEventMouse).position
	var target := -1
	for index in range(hand_buttons.size() - 1, -1, -1):
		if _rest_rect(index).has_point(local):
			target = index
			break
	if target == hovered_card:
		return
	if target < 0:
		_clear_hover()
		return
	var prior := hovered_card
	hovered_card = target
	if prior >= 0 and prior < hand_buttons.size() and prior != target:
		update_pose(prior)
	update_pose(target)


func _on_inspect_requested(card: Dictionary) -> void:
	detail_requested.emit(card)


func layout_hand() -> void:
	if size.x <= 0.0 or hand_buttons.is_empty():
		return
	var specs := Layout.hand_layout(size, hand_buttons.size())
	rest_positions.clear()
	rest_rotations.clear()
	for index in range(specs.size()):
		var spec: Dictionary = specs[index]
		var card: Control = hand_buttons[index]
		var rest: Vector2 = spec.position
		var rest_rotation: float = spec.rotation
		# The minimum size must follow the computed card size, or Godot
		# clamps the card back up and pushes it past the bottom edge.
		card.custom_minimum_size = spec.size
		card.size = spec.size
		card.pivot_offset = spec.pivot
		rest_positions.append(rest)
		rest_rotations.append(rest_rotation)
		if index == hovered_card:
			card.position = rest + Vector2(0.0, -Layout.HOVER_LIFT)
			card.rotation = 0.0
			card.scale = Vector2(Layout.HOVER_SCALE, Layout.HOVER_SCALE)
			card.z_index = 40
		else:
			card.position = rest
			card.rotation = rest_rotation
			card.z_index = index


func reset_pose() -> void:
	for tw in _hover_tweens.values():
		if tw is Tween and tw.is_valid():
			tw.kill()
	_hover_tweens.clear()
	_dragging = false
	_set_hand_mouse_filter(Control.MOUSE_FILTER_STOP)
	hovered_card = -1
	var layout := Layout.hand_layout(size, hand_buttons.size())
	for index in range(layout.size()):
		var card: Control = hand_buttons[index]
		card.scale = Vector2.ONE
	layout_hand()


func _input_locked() -> bool:
	return is_locked.is_valid() and bool(is_locked.call())


func _on_card_hover(index: int, entering: bool) -> void:
	if _dragging or _input_locked():
		return
	if index < 0 or index >= hand_buttons.size() or index >= rest_positions.size():
		return
	if entering and hovered_card == index:
		return
	if not entering and hovered_card != index:
		return
	var previous := hovered_card
	if entering:
		hovered_card = index
	elif hovered_card == index:
		hovered_card = -1
	if previous >= 0 and previous != index and previous < hand_buttons.size():
		update_pose(previous)
	update_pose(index)


func update_pose(index: int) -> void:
	if index < 0 or index >= hand_buttons.size() or index >= rest_positions.size():
		return
	if index >= rest_rotations.size():
		return
	var card: Control = hand_buttons[index]
	var hovered := index == hovered_card
	_kill_hover_tween(index)
	card.z_index = 40 if hovered else index
	var target_position: Vector2 = rest_positions[index] + Vector2(0.0, -Layout.HOVER_LIFT if hovered else 0.0)
	var target_scale := Vector2(Layout.HOVER_SCALE, Layout.HOVER_SCALE) if hovered else Vector2.ONE
	var target_rotation: float = 0.0 if hovered else rest_rotations[index]
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(card, "position", target_position, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", target_scale, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "rotation", target_rotation, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tweens[index] = tw


## After playback unlocks, re-check what is under the pointer so a card that was
## hovered during the turn lifts again without needing the mouse to move.
func sync_hover_with_pointer(enabled: bool) -> void:
	if _dragging or not enabled or not is_inside_tree():
		return
	if rest_positions.size() < hand_buttons.size():
		return
	var local := get_global_transform().affine_inverse() * get_global_mouse_position()
	for index in range(hand_buttons.size() - 1, -1, -1):
		if _rest_rect(index).has_point(local):
			if hovered_card != index:
				var previous := hovered_card
				hovered_card = index
				if previous >= 0 and previous < hand_buttons.size():
					update_pose(previous)
				update_pose(index)
			return
	_clear_hover()
