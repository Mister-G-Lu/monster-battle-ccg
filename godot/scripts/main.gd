extends Control

## Monster Battle — Godot prototype front-end.
##
## Builds the whole layout in code, drives the Lua-faithful BattleEngine,
## and lets BattlePresenter animate the resulting command stream. This file
## owns layout + input only: no rules decisions live here.

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const ContentLoader = preload("res://scripts/core/content_loader.gd")
const Presenter = preload("res://scripts/ui/battle_presenter.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const CardDetailPopup = preload("res://scripts/ui/card_detail_popup.gd")
const CrystalGem = preload("res://scripts/ui/crystal_gem.gd")
const LaneSlot = preload("res://scripts/ui/lane_slot.gd")
const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const BattleTable = preload("res://scripts/ui/battle_table.gd")
const PlaybackSettings = preload("res://scripts/ui/playback_settings.gd")
const Sfx = preload("res://scripts/ui/sfx.gd")

const HAND_ANCHOR := Vector2(0.08, 0.635)
const HAND_SPAN := Vector2(0.84, 0.345)
const CRYSTAL_ANCHOR := Vector2(0.865, 0.70)
const CRYSTAL_SPAN := Vector2(0.115, 0.21)
const END_TURN_ANCHOR := Vector2(0.87, 0.925)
const END_TURN_SPAN := Vector2(0.105, 0.06)
const HOVER_SCALE := 1.08
const HOVER_LIFT := 18.0

const C_BG := Color("#091114")
const C_PANEL := Color("#172323")
const C_PANEL_ALT := Color("#253433")
const C_BORDER := Color("#46574d")
const C_TEXT := Color("#f1ecd9")
const C_MUTED := Color("#aaa994")
const C_GOLD := Color("#d8aa5c")
const C_BLUE := Color("#81c7bd")
const C_RED := Color("#e37d62")
const C_GREEN := Color("#8ecd82")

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
var hand_rest_positions: Array[Vector2] = []
var hand_rest_rotations: Array[float] = []
var hovered_card := -1
var frames := {"player": [], "enemy": []}
var hand_host: Control
var campaign_battle := false
var result_shown := false
## Action-error popups are development aids; release builds keep only the sound.
var show_action_errors := OS.is_debug_build()
var _hover_tweens: Dictionary = {}
var _result_overlay: Control = null
var _result_title := ""
var _detail_popup: PopupPanel = null
var _equip_confirm: ConfirmationDialog = null


func _ready() -> void:
	theme = UIFactory.dark_theme()
	var loaded: Dictionary = ContentLoader.load_game_content(
		"res://data/cards_player.json",
		"res://data/cards_enemy.json",
		"res://data/battle_setup.json"
	)
	if not loaded.ok:
		load_error = str(loaded.error)
		_build_error_screen()
		return
	cards = loaded.cards
	setup = loaded.setup
	campaign_battle = CampaignSession.battle_active
	if campaign_battle:
		setup = CampaignSession.encounter(setup)
	var content_errors: Array = BattleEngine.validate_content(cards, setup)
	if not content_errors.is_empty():
		load_error = "Content validation failed:\n" + "\n".join(content_errors)
		_build_error_screen()
		return
	_build_layout()
	_set_playback_rate(PlaybackSettings.load_rate())
	add_child(presenter)
	_start_battle.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_N:
				if not campaign_battle:
					_start_battle()
			KEY_F:
				_toggle_fast()
			KEY_ESCAPE:
				if selected >= 0 or sacrifice_armed:
					var was_sacrifice := sacrifice_armed
					selected = -1
					sacrifice_armed = false
					_render_ui(true)
					if was_sacrifice:
						_restore_sacrifice_status()
			KEY_SPACE:
				_end_turn()


func _notification(what: int) -> void:
	# A drag released outside a legal slot must not leave the card selected.
	if what == NOTIFICATION_DRAG_END and not get_viewport().gui_is_drag_successful():
		if selected >= 0 and not _input_locked() and not sacrifice_armed:
			selected = -1
			_render_ui(true)


# ---------------------------------------------------------------- battle flow

func _start_battle() -> void:
	selected = -1
	sacrifice_armed = false
	hovered_card = -1
	result_shown = false
	_result_title = ""
	if _result_overlay != null and is_instance_valid(_result_overlay):
		_result_overlay.queue_free()
	_result_overlay = null
	CardDetailPopup.dismiss(_detail_popup)
	_detail_popup = null
	if _equip_confirm != null and is_instance_valid(_equip_confirm):
		_equip_confirm.queue_free()
	_equip_confirm = null
	sacrifice_button.disabled = false
	end_turn_button.disabled = false
	surrender_button.disabled = false
	var seed_value := int(CampaignSession.run.get("seed", 0)) + int(CampaignSession.run.get("node", 0)) * 1009 if campaign_battle else int(randi() % 2147483647)
	engine = BattleEngine.new(cards, setup, seed_value)
	engine.start()
	presenter.setup(engine)
	_reset_hand_pose()
	status_label.text = "Battle joined — wipe out the enemy deck."
	if log_box != null:
		for child in log_box.get_children():
			log_box.remove_child(child)
			child.queue_free()
	_render_ui(false)
	presenter.enqueue(engine.take_commands())


func _input_locked() -> bool:
	return engine == null or presenter.busy or bool(engine.is_over)


## One player action has been accepted: re-render locked, then play back.
func _after_action() -> void:
	selected = -1
	sacrifice_armed = false
	if hovered_card >= 0:
		var previous := hovered_card
		hovered_card = -1
		_update_hand_card_pose(previous)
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
	var next_rate := next_playback_rate(current)
	_set_playback_rate(next_rate)
	PlaybackSettings.save_rate(next_rate)


## Returns the next battle speed in the F-key cycle, wrapping to the slowest.
static func next_playback_rate(current: float) -> float:
	for candidate in PlaybackSettings.RATES:
		if current < float(candidate) - 0.01:
			return float(candidate)
	return float(PlaybackSettings.RATES[0])


func _set_playback_rate(rate: float) -> void:
	presenter.speed = 1.0 / rate
	_show_speed_indicator(rate)


## Keeps the current battle speed on screen, gold when it is not normal.
func _show_speed_indicator(rate: float) -> void:
	if speed_label == null:
		return
	speed_label.text = "SPEED  ×%.1f" % rate
	var normal := is_equal_approx(rate, 1.0)
	speed_label.add_theme_color_override("font_color", C_MUTED if normal else C_GOLD)


func _open_settings() -> void:
	PlaybackSettings.open_dialog(self, _set_playback_rate)


func _show_card_detail(card: Dictionary) -> void:
	_detail_popup = CardDetailPopup.replace(_detail_popup, self, card)


func _playback_finished() -> void:
	_render_ui(not engine.is_over)
	if engine.is_over:
		surrender_button.disabled = true
		end_turn_button.disabled = true
		sacrifice_button.disabled = true
		if not result_shown:
			result_shown = true
			# finish_battle advances the node, so snapshot the encounter name first.
			_result_title = str(setup.get("title", ""))
			if campaign_battle:
				CampaignSession.finish_battle(engine.win_user_id == engine.own.user_id)
			_show_result_menu()
	else:
		_sync_hover_with_pointer(true)


## Result screens use the encounter name captured before the campaign advanced.
static func result_kicker(is_campaign: bool, encounter_title: String, fallback: String) -> String:
	if not is_campaign:
		return "TRAINING BATTLE"
	var label := encounter_title if not encounter_title.is_empty() else fallback
	return label.to_upper()


func _show_result_menu() -> void:
	if _result_overlay != null and is_instance_valid(_result_overlay):
		_result_overlay.queue_free()
	var won := engine.win_user_id == engine.own.user_id
	var accent := C_GOLD if won else C_RED
	var shade := ColorRect.new()
	shade.name = "ResultOverlay"
	shade.color = Color(0.03, 0.06, 0.06, 0.74)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.modulate.a = 0.0
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	# Hand cards carry small z_index values, so the overlay must sit above them.
	shade.z_index = 100
	add_child(shade)
	_result_overlay = shade
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(Color("#15211f"), accent, 18, 2, 38, 30)
	)
	panel.custom_minimum_size = Vector2(430, 0)
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	panel.add_child(stack)
	var kicker_text := result_kicker(
		campaign_battle, _result_title, str(CampaignSession.current_node().get("name", "SHADOW ROAD"))
	)
	var kicker := _quiet_label(kicker_text, 11, Color("#c9c2a6"), true)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(kicker)
	var heading := _quiet_label("VICTORY" if won else "DEFEAT", 48, accent, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(heading)
	var line := _quiet_label(
		"The enemy deck is wiped out." if won else "Your forces were wiped out.", 13, C_TEXT
	)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(line)
	var stat_panel := PanelContainer.new()
	stat_panel.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(Color("#0f1817"), Color("#33433e"), 12, 1, 18, 12)
	)
	stack.add_child(stat_panel)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stat_panel.add_child(stats)
	stats.add_child(_stat_row("Rounds survived", str(engine.round)))
	stats.add_child(_stat_row("Your creatures left", "%d" % int(presenter.totals.get("player", 0))))
	stats.add_child(_stat_row("Enemy creatures left", "%d" % int(presenter.totals.get("enemy", 0))))
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	stack.add_child(buttons)
	var primary_text := "Rematch"
	if campaign_battle:
		primary_text = "Continue campaign" if won else "Continue"
	var primary := _button(primary_text, accent)
	primary.custom_minimum_size = Vector2(260, 48)
	var primary_dark := not campaign_battle or won
	primary.add_theme_color_override("font_color", Color("#1a1d24") if primary_dark else C_TEXT)
	primary.add_theme_color_override("font_hover_color", Color("#1a1d24") if primary_dark else C_TEXT)
	if campaign_battle:
		primary.pressed.connect(func(): _leave_battle("res://scenes/menu.tscn"))
	else:
		primary.pressed.connect(_rematch)
	buttons.add_child(primary)
	var menu := _button("Main menu", C_PANEL_ALT)
	menu.custom_minimum_size = Vector2(260, 42)
	menu.pressed.connect(_leave_to_menu)
	buttons.add_child(menu)
	panel.scale = Vector2(0.92, 0.92)
	panel.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(shade) or not is_instance_valid(panel):
		return
	panel.pivot_offset = panel.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(shade, "modulate:a", 1.0, 0.18)
	tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _stat_row(caption: String, value: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var left := _quiet_label(caption, 12, C_MUTED)
	left.autowrap_mode = TextServer.AUTOWRAP_OFF
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right := _quiet_label(value, 12, C_TEXT, true)
	right.autowrap_mode = TextServer.AUTOWRAP_OFF
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(right)
	return row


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
	sacrifice_button.add_theme_color_override("font_color", C_GOLD if sacrifice_armed else C_TEXT)
	end_turn_button.disabled = locked
	surrender_button.disabled = locked or bool(engine.is_over)


# ------------------------------------------------------------------ layout

func _build_layout() -> void:
	var background := BattleTable.new()
	background.name = "BattleTable"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	# Six terrain pads are the board. The forest remains visible between them.
	var enemy_caption := _quiet_label(str(setup.get("enemy_name", "OPPONENT")).to_upper() if campaign_battle else "OPPONENT", 11, Color("#e9c5a0"), true)
	_place(enemy_caption, Vector2(0.115, 0.145), Vector2(0.18, 0.035))
	var player_caption := _quiet_label("YOUR CREATURES", 11, Color("#c5d5a7"), true)
	_place(player_caption, Vector2(0.115, 0.410), Vector2(0.22, 0.035))

	var enemy_row := _build_terrain_row("enemy")
	_place(enemy_row, Vector2(0.105, 0.18), Vector2(0.79, 0.20))
	var player_row := _build_terrain_row("player")
	_place(player_row, Vector2(0.105, 0.44), Vector2(0.79, 0.20))

	var enemy_info := _quiet_label("ENEMY DECK", 15, Color("#f3d79b"), true)
	enemy_info.autowrap_mode = TextServer.AUTOWRAP_OFF
	_place(enemy_info, Vector2(0.035, 0.025), Vector2(0.36, 0.05))
	presenter.enemy_info_label = enemy_info
	round_label = _quiet_label("ROUND 01", 12, Color("#f3d79b"), true)
	round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(round_label, Vector2(0.42, 0.035), Vector2(0.16, 0.035))
	var settings_button := _button("SETTINGS", C_PANEL_ALT)
	settings_button.pressed.connect(_open_settings)
	_place(settings_button, Vector2(0.615, 0.025), Vector2(0.10, 0.045))
	speed_label = _quiet_label("SPEED  ×1.0", 11, C_MUTED, true)
	speed_label.name = "SpeedBadge"
	speed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(speed_label, Vector2(0.725, 0.025), Vector2(0.15, 0.045))
	status_label = _quiet_label("", 11, Color("#e4dfc8"))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(status_label, Vector2(0.28, 0.075), Vector2(0.44, 0.03))

	# Big blue mana-style crystal beside the hand and END TURN, easy to read.
	crystal_host = CrystalGem.new()
	crystal_host.name = "CrystalGem"
	_place(crystal_host, CRYSTAL_ANCHOR, CRYSTAL_SPAN)
	log_box = null

	# Keep the two essential action controls tucked beside the floating hand.
	sacrifice_button = _button("SACRIFICE", Color("#34352d"))
	sacrifice_button.custom_minimum_size = Vector2(142, 42)
	sacrifice_button.pressed.connect(_toggle_sacrifice)
	_place(sacrifice_button, Vector2(0.035, 0.93), Vector2(0.10, 0.052))
	end_turn_button = _button("END TURN  →", Color("#d8aa5c"))
	end_turn_button.custom_minimum_size = Vector2(150, 46)
	end_turn_button.add_theme_color_override("font_color", Color("#1a1d24"))
	end_turn_button.pressed.connect(_end_turn)
	_place(end_turn_button, END_TURN_ANCHOR, END_TURN_SPAN)
	# Keyboard shortcuts remain available without a row of toolbar buttons.
	surrender_button = Button.new()
	surrender_button.visible = false
	add_child(surrender_button)

	# Overlay: unit cards and the turn banner float above the rows.
	var layer := Control.new()
	layer.name = "BoardLayer"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	presenter.board_layer = layer
	layer.add_child(_build_banner())
	_build_hand_row()

	# A second pass after layout so frame sizes are real before spawns.
	call_deferred("_finish_wiring")
	call_deferred("_layout_hand")


func _build_terrain_row(side: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "%s_terrain" % side
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	# Engine position 0 is the front. Place it between the two rear positions.
	for pos in [1, 0, 2]:
		var slab := LaneSlot.new()
		slab.name = "%s_slot_%d" % [side, pos]
		slab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slab.custom_minimum_size = Vector2(0, 156)
		slab.configure(side, pos)
		row.add_child(slab)
		frames[side].append(slab)
	frames[side] = [frames[side][1], frames[side][0], frames[side][2]]
	return row


func _quiet_label(text_value: String, font_size: int, color: Color, bold := false) -> Label:
	var label := UIFactory.label(text_value, font_size, color, bold)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.03, 0.88))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _place(control: Control, anchor: Vector2, span: Vector2) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	control.anchor_left = anchor.x
	control.anchor_top = anchor.y
	control.anchor_right = anchor.x + span.x
	control.anchor_bottom = anchor.y + span.y
	control.offset_left = 0
	control.offset_top = 0
	control.offset_right = 0
	control.offset_bottom = 0
	add_child(control)


