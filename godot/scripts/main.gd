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

const C_BG := Color("#0b1020")
const C_PANEL := Color("#151d30")
const C_PANEL_ALT := Color("#1c2840")
const C_BORDER := Color("#2b3a56")
const C_TEXT := Color("#edf3ff")
const C_MUTED := Color("#9aabc6")
const C_GOLD := Color("#f1c66d")
const C_BLUE := Color("#76bbff")
const C_RED := Color("#ff7a83")
const C_GREEN := Color("#64daa2")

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
var frames := {"player": [], "enemy": []}


func _ready() -> void:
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
	var content_errors: Array = BattleEngine.validate_content(cards, setup)
	if not content_errors.is_empty():
		load_error = "Content validation failed:\n" + "\n".join(content_errors)
		_build_error_screen()
		return
	_build_layout()
	add_child(presenter)
	_start_battle.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_N:
				_start_battle()
			KEY_F:
				_toggle_fast()
			KEY_ESCAPE:
				if selected >= 0 or sacrifice_armed:
					selected = -1
					sacrifice_armed = false
					_render_ui(true)


# ---------------------------------------------------------------- battle flow

func _start_battle() -> void:
	selected = -1
	sacrifice_armed = false
	var seed_value := int(randi() % 2147483647)
	engine = BattleEngine.new(cards, setup, seed_value)
	engine.start()
	presenter.setup(engine)
	title_label.text = str(setup.get("title", "Battle")).to_upper()
	subtitle_label.text = str(setup.get("subtitle", ""))
	status_label.text = "Battle joined — wipe out the enemy deck."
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
	_render_ui(false)
	presenter.enqueue(engine.take_commands())


func _try_move(hand_index: int, side: String, pos: int) -> void:
	var targets: Dictionary = engine.get_place_slots(hand_index)
	var legal: Array = targets.get(side, [])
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
	_render_ui(true)


func _toggle_fast() -> void:
	presenter.speed = 0.4 if presenter.speed > 0.5 else 1.0
	fast_button.text = "FAST  ×%.1f" % (1.0 / presenter.speed)
	fast_button.add_theme_color_override(
		"font_color", C_GOLD if presenter.speed < 1.0 else C_TEXT
	)


func _playback_finished() -> void:
	_render_ui(not engine.is_over)
	if engine.is_over:
		surrender_button.disabled = true
		end_turn_button.disabled = true
		sacrifice_button.disabled = true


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
	sacrifice_button.text = (
		"SACRIFICE — ARMED · CLICK A CARD" if sacrifice_armed else "SACRIFICE"
	)
	sacrifice_button.add_theme_color_override("font_color", C_GOLD if sacrifice_armed else C_TEXT)
	end_turn_button.disabled = locked
	surrender_button.disabled = locked or bool(engine.is_over)
	fast_button.disabled = false


# ------------------------------------------------------------------ layout

func _build_layout() -> void:
	var background := ColorRect.new()
	background.color = C_BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	column.add_child(_build_header())
	column.add_child(_build_forces("enemy"))
	column.add_child(_build_piles_row("enemy"))
	column.add_child(_build_board_row("enemy"))
	column.add_child(_build_status_band())
	column.add_child(_build_board_row("player"))
	column.add_child(_build_forces("player"))
	column.add_child(_build_info_row())
	column.add_child(_build_hand_row())
	column.add_child(_build_log_panel())

	# Overlay: unit cards and the turn banner float above the rows.
	var layer := Control.new()
	layer.name = "BoardLayer"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	presenter.board_layer = layer
	layer.add_child(_build_banner())

	# A second pass after layout so frame sizes are real before spawns.
	call_deferred("_finish_wiring")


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


func _build_piles_row(side: String) -> Control:
	var panel := _panel(Color("#101827"), Color("#263651"), 1)
	panel.name = "%s_piles" % side
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var caption := UIFactory.label(
		"ENEMY HAND (HIDDEN)" if side == "enemy" else "YOUR RESERVES", 11, C_MUTED, true
	)
	caption.custom_minimum_size = Vector2(170, 18)
	row.add_child(caption)
	var label := UIFactory.label("—", 12, C_TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	presenter.piles_label[side] = label
	panel.add_child(row)
	return panel


func _build_board_row(side: String) -> Control:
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
	return row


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
	var panel := _panel(C_PANEL, C_BORDER, 1)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	for index in range(4):
		var view = CardView.new()
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(view)
		hand_buttons.append(view)
	return panel


func _build_log_panel() -> Control:
	var panel := _panel(Color("#0d1422"), Color("#22304a"), 1)
	panel.clip_contents = true
	panel.custom_minimum_size = Vector2(0, 118)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	panel.add_child(stack)
	log_box = stack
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
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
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
	var popup := AcceptDialog.new()
	popup.title = "Action not available"
	popup.dialog_text = code.replace("_", " ").capitalize()
	add_child(popup)
	popup.popup_centered()
	popup.dialog_confirmed.connect(func(): popup.queue_free())
	popup.canceled.connect(func(): popup.queue_free())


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
