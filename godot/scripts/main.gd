extends Control

## Monster Battle scene composition root.
##
## The scene owns flow and input only: content loading, battle lifecycle,
## player actions, result routing and presenter wiring. Layout construction
## lives in BattleScreenLayout; rules live in BattleEngine; animation lives in
## BattlePresenter. Each step of _ready stays small and typed.

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleContent = preload("res://scripts/core/battle_content.gd")
const ContentLoader = preload("res://scripts/core/content_loader.gd")
const Presenter = preload("res://scripts/ui/battle/battle_presenter.gd")
const BattleHandView = preload("res://scripts/ui/battle/battle_hand_view.gd")
const BattleResultOverlay = preload("res://scripts/ui/battle/battle_result_overlay.gd")
const BattleErrorScreen = preload("res://scripts/ui/battle/battle_error_screen.gd")
const BattleScreenLayout = preload("res://scripts/ui/battle/battle_screen_layout.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")
const CardDetailPopup = preload("res://scripts/ui/cards/card_detail_popup.gd")
const CrystalGem = preload("res://scripts/ui/battle/crystal_gem.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")

var cards: Dictionary = {}
var setup: Dictionary = {}
var engine: BattleEngine = null
var load_error := ""

var presenter := Presenter.new()
var selected := -1
var sacrifice_armed := false
var _status_before_sacrifice := ""

var round_label: Label
var status_label: Label
var crystal_host: CrystalGem
var log_box: VBoxContainer
var sacrifice_button: Button
var end_turn_button: Button
var surrender_button: Button
var speed_label: Label
var hand_buttons: Array = []
var hand_view: BattleHandView = null
var frames := {"player": [], "enemy": []}
var hand_host: Control
var campaign_battle := false
var result_shown := false
## Action-error popups are development aids; release builds keep only the sound.
var show_action_errors := OS.is_debug_build()
var _result_overlay: Control = null
var _result_title := ""
var _detail_popup: PopupPanel = null
var _equip_confirm: ConfirmationDialog = null
var _banner_host: Control = null


func _ready() -> void:
	theme = UIFactory.dark_theme()
	var loaded: Dictionary = ContentLoader.load_game_content(
		"res://data/cards.json",
		"res://data/battle_setup.json"
	)
	if not _apply_loaded_content(loaded):
		_discard_presenter()
		return
	_build_layout()
	_set_playback_rate(PlaybackSettings.load_rate())
	add_child(presenter)
	_start_battle.call_deferred()


## Validate loaded content and campaign setup, then store it for the scene.
## Returns false after showing the content-error screen.
func _apply_loaded_content(loaded: Dictionary) -> bool:
	if not bool(loaded.get("ok", false)):
		load_error = str(loaded.get("error", "Content could not be loaded."))
		_build_error_screen()
		return false
	cards = loaded.cards
	setup = loaded.setup
	campaign_battle = CampaignSession.battle_active
	if campaign_battle:
		setup = CampaignSession.encounter(setup)
	var content_errors: Array = BattleContent.validate_content(cards, setup)
	if not content_errors.is_empty():
		load_error = "Content validation failed:\n" + "\n".join(content_errors)
		_build_error_screen()
		return false
	return true


func _unhandled_key_input(event: InputEvent) -> void:
	if engine == null or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_N:
			_start_new_battle_shortcut()
		KEY_F:
			_toggle_fast()
		KEY_ESCAPE:
			_cancel_selection()
		KEY_SPACE:
			_end_turn()


func _start_new_battle_shortcut() -> void:
	if not campaign_battle:
		_start_battle()


func _cancel_selection() -> void:
	if selected < 0 and not sacrifice_armed:
		return
	var was_sacrifice := sacrifice_armed
	selected = -1
	sacrifice_armed = false
	_render_ui(true)
	if was_sacrifice:
		_restore_sacrifice_status()


func _notification(what: int) -> void:
	# A drag released outside a legal slot must not leave the card selected.
	if what == NOTIFICATION_DRAG_END and not get_viewport().gui_is_drag_successful():
		if selected >= 0 and not _input_locked() and not sacrifice_armed:
			selected = -1
			_render_ui(true)


# ---------------------------------------------------------------- battle flow