func _finish_wiring() -> void:
	presenter.hand_buttons = hand_buttons
	presenter.frames = frames
	presenter.crystal_host = crystal_host
	presenter.round_label = round_label
	presenter.status_label = status_label
	presenter.log_box = log_box
	presenter.banner_host = get_node_or_null("BoardLayer/BannerHost")
	presenter.hand_card_pressed.connect(_on_hand_pressed)
	presenter.hand_drag_started.connect(_on_hand_drag)
	presenter.slot_pressed.connect(_on_slot_pressed)
	presenter.hand_dropped.connect(_on_hand_dropped)
	presenter.playback_finished.connect(_playback_finished)


func _build_hand_row() -> Control:
	hand_host = Control.new()
	hand_host.name = "CardFan"
	hand_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(hand_host, HAND_ANCHOR, HAND_SPAN)
	hand_host.resized.connect(_layout_hand)
	for index in range(4):
		var view = CardView.new()
		hand_host.add_child(view)
		hand_buttons.append(view)
		view.mouse_entered.connect(_on_card_hover.bind(index, true))
		view.mouse_exited.connect(_on_card_hover.bind(index, false))
		view.inspect_requested.connect(_show_card_detail)
	return hand_host


## Computes the fanned hand inside the hand host. Kept static so layout tests
## can check fit and hover clearance without a running scene.
static func hand_layout(host_size: Vector2, count: int) -> Array:
	var result: Array = []
	if count <= 0 or host_size.x <= 0.0 or host_size.y <= 0.0:
		return result
	var card_width := clampf(host_size.x * 0.185, 208.0, 250.0)
	var card_height := minf(card_width * 1.14, maxf(160.0, host_size.y - 22.0))
	var step := card_width * 0.70
	var span := card_width + step * float(maxi(count - 1, 0))
	var start_x := (host_size.x - span) * 0.5
	var middle := float(count - 1) * 0.5
	for index in range(count):
		var offset := float(index) - middle
		result.append({
			"size": Vector2(card_width, card_height),
			"pivot": Vector2(card_width * 0.5, card_height - 24.0),
			"position": Vector2(
				start_x + step * float(index),
				host_size.y - card_height - 14.0 + absf(offset) * 5.0
			),
			"rotation": deg_to_rad(offset * 4.6),
		})
	return result


