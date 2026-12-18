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
const LaneSlot = preload("res://scripts/ui/lane_slot.gd")
const ForcesBar = preload("res://scripts/ui/forces_bar.gd")
const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const BattleTable = preload("res://scripts/ui/battle_table.gd")
const PlaybackSettings = preload("res://scripts/ui/playback_settings.gd")
const Sfx = preload("res://scripts/ui/sfx.gd")

const HAND_ANCHOR := Vector2(0.08, 0.635)
const HAND_SPAN := Vector2(0.84, 0.345)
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

var title_label: Label
var subtitle_label: Label
var round_label: Label
var status_label: Label
var crystal_host: HBoxContainer
var log_box: VBoxContainer
var sacrifice_button: Button
var end_turn_button: Button
var surrender_button: Button
var fast_button: Button
var hand_buttons: Array = []
var hand_rest_positions: Array[Vector2] = []
var hand_rest_rotations: Array[float] = []
var hovered_card := -1
var frames := {"player": [], "enemy": []}
var hand_host: Control
var campaign_battle := false
var result_shown := false
var _hover_tweens: Dictionary = {}
var _result_overlay: Control = null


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
	presenter.speed = 1.0 / PlaybackSettings.load_rate()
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
					selected = -1
					sacrifice_armed = false
					_render_ui(true)
			KEY_SPACE:
				_end_turn()


# ---------------------------------------------------------------- battle flow

func _start_battle() -> void:
	selected = -1
	sacrifice_armed = false
	hovered_card = -1
	result_shown = false
	if _result_overlay != null and is_instance_valid(_result_overlay):
		_result_overlay.queue_free()
	_result_overlay = null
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


func _toggle_sacrifice() -> void:
	if _input_locked() or not bool(engine.own.is_sacrifice):
		return
	sacrifice_armed = not sacrifice_armed
	Sfx.play(self, "click", -6.0)
	_render_ui(true)


func _toggle_fast() -> void:
	Sfx.play(self, "click", -6.0)
	var rate := 2.5 if presenter.speed > 0.5 else 1.0
	_set_playback_rate(rate)
	PlaybackSettings.save_rate(rate)


func _set_playback_rate(rate: float) -> void:
	presenter.speed = 1.0 / rate
	fast_button.text = "FAST  ×%.1f" % (1.0 / presenter.speed)
	fast_button.add_theme_color_override(
		"font_color", C_GOLD if presenter.speed < 1.0 else C_TEXT
	)


func _open_settings() -> void:
	var dialog := PlaybackSettings.new()
	dialog.rate_changed.connect(_set_playback_rate)
	add_child(dialog)
	dialog.popup_centered(Vector2i(460, 260))


func _playback_finished() -> void:
	_render_ui(not engine.is_over)
	if engine.is_over:
		surrender_button.disabled = true
		end_turn_button.disabled = true
		sacrifice_button.disabled = true
		if not result_shown:
			result_shown = true
			if campaign_battle:
				CampaignSession.finish_battle(engine.win_user_id == engine.own.user_id)
			_show_result_menu()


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
	var kicker_text := "TRAINING BATTLE"
	if campaign_battle:
		kicker_text = str(CampaignSession.current_node().get("name", "SHADOW ROAD")).to_upper()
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
	var primary_text := "Main menu"
	if campaign_battle and won:
		primary_text = "Continue campaign"
	elif not campaign_battle:
		primary_text = "Rematch"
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
	if not campaign_battle:
		var menu := _button("Main menu", C_PANEL_ALT)
		menu.custom_minimum_size = Vector2(260, 42)
		menu.pressed.connect(func(): _leave_battle("res://scenes/menu.tscn"))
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
	fast_button.disabled = false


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
	status_label = _quiet_label("", 11, Color("#e4dfc8"))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(status_label, Vector2(0.28, 0.075), Vector2(0.44, 0.03))

	crystal_host = HBoxContainer.new()
	crystal_host.add_theme_constant_override("separation", 5)
	crystal_host.alignment = BoxContainer.ALIGNMENT_CENTER
	crystal_host.custom_minimum_size.x = 180
	_place(crystal_host, Vector2(0.73, 0.035), Vector2(0.24, 0.045))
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
	_place(end_turn_button, Vector2(0.87, 0.925), Vector2(0.105, 0.06))
	# Keyboard shortcuts remain available without a row of toolbar buttons.
	fast_button = Button.new()
	fast_button.text = "FAST  ×1.0"
	fast_button.visible = false
	surrender_button = Button.new()
	surrender_button.visible = false
	add_child(fast_button)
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