func _start_battle() -> void:
	_reset_battle_state()
	engine = BattleEngine.new(cards, setup, _battle_seed())
	engine.start()
	presenter.setup(engine)
	_reset_hand_pose()
	status_label.text = "Battle joined — wipe out the enemy deck."
	presenter.battle_log.clear()
	_render_ui(false)
	presenter.enqueue(engine.take_commands())


func _reset_battle_state() -> void:
	selected = -1
	sacrifice_armed = false
	result_shown = false
	_result_title = ""
	_dismiss_result_overlay()
	CardDetailPopup.dismiss(_detail_popup)
	_detail_popup = null
	if _equip_confirm != null and is_instance_valid(_equip_confirm):
		_equip_confirm.queue_free()
	_equip_confirm = null
	sacrifice_button.disabled = false
	end_turn_button.disabled = false
	surrender_button.disabled = false


func _dismiss_result_overlay() -> void:
	if _result_overlay != null and is_instance_valid(_result_overlay):
		_result_overlay.queue_free()
	_result_overlay = null


func _discard_presenter() -> void:
	if presenter != null and is_instance_valid(presenter):
		presenter.free()
		presenter = null


func _battle_seed() -> int:
	if campaign_battle:
		return CampaignSession.battle_seed(CampaignSession.run_seed(), CampaignSession.node_index())
	return int(randi() % CampaignSession.MAX_RUN_SEED)


func _input_locked() -> bool:
	return engine == null or presenter.busy or bool(engine.is_over)


## One player action has been accepted: re-render locked, then play back.
func _after_action() -> void:
	selected = -1
	sacrifice_armed = false
	if hand_view != null and hand_view.hovered_card >= 0:
		var previous := hand_view.hovered_card
		hand_view.hovered_card = -1
		hand_view.update_pose(previous)
	_render_ui(false)
	presenter.enqueue(engine.take_commands())


func _try_move(hand_index: int, side: String, pos: int) -> void:
	var targets: Dictionary = engine.get_place_slots(hand_index)
	var legal: Array = targets.get("own" if side == "player" else "enemy", [])
	if pos not in legal:
		_show_error("That is not a legal target for this card.")
		return
	var card = engine.own.get_hand_card(hand_index)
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
	var slot = engine.own.get_battle_card(pos)
	if slot == null or slot.item == null:
		return null
	return slot.item


func _confirm_equip_replace(
	hand_index: int, side: String, pos: int, card: Dictionary, old_item: Dictionary
) -> void:
	if _input_locked() or (_equip_confirm != null and is_instance_valid(_equip_confirm)):
		return
	var slot = engine.own.get_battle_card(pos)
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
					if not _input_locked():
						_render_ui(true)
			dialog.queue_free())
	_equip_confirm = dialog
	add_child(dialog)
	dialog.popup_centered(Vector2i(460, 220))


func _commit_move(hand_index: int, side: String, pos: int) -> void:
	if _input_locked():
		return
	var error_code: String = engine.handle_move(
		{"src_pos": hand_index, "is_enemy": side == "enemy", "target_pos": pos}
	)
	if not error_code.is_empty():
		_show_error(error_code)
		return
	_after_action()


func _submit_sacrifice(is_hand: bool, pos: int) -> void:
	var error_code: String = engine.handle_sacrifice({"is_hand": is_hand, "pos": pos})
	if not error_code.is_empty():
		_show_error(error_code)
		return
	_after_action()


func _end_turn() -> void:
	if _input_locked():
		return
	Sfx.play(self, "click", -5.0)
	var error_code: String = engine.handle_attack()
	if not error_code.is_empty():
		_show_error(error_code)
		return
	_after_action()


func _surrender() -> void:
	if _input_locked():
		return
	engine.handle_surrender()
	_after_action()


# ------------------------------------------------------------------- input

func _on_hand_pressed(index: int) -> void:
	if _input_locked():
		return
	if sacrifice_armed:
		_submit_sacrifice(true, index)
		return
	Sfx.play(self, "select", -6.0)
	selected = index if selected != index else -1
	_render_ui(true)


func _on_hand_drag(index: int) -> void:
	if _input_locked() or sacrifice_armed:
		return
	# Highlight targets without rebuilding the hand mid-drag.
	selected = index
	var targets: Dictionary = engine.get_place_slots(index)
	presenter.set_targets(targets)