func _layout_hand() -> void:
	if hand_host == null or hand_buttons.is_empty() or hand_host.size.x <= 0.0:
		return
	var layout := hand_layout(hand_host.size, hand_buttons.size())
	hand_rest_positions.clear()
	hand_rest_rotations.clear()
	for index in range(layout.size()):
		var spec: Dictionary = layout[index]
		var card: Control = hand_buttons[index]
		var rest: Vector2 = spec.position
		var rest_rotation: float = spec.rotation
		# The minimum size must follow the computed card size, or Godot
		# clamps the card back up and pushes it past the bottom edge.
		card.custom_minimum_size = spec.size
		card.size = spec.size
		card.pivot_offset = spec.pivot
		hand_rest_positions.append(rest)
		hand_rest_rotations.append(rest_rotation)
		if index == hovered_card:
			card.position = rest + Vector2(0.0, -HOVER_LIFT)
			card.rotation = 0.0
			card.scale = Vector2(HOVER_SCALE, HOVER_SCALE)
			card.z_index = 40
		else:
			card.position = rest
			card.rotation = rest_rotation
			card.z_index = index


func _reset_hand_pose() -> void:
	for tw in _hover_tweens.values():
		if tw is Tween and tw.is_valid():
			tw.kill()
	_hover_tweens.clear()
	hovered_card = -1
	var layout := hand_layout(hand_host.size, hand_buttons.size()) if hand_host != null else []
	for index in range(layout.size()):
		var card: Control = hand_buttons[index]
		card.scale = Vector2.ONE
	_layout_hand()


