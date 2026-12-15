extends Control

const BattleRules = preload("res://scripts/core/battle_rules.gd")
const ContentLoader = preload("res://scripts/core/content_loader.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const LaneSlot = preload("res://scripts/ui/lane_slot.gd")
const CommanderBar = preload("res://scripts/ui/commander_bar.gd")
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
const LANE_NAMES := ["LEFT", "CENTER", "RIGHT"]

var rules = BattleRules.new()
var cards: Dictionary = {}
var setup: Dictionary = {}
var state: Dictionary = {}
var selected_hand_index := -1
var show_debug := false
var load_error := ""


func _ready() -> void:
	var loaded: Dictionary = ContentLoader.load_game_content(
		"res://data/cards.json", "res://data/battle_setup.json"
	)
	if not loaded.ok:
		load_error = str(loaded.error)
		_build_error_screen()
		return
	cards = loaded.cards
	setup = loaded.setup
	var content_errors: Array[String] = rules.validate_content(cards, setup)
	if not content_errors.is_empty():
		load_error = "Content validation failed:\n" + "\n".join(content_errors)
		_build_error_screen()
		return
	_start_battle()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_N:
			_start_battle()
		elif event.keycode == KEY_F3:
			show_debug = not show_debug
			_render()


func _start_battle() -> void:
	selected_hand_index = -1
	var new_seed := int(Time.get_ticks_usec() % 2147483647)
	var result: Dictionary = rules.create_battle(cards, setup, new_seed)
	if not result.ok:
		load_error = str(result.error)
		_build_error_screen()
		return
	state = result.state
	_render()


func _render() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var background := ColorRect.new()
	background.color = C_BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 22)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	column.add_child(_header())
	column.add_child(_commander_panel("ENEMY COMMANDER", int(state.enemy_hp), false))
	column.add_child(_board_panel("ENEMY LANES", state.enemy_board, false))
	column.add_child(_battle_status())
	column.add_child(_board_panel("YOUR LANES", state.player_board, true))
	column.add_child(_commander_panel("YOUR COMMANDER", int(state.player_hp), true))
	column.add_child(_hand_panel())
	column.add_child(_action_row())
	column.add_child(_event_panel())
	if show_debug:
		column.add_child(_debug_panel())