func _on_slot_pressed(side: String, pos: int) -> void:
	if _input_locked():
		return
	if sacrifice_armed:
		if side == "player":
			_submit_sacrifice(false, pos)
		return
	if selected < 0:
		return
	_try_move(selected, side, pos)


func _on_hand_dropped(hand_index: int, side: String, pos: int, uid: String) -> void:
	if _input_locked() or sacrifice_armed:
		return
	var card = presenter.hand_cards["player"][hand_index]
	if card == null or str((card as Dictionary).get("uid", "")) != uid:
		_show_error("That card changed while dragging; try again.")
		return
	_try_move(hand_index, side, pos)


func _restore_sacrifice_status() -> void:
	if status_label != null:
		presenter.set_status(_status_before_sacrifice)


func _toggle_sacrifice() -> void:
	if _input_locked() or not bool(engine.own.is_sacrifice):
		return
	if not sacrifice_armed and status_label != null:
		_status_before_sacrifice = status_label.text
	sacrifice_armed = not sacrifice_armed
	Sfx.play(self, "click", -6.0)
	_render_ui(true)
	if not sacrifice_armed:
		_restore_sacrifice_status()


func _toggle_fast() -> void:
	Sfx.play(self, "click", -6.0)
	var current := 1.0 / presenter.speed if presenter.speed > 0.0 else 1.0
	var next_rate := Layout.next_playback_rate(current)
	_set_playback_rate(next_rate)
	PlaybackSettings.save_rate(next_rate)


func _set_playback_rate(rate: float) -> void:
	presenter.speed = 1.0 / rate
	_show_speed_indicator(rate)


## Keeps the current battle speed on screen, gold when it is not normal.
func _show_speed_indicator(rate: float) -> void:
	if speed_label == null:
		return
	speed_label.text = "SPEED  ×%.1f" % rate
	var normal := is_equal_approx(rate, 1.0)
	speed_label.add_theme_color_override("font_color", Layout.C_MUTED if normal else Layout.C_GOLD)


func _open_settings() -> void:
	PlaybackSettings.open_dialog(self, _set_playback_rate)


func _show_card_detail(card: Dictionary) -> void:
	_detail_popup = CardDetailPopup.replace(_detail_popup, self, card)


func _playback_finished() -> void:
	_render_ui(not engine.is_over)
	if engine.is_over:
		_finish_battle_ui()
	else:
		_sync_hover_with_pointer(true)


func _finish_battle_ui() -> void:
	surrender_button.disabled = true
	end_turn_button.disabled = true
	sacrifice_button.disabled = true
	if result_shown:
		return
	result_shown = true
	# finish_battle advances the node, so snapshot the encounter name first.
	_result_title = str(setup.get("title", ""))
	if campaign_battle:
		CampaignSession.finish_battle(engine.win_user_id == engine.own.user_id, engine.round)
	_show_result_menu()


func _show_result_menu() -> void:
	_dismiss_result_overlay()
	var overlay := BattleResultOverlay.new()
	_result_overlay = overlay
	overlay.primary_pressed.connect(_on_result_primary)
	overlay.menu_pressed.connect(_leave_to_menu)
	add_child(overlay)
	var won := engine.win_user_id == engine.own.user_id
	overlay.present({
		"won": won,
		"is_campaign": campaign_battle,
		"kicker": Layout.result_kicker(
			campaign_battle, _result_title,
			str(CampaignSession.current_node().get("name", "SHADOW ROAD"))
		),
		"rounds": engine.round,
		"player_left": int(presenter.totals.get("player", 0)),
		"enemy_left": int(presenter.totals.get("enemy", 0)),
	})


func _on_result_primary() -> void:
	if campaign_battle:
		_leave_battle("res://scenes/menu.tscn")
	else:
		_rematch()


func _leave_battle(scene_path: String) -> void:
	Sfx.play(self, "click", -4.0)
	get_tree().change_scene_to_file(scene_path)


## Leave a campaign result screen for the title instead of the route screen.
func _leave_to_menu() -> void:
	if campaign_battle:
		CampaignSession.return_to_route = false
	_leave_battle("res://scenes/menu.tscn")


