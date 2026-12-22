extends RefCounted

## Player input, selection and action routing for the battle scene.
## main.gd remains the composition root and owns lifecycle, results, layout and
## presentation wiring; this helper owns card selection, sacrifice arming,
## keyboard/window drag guards and equip-replace confirmation. Accepted intents
## still go through the engine's handle_* API; nothing here mutates rule state.

const Sfx = preload("res://scripts/ui/common/sfx.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")

var host = null
var selected := -1
var sacrifice_armed := false
var status_before_sacrifice := ""
var _equip_confirm: ConfirmationDialog = null


func _init(host_ref) -> void:
	host = host_ref


func reset() -> void:
	selected = -1
	sacrifice_armed = false
	dismiss_equip_confirm()


func dismiss_equip_confirm() -> void:
	if _equip_confirm != null and is_instance_valid(_equip_confirm):
		_equip_confirm.queue_free()
	_equip_confirm = null


func handle_key(event: InputEvent) -> void:
	if host.engine == null or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_N:
			if not host.campaign_battle:
				host._start_battle()
		KEY_F:
			host._toggle_fast()
		KEY_ESCAPE:
			cancel_selection()
		KEY_SPACE:
			end_turn()


func handle_drag_end() -> void:
	if selected >= 0 and not host._input_locked() and not sacrifice_armed:
		selected = -1
		host._render_ui(true)


func cancel_selection() -> void:
	if selected < 0 and not sacrifice_armed:
		return
	var was_sacrifice := sacrifice_armed
	selected = -1
	sacrifice_armed = false
	host._render_ui(true)
	if was_sacrifice:
		_restore_sacrifice_status()


# ------------------------------------------------------------------- input

func on_hand_pressed(index: int) -> void:
	if host._input_locked():
		return
	if sacrifice_armed:
		_submit_sacrifice(true, index)
		return
	Sfx.play(host, "select", -6.0)
	selected = index if selected != index else -1
	host._render_ui(true)


func on_hand_drag(index: int) -> void:
	if host._input_locked() or sacrifice_armed:
		return
	# Highlight targets without rebuilding the hand mid-drag.
	selected = index
	var targets: Dictionary = host.engine.get_place_slots(index)
	host.presenter.set_targets(targets)


func on_slot_pressed(side: String, pos: int) -> void:
	if host._input_locked():
		inspect_slot(side, pos)
		return
	if sacrifice_armed:
		if side == "player":
			_submit_sacrifice(false, pos)
		return
	if selected < 0:
		inspect_slot(side, pos)
		return
	_try_move(selected, side, pos)


func on_slot_inspect_requested(side: String, pos: int) -> void:
	inspect_slot(side, pos)


## Open the full unit detail popup for the deployed card in this slot.
func inspect_slot(side: String, pos: int) -> bool:
	if host == null or host.presenter == null:
		return false
	var units: Dictionary = host.presenter.units
	if not units.has(side):
		return false
	var side_units: Array = units[side]
	if pos < 0 or pos >= side_units.size():
		return false
	var unit = side_units[pos]
	if unit == null or not is_instance_valid(unit) or not unit.has_method("show_detail"):
		return false
	unit.show_detail()
	return true


func on_hand_dropped(hand_index: int, side: String, pos: int, uid: String) -> void:
	if host._input_locked() or sacrifice_armed:
		return
	var card = host.presenter.hand_cards["player"][hand_index]
	if card == null or str((card as Dictionary).get("uid", "")) != uid:
		host._show_error("That card changed while dragging; try again.")
		return
	_try_move(hand_index, side, pos)


func toggle_sacrifice() -> void:
	if host._input_locked() or not bool(host.engine.own.is_sacrifice):
		return
	if not sacrifice_armed and host.status_label != null:
		status_before_sacrifice = host.status_label.text
	sacrifice_armed = not sacrifice_armed
	Sfx.play(host, "click", -6.0)
	host._render_ui(true)
	if not sacrifice_armed:
		_restore_sacrifice_status()


func end_turn() -> void:
	if host._input_locked():
		return
	Sfx.play(host, "click", -5.0)
	var round := int(host.engine.round)
	var error_code: String = host.engine.handle_attack()
	if not error_code.is_empty():
		host._show_error(error_code)
		return
	_trace({"event": "end_turn", "round": round})
	host._after_action()