func _build_header() -> Control:
	var panel := _panel(C_PANEL, C_BORDER, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label = UIFactory.label("BATTLE", 22, C_GOLD, true)
	subtitle_label = UIFactory.label("", 12, C_MUTED)
	titles.add_child(title_label)
	titles.add_child(subtitle_label)
	row.add_child(titles)
	round_label = UIFactory.label("ROUND 01", 14, C_BLUE, true)
	round_label.custom_minimum_size = Vector2(130, 30)
	row.add_child(round_label)
	fast_button = _button("FAST  ×1.0", C_PANEL_ALT)
	fast_button.custom_minimum_size = Vector2(116, 40)
	fast_button.pressed.connect(_toggle_fast)
	row.add_child(fast_button)
	surrender_button = _button("SURRENDER", C_PANEL_ALT)
	surrender_button.custom_minimum_size = Vector2(116, 40)
	surrender_button.pressed.connect(_surrender)
	row.add_child(surrender_button)
	var new_button := _button("NEW  N", C_PANEL_ALT)
	new_button.custom_minimum_size = Vector2(96, 40)
	new_button.pressed.connect(_start_battle)
	row.add_child(new_button)
	return panel


func _build_forces(side: String) -> Control:
	var bar = ForcesBar.new()
	bar.name = "%s_forces" % side
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	presenter.forces[side] = bar
	return bar


func _build_side_status(side: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_build_forces(side))
	var piles := _build_piles_row(side)
	piles.custom_minimum_size.x = 172
	piles.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(piles)
	return row


func _build_piles_row(side: String) -> Control:
	var panel := _panel(Color("#101827"), Color("#263651"), 1)
	panel.name = "%s_piles" % side
	for edge in ["left", "right"]:
		panel.add_theme_constant_override("margin_%s" % edge, 8)
	for edge in ["top", "bottom"]:
		panel.add_theme_constant_override("margin_%s" % edge, 6)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	var caption := UIFactory.label(
		"ENEMY SUPPLY · HIDDEN" if side == "enemy" else "YOUR RESERVES", 9, C_MUTED, true
	)
	stack.add_child(caption)
	var label := UIFactory.label("—", 10, C_TEXT)
	label.tooltip_text = "Monster deck · item deck · cards in hand"
	stack.add_child(label)
	presenter.piles_label[side] = label
	panel.add_child(stack)
	return panel


func _build_board_row(side: String) -> Control:
	# Let the painted terrain read through the empty formations, like a physical
	# battlefield surface, while keeping a firm edge around each drop zone.
	var field_border: Color = C_GREEN if side == "player" else C_RED
	field_border.a = 0.74
	var field := _panel(Color("#152322", 0.05), field_border, 1)
	field.name = "%s_field" % side
	field.custom_minimum_size.y = 153
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	var caption := UIFactory.label(
		"YOUR FORMATION" if side == "player" else "OPPOSING FORMATION",
		10,
		C_BLUE if side == "player" else C_RED,
		true
	)
	stack.add_child(caption)
	var row := HBoxContainer.new()
	row.name = "%s_board" % side
	row.add_theme_constant_override("separation", 10)
	for pos in range(3):
		var frame = LaneSlot.new()
		frame.name = "%s_slot_%d" % [side, pos]
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.configure(side, pos)
		row.add_child(frame)
		frames[side].append(frame)
	stack.add_child(row)
	field.add_child(stack)
	return field


func _build_status_band() -> Control:
	var panel := _panel(Color("#111a2b"), Color("#263651"), 1)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	status_label = UIFactory.label("Battle joined.", 13, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(status_label)
	panel.add_child(row)
	return panel


func _build_info_row() -> Control:
	var panel := _panel(C_PANEL, C_BORDER, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	crystal_host = HBoxContainer.new()
	crystal_host.add_theme_constant_override("separation", 10)
	crystal_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(crystal_host)
	sacrifice_button = _button("SACRIFICE", C_PANEL_ALT)
	sacrifice_button.custom_minimum_size = Vector2(240, 44)
	sacrifice_button.pressed.connect(_toggle_sacrifice)
	row.add_child(sacrifice_button)
	end_turn_button = _button("END TURN  →", C_GOLD)
	end_turn_button.custom_minimum_size = Vector2(200, 44)
	end_turn_button.add_theme_color_override("font_color", Color("#1a1d24"))
	end_turn_button.pressed.connect(_end_turn)
	row.add_child(end_turn_button)
	panel.add_child(row)
	return panel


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


func _build_log_panel() -> Control:
	var panel := _panel(Color("#101b1b"), C_BORDER, 1)
	panel.add_theme_constant_override("margin_left", 8)
	panel.add_theme_constant_override("margin_right", 8)
	panel.add_theme_constant_override("margin_top", 7)
	panel.add_theme_constant_override("margin_bottom", 7)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 5)
	var heading := UIFactory.label("LOG", 10, C_GOLD, true)
	outer.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	log_box = VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 4)
	scroll.add_child(log_box)
	panel.add_child(outer)
	return panel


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

func _panel(background: Color, border: Color, border_width: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(background, border, 12, border_width, 0, 0)
	)
	panel.add_theme_constant_override("margin_left", 14)
	panel.add_theme_constant_override("margin_right", 14)
	panel.add_theme_constant_override("margin_top", 9)
	panel.add_theme_constant_override("margin_bottom", 9)
	return panel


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


func _show_error(code: String) -> void:
	Sfx.play(self, "error", -4.0)
	var popup := AcceptDialog.new()
	popup.theme = UIFactory.dark_theme()
	popup.title = "Action not available"
	var message := code.replace("_", " ").strip_edges()
	if not message.is_empty():
		message = message.left(1).to_upper() + message.substr(1) + "."
	popup.dialog_text = message
	add_child(popup)
	popup.popup_centered(Vector2i(420, 170))
	popup.confirmed.connect(popup.queue_free)
	popup.canceled.connect(popup.queue_free)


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