func _header() -> Control:
	var panel := _panel(C_PANEL, C_BORDER, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UIFactory.label(str(state.get("title", "Lane Battle")), 24, C_GOLD, true)
	titles.add_child(title)
	titles.add_child(
		UIFactory.label(str(state.get("subtitle", "Three lanes. One rules core.")), 12, C_MUTED)
	)
	row.add_child(titles)
	var badge := _pill("TURN %02d  /  %02d" % [int(state.turn), int(state.max_turns)], C_BLUE)
	row.add_child(badge)
	var debug_button := _button("DEBUG  F3", C_PANEL_ALT)
	debug_button.custom_minimum_size = Vector2(108, 42)
	debug_button.pressed.connect(
		func():
			show_debug = not show_debug
			_render()
	)
	row.add_child(debug_button)
	var replay := _button("REPLAY", C_PANEL_ALT)
	replay.custom_minimum_size = Vector2(86, 42)
	replay.pressed.connect(_replay_battle)
	row.add_child(replay)
	var reset := _button("NEW  N", C_PANEL_ALT)
	reset.custom_minimum_size = Vector2(96, 42)
	reset.pressed.connect(_start_battle)
	row.add_child(reset)
	return panel


func _commander_panel(title: String, hp: int, own: bool) -> Control:
	var bar = CommanderBar.new()
	bar.configure(title, hp, int(state.max_hp), own)
	return bar


func _board_panel(title: String, board: Array, own: bool) -> Control:
	var panel := _panel(C_PANEL, C_BORDER, 1)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	stack.add_child(UIFactory.label(title, 11, C_MUTED, true))
	var lanes := HBoxContainer.new()
	lanes.add_theme_constant_override("separation", 10)
	for lane in range(3):
		lanes.add_child(_lane_view(board[lane], lane, own))
	stack.add_child(lanes)
	panel.add_child(stack)
	return panel


func _lane_view(unit, lane: int, own: bool) -> Control:
	var slot = LaneSlot.new()
	var can_deploy := own and not bool(state.player_played) and not bool(state.battle_over)
	var selected := selected_hand_index >= 0 and can_deploy
	slot.configure(unit, lane, own, selected, can_deploy)
	slot.deploy_requested.connect(_deploy_selected)
	slot.card_dropped.connect(_deploy_dragged)
	return slot


func _battle_status() -> Control:
	var panel := _panel(Color("#111a2b"), Color("#263651"), 1)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	var phase_text := "BATTLE COMPLETE" if bool(state.battle_over) else "YOUR DEPLOY PHASE"
	row.add_child(_pill(phase_text, C_GOLD if state.battle_over else C_BLUE))
	var description := "Drag a card to a lane, or click a card then an open lane. One play per turn."
	if bool(state.player_played):
		description = "Deployment set. End your turn to let the opponent act and resolve attacks."
	if bool(state.battle_over):
		description = _result_text()
	var info := UIFactory.label(description, 12, C_MUTED)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(info)
	panel.add_child(row)
	return panel


func _hand_panel() -> Control:
	var panel := _panel(C_PANEL, C_BORDER, 1)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	var header := HBoxContainer.new()
	header.add_child(UIFactory.label("YOUR HAND", 12, C_MUTED, true))
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(fill)
	header.add_child(
		UIFactory.label(
			"%d cards  ·  %d in deck" % [state.player_hand.size(), state.player_deck.size()],
			11,
			C_MUTED
		)
	)
	stack.add_child(header)
	if state.player_hand.is_empty():
		stack.add_child(
			UIFactory.label("No cards in hand. End the turn to continue the battle.", 13, C_MUTED)
		)
	else:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		for index in range(state.player_hand.size()):
			grid.add_child(_hand_card(state.player_hand[index], index))
		stack.add_child(grid)
	panel.add_child(stack)
	return panel


func _hand_card(card: Dictionary, index: int) -> Control:
	var view = CardView.new()
	view.configure(
		card,
		index,
		index == selected_hand_index,
		not bool(state.player_played) and not bool(state.battle_over)
	)
	view.card_selected.connect(_select_card)
	return view


func _action_row() -> Control:
	var panel := _panel(C_PANEL, C_BORDER, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var hint := UIFactory.label(
		"Seed %d  ·  Replayable from Debug State" % int(state.seed), 11, C_MUTED
	)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(hint)
	var end_turn := _button("END TURN  →", C_GOLD)
	end_turn.custom_minimum_size = Vector2(190, 48)
	end_turn.add_theme_color_override("font_color", Color("#1a1d24"))
	end_turn.disabled = bool(state.battle_over)
	end_turn.pressed.connect(_end_turn)
	row.add_child(end_turn)
	panel.add_child(row)
	return panel


func _event_panel() -> Control:
	var panel := _panel(C_PANEL, C_BORDER, 1)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	stack.add_child(UIFactory.label("BATTLE LOG", 11, C_MUTED, true))
	var log: Array = state.event_log
	var first := maxi(0, log.size() - 7)
	if log.is_empty():
		stack.add_child(UIFactory.label("Battle ready. Deploy a card to begin.", 12, C_MUTED))
	else:
		for index in range(first, log.size()):
			stack.add_child(
				UIFactory.label(
					"%02d  %s" % [index + 1, _format_event(log[index])],
					11,
					C_TEXT if index == log.size() - 1 else C_MUTED
				)
			)
	panel.add_child(stack)
	return panel


func _debug_panel() -> Control:
	var panel := _panel(Color("#0d1422"), Color("#4c6180"), 1)
	var stack := VBoxContainer.new()
	stack.add_child(UIFactory.label("DEBUG SNAPSHOT  ·  SEED + ACTIONS + STATE", 11, C_GOLD, true))
	var raw := UIFactory.label(JSON.stringify(state, "  "), 10, Color("#c4d2e8"))
	raw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(raw)
	panel.add_child(stack)
	return panel


func _replay_battle() -> void:
	var original_actions: Array = state.action_log.duplicate(true)
	var replay_result: Dictionary = rules.create_battle(cards, setup, int(state.seed))
	if not replay_result.ok:
		_show_error(str(replay_result.error))
		return
	var replay_state: Dictionary = replay_result.state
	for logged_action in original_actions:
		if str(logged_action.get("side", "")) != "player":
			continue
		var action: Dictionary = {"type": str(logged_action.type)}
		if action.type == "deploy":
			var hand_index := -1
			for index in range(replay_state.player_hand.size()):
				if str(replay_state.player_hand[index].uid) == str(logged_action.card_uid):
					hand_index = index
					break
			if hand_index < 0:
				_show_error("Replay stopped: card %s is not in hand" % str(logged_action.card_uid))
				return
			action["hand_index"] = hand_index
			action["lane"] = int(logged_action.lane)
		var step: Dictionary = rules.apply_player_action(replay_state, action)
		if not step.ok:
			_show_error("Replay stopped: %s" % str(step.error))
			return
		replay_state = step.state
	state = replay_state
	selected_hand_index = -1
	_render()


func _select_card(index: int) -> void:
	if bool(state.battle_over) or bool(state.player_played):
		return
	selected_hand_index = index if selected_hand_index != index else -1
	_render()


func _deploy_selected(lane: int) -> void:
	if selected_hand_index < 0:
		return
	_deploy_card(selected_hand_index, lane, "")


func _deploy_dragged(hand_index: int, lane: int, card_uid: String) -> void:
	_deploy_card(hand_index, lane, card_uid)


func _deploy_card(hand_index: int, lane: int, expected_uid: String) -> void:
	if hand_index < 0 or hand_index >= state.player_hand.size():
		_show_error("invalid hand index")
		return
	if not expected_uid.is_empty() and str(state.player_hand[hand_index].uid) != expected_uid:
		_show_error("card changed while dragging; try again")
		return
	var result: Dictionary = rules.apply_player_action(
		state, {"type": "deploy", "hand_index": hand_index, "lane": lane}
	)
	if not result.ok:
		_show_error(str(result.error))
		return
	state = result.state
	selected_hand_index = -1
	_render()


func _end_turn() -> void:
	var result: Dictionary = rules.apply_player_action(state, {"type": "end_turn"})
	if not result.ok:
		_show_error(str(result.error))
		return
	state = result.state
	selected_hand_index = -1
	_render()


func _show_error(code: String) -> void:
	var popup := AcceptDialog.new()
	popup.title = "Action not available"
	popup.dialog_text = code.replace("_", " ").capitalize()
	add_child(popup)
	popup.popup_centered()


func _build_error_screen() -> void:
	for child in get_children():
		child.queue_free()
	var background := ColorRect.new()
	background.color = C_BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var label := UIFactory.label("Could not start battle\n\n%s" % load_error, 18, C_RED, true)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.custom_minimum_size = Vector2(650, 180)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)


func _result_text() -> String:
	match str(state.winner):
		"player":
			return "VICTORY  ·  Your commander survives."
		"enemy":
			return "DEFEAT  ·  The opposing commander wins."
		_:
			return "DRAW  ·  Both commanders fell or ended level."


func _format_event(event: Dictionary) -> String:
	var line := ""
	match str(event.get("type", "")):
		"deployed":
			line = (
				"%s deployed %s (%s) to %s lane."
				% [
					str(event.side).capitalize(),
					str(event.name),
					str(event.style),
					LANE_NAMES[int(event.lane)]
				]
			)
		"attack":
			if event.target == "commander":
				line = (
					"%s %s attack: %d damage to %s commander."
					% [
						str(event.attacker),
						str(event.style),
						int(event.damage),
						"opposing" if event.side == "player" else "your"
					]
				)
			else:
				line = (
					"%s %s attack: %d damage in %s lane."
					% [
						str(event.attacker),
						str(event.style),
						int(event.damage),
						LANE_NAMES[int(event.lane)]
					]
				)
		"commander_damage":
			line = (
				"%s commander takes %d damage (%d HP left)."
				% [str(event.side).capitalize(), int(event.amount), int(event.health)]
			)
		"unit_damage":
			line = (
				"%s takes %d damage (%d HP left)."
				% [str(event.name), int(event.amount), int(event.health)]
			)
		"defeated":
			line = "%s is defeated in %s lane." % [str(event.name), LANE_NAMES[int(event.lane)]]
		"new_turn":
			line = "— Turn %d begins —" % int(event.turn)
		"battle_ended":
			line = "Battle ended: %s." % str(event.winner).to_upper()
		_:
			line = str(event.get("type", "event")).replace("_", " ").capitalize()
	return line


func _panel(background: Color, border: Color, border_width: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(background, border, 14, border_width, 0, 0)
	)
	panel.add_theme_constant_override("margin_left", 14)
	panel.add_theme_constant_override("margin_right", 14)
	panel.add_theme_constant_override("margin_top", 11)
	panel.add_theme_constant_override("margin_bottom", 11)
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


func _pill(text_value: String, color: Color) -> Control:
	var panel := _panel(Color("#101827"), color, 1)
	panel.add_theme_constant_override("margin_left", 8)
	panel.add_theme_constant_override("margin_right", 8)
	panel.add_theme_constant_override("margin_top", 3)
	panel.add_theme_constant_override("margin_bottom", 3)
	var label := UIFactory.label(text_value, 10, color, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	return panel