func surrender() -> void:
	if host._input_locked():
		return
	var round := int(host.engine.round)
	host.engine.handle_surrender()
	_trace({"event": "surrender", "round": round})
	host._after_action()


# ----------------------------------------------------------------- actions

func _try_move(hand_index: int, side: String, pos: int) -> void:
	var targets: Dictionary = host.engine.get_place_slots(hand_index)
	var legal: Array = targets.get("own" if side == "player" else "enemy", [])
	if pos not in legal:
		host._show_error("That is not a legal target for this card.")
		return
	var card = host.engine.own.get_hand_card(hand_index)
	var replaced = _item_being_replaced(card, side, pos)
	if replaced != null:
		_confirm_equip_replace(hand_index, side, pos, card, replaced)
		return
	_commit_move(hand_index, side, pos)


## The equipped item that playing `card` on this target would overwrite, or null.
func _item_being_replaced(card: Variant, side: String, pos: int) -> Variant:
	if side != "player" or not (card is Dictionary):
		return null
	var card_type := str((card as Dictionary).get("type", ""))
	if card_type != "equip" and card_type != "armor":
		return null
	var slot = host.engine.own.get_battle_card(pos)
	if slot == null or slot.item == null:
		return null
	return slot.item


func _confirm_equip_replace(
	hand_index: int, side: String, pos: int, card: Dictionary, old_item: Dictionary
) -> void:
	if host._input_locked() or (_equip_confirm != null and is_instance_valid(_equip_confirm)):
		return
	var slot = host.engine.own.get_battle_card(pos)
	var monster_name := str(slot.monster.get("name", "This creature"))
	var old_name := str(old_item.get("name", "the equipped item"))
	var new_name := str(card.get("name", "this item"))
	var dialog := ConfirmationDialog.new()
	dialog.theme = UIFactory.dark_theme()
	dialog.title = "Replace equipment?"
	dialog.dialog_text = "%s already has %s equipped.\nEquip %s in its place?" % [
		monster_name, old_name, new_name
	]
	dialog.ok_button_text = "Replace"
	dialog.cancel_button_text = "Cancel"
	dialog.confirmed.connect(func():
		_equip_confirm = null
		_commit_move(hand_index, side, pos))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			if _equip_confirm == dialog:
				_equip_confirm = null
				if selected >= 0:
					selected = -1
					if not host._input_locked():
						host._render_ui(true)
			dialog.queue_free())
	_equip_confirm = dialog
	host.add_child(dialog)
	UIFactory.popup_centered_sized(dialog, Vector2i(460, 220))


func _commit_move(hand_index: int, side: String, pos: int) -> void:
	if host._input_locked():
		return
	var played = host.engine.own.get_hand_card(hand_index)
	var card: Dictionary = played if played is Dictionary else {}
	var round := int(host.engine.round)
	var error_code: String = host.engine.handle_move(
		{"src_pos": hand_index, "is_enemy": side == "enemy", "target_pos": pos}
	)
	if not error_code.is_empty():
		host._show_error(error_code)
		return
	_trace({
		"event": "play", "round": round, "card": str(card.get("id", "")),
		"card_name": str(card.get("name", "")), "target_side": side, "target_pos": pos,
	})
	host._after_action()


func _submit_sacrifice(is_hand: bool, pos: int) -> void:
	var round := int(host.engine.round)
	var source = null
	if is_hand:
		source = host.engine.own.get_hand_card(pos)
	else:
		var slot = host.engine.own.get_battle_card(pos)
		if slot != null:
			source = slot.monster
	var card: Dictionary = source if source is Dictionary else {}
	var error_code: String = host.engine.handle_sacrifice({"is_hand": is_hand, "pos": pos})
	if not error_code.is_empty():
		host._show_error(error_code)
		return
	_trace({
		"event": "sacrifice", "round": round, "card": str(card.get("id", "")),
		"card_name": str(card.get("name", "")),
		"from": "hand" if is_hand else "board", "pos": pos,
	})
	host._after_action()


## Best-effort trace of player battle actions for the active campaign run.
func _trace(entry: Dictionary) -> void:
	if host == null or not bool(host.campaign_battle) or not CampaignSession.has_run():
		return
	CampaignSession.log_run_event(entry)


func _restore_sacrifice_status() -> void:
	if host.status_label != null:
		host.presenter.set_status(status_before_sacrifice)