func _rematch() -> void:
	Sfx.play(self, "click", -4.0)
	_start_battle()


# ---------------------------------------------------------------- rendering

func _render_ui(interactive: bool) -> void:
	if engine == null:
		return
	var locked := _input_locked()
	var targets := {"own": [], "enemy": []}
	if interactive and selected >= 0:
		targets = engine.get_place_slots(selected)
	elif interactive and sacrifice_armed:
		var occupied: Array = []
		for pos in range(3):
			if engine.own.get_battle_card(pos) != null:
				occupied.append(pos)
		targets = {"own": occupied, "enemy": []}
	presenter.render_hand(selected, targets, interactive and not locked, sacrifice_armed)
	sacrifice_button.disabled = locked or not bool(engine.own.is_sacrifice)
	sacrifice_button.text = "CANCEL SACRIFICE" if sacrifice_armed else "SACRIFICE"
	if sacrifice_armed:
		presenter.set_status("Choose one of your creatures or cards to sacrifice.")
	sacrifice_button.add_theme_color_override("font_color", Layout.C_GOLD if sacrifice_armed else Layout.C_TEXT)
	end_turn_button.disabled = locked
	surrender_button.disabled = locked or bool(engine.is_over)


# ------------------------------------------------------------------ layout

func _build_layout() -> void:
	var layout := BattleScreenLayout.build(
		self, setup, campaign_battle, presenter.battle_log,
		_open_settings, _toggle_sacrifice, _end_turn, _input_locked
	)
	frames = layout.frames
	round_label = layout.round_label
	speed_label = layout.speed_label
	status_label = layout.status_label
	crystal_host = layout.crystal_host
	log_box = layout.log_box
	sacrifice_button = layout.sacrifice_button
	end_turn_button = layout.end_turn_button
	surrender_button = layout.surrender_button
	hand_view = layout.hand_view
	hand_view.detail_requested.connect(_show_card_detail)
	hand_host = layout.hand_host
	hand_buttons = layout.hand_buttons
	_banner_host = layout.banner_host
	presenter.enemy_info_label = layout.enemy_info_label
	presenter.board_layer = layout.board_layer
	_finish_wiring.call_deferred()
	_layout_hand.call_deferred()


func _finish_wiring() -> void:
	presenter.hand_buttons = hand_buttons
	presenter.frames = frames
	presenter.crystal_host = crystal_host
	presenter.round_label = round_label
	presenter.status_label = status_label
	presenter.log_box = log_box
	presenter.banner_host = _banner_host
	presenter.hand_card_pressed.connect(_on_hand_pressed)
	presenter.hand_drag_started.connect(_on_hand_drag)
	presenter.slot_pressed.connect(_on_slot_pressed)
	presenter.hand_dropped.connect(_on_hand_dropped)
	presenter.playback_finished.connect(_playback_finished)


func _layout_hand() -> void:
	if hand_view != null:
		hand_view.layout_hand()


func _reset_hand_pose() -> void:
	if hand_view != null:
		hand_view.reset_pose()


func _update_hand_card_pose(index: int) -> void:
	if hand_view != null:
		hand_view.update_pose(index)


func _sync_hover_with_pointer(enabled: bool) -> void:
	if hand_view != null:
		hand_view.sync_hover_with_pointer(enabled)


# ------------------------------------------------------------------- misc

## Action errors are a development aid. Release builds keep the error sound
## and skip the popup, so the game does not lecture players about misses.
func _show_error(code: String) -> void:
	Sfx.play(self, "error", -4.0)
	if not show_action_errors:
		return
	var popup := _make_error_popup(code)
	add_child(popup)
	popup.popup_centered(Vector2i(420, 170))


func _make_error_popup(code: String) -> AcceptDialog:
	var popup := AcceptDialog.new()
	popup.theme = UIFactory.dark_theme()
	popup.title = "Action not available"
	popup.dialog_text = Layout.error_message(code)
	popup.confirmed.connect(popup.queue_free)
	popup.canceled.connect(popup.queue_free)
	popup.close_requested.connect(popup.queue_free)
	return popup


func _build_error_screen() -> void:
	add_child(BattleErrorScreen.show_error(load_error))