func _on_card_hover(index: int, entering: bool) -> void:
	if index < 0 or index >= hand_buttons.size() or index >= hand_rest_positions.size():
		return
	if _input_locked():
		return
	var previous := hovered_card
	if entering:
		hovered_card = index
	elif hovered_card == index:
		hovered_card = -1
	if previous >= 0 and previous != index and previous < hand_buttons.size():
		_update_hand_card_pose(previous)
	_update_hand_card_pose(index)


func _update_hand_card_pose(index: int) -> void:
	if index < 0 or index >= hand_buttons.size() or index >= hand_rest_positions.size():
		return
	if index >= hand_rest_rotations.size():
		return
	var card: Control = hand_buttons[index]
	var hovered := index == hovered_card
	if _hover_tweens.has(index):
		var old = _hover_tweens[index]
		if old is Tween and old.is_valid():
			old.kill()
	card.z_index = 40 if hovered else index
	var target_position: Vector2 = hand_rest_positions[index] + Vector2(0.0, -HOVER_LIFT if hovered else 0.0)
	var target_scale := Vector2(HOVER_SCALE, HOVER_SCALE) if hovered else Vector2.ONE
	var target_rotation: float = 0.0 if hovered else hand_rest_rotations[index]
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(card, "position", target_position, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", target_scale, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "rotation", target_rotation, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tweens[index] = tw


## After playback unlocks, re-check what is under the pointer so a card that was
## hovered during the turn lifts again without needing the mouse to move.
func _sync_hover_with_pointer(enabled: bool) -> void:
	if not enabled or not is_inside_tree():
		return
	var pointer := get_global_mouse_position()
	for index in range(hand_buttons.size()):
		var card: Control = hand_buttons[index]
		if card.get_global_rect().has_point(pointer):
			if hovered_card != index:
				var previous := hovered_card
				hovered_card = index
				if previous >= 0 and previous < hand_buttons.size():
					_update_hand_card_pose(previous)
				_update_hand_card_pose(index)
			return


func _build_banner() -> Control:
	var host := Control.new()
	host.name = "BannerHost"
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.108
	panel.anchor_bottom = 0.108
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_END
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_top = 0
	panel.offset_bottom = 0
	var label := UIFactory.label("", 30, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	label.name = "Label"
	label.custom_minimum_size = Vector2(320, 60)
	panel.add_child(label)
	host.add_child(panel)
	return host


# ------------------------------------------------------------------- misc

func _button(text_value: String, background: Color) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", C_TEXT)
	button.add_theme_color_override("font_hover_color", C_TEXT)
	button.add_theme_color_override("font_disabled_color", Color("#59677d"))
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(background, C_BORDER, 10, 1))
	button.add_theme_stylebox_override(
		"hover", UIFactory.flat_style(background.lightened(0.12), C_BLUE, 10, 1)
	)
	button.add_theme_stylebox_override(
		"pressed", UIFactory.flat_style(background.darkened(0.1), C_BLUE, 10, 1)
	)
	button.add_theme_stylebox_override(
		"disabled", UIFactory.flat_style(Color("#172033"), Color("#263146"), 10, 1)
	)
	return button


## Turn an engine error code into one readable sentence for the player.
static func error_message(code: String) -> String:
	var message := code.replace("_", " ").strip_edges()
	if message.is_empty():
		return message
	message = message.left(1).to_upper() + message.substr(1)
	if not message.ends_with(".") and not message.ends_with("!") and not message.ends_with("?"):
		message += "."
	return message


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
	popup.dialog_text = error_message(code)
	popup.confirmed.connect(popup.queue_free)
	popup.canceled.connect(popup.queue_free)
	popup.close_requested.connect(popup.queue_free)
	return popup


func _build_error_screen() -> void:
	var background := ColorRect.new()
	background.color = C_BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var label := UIFactory.label(
		"Could not start battle\n\n%s" % load_error, 18, C_RED, true, HORIZONTAL_ALIGNMENT_CENTER
	)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.custom_minimum_size = Vector2(680, 200)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
