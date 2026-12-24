extends GutTest

## Main battle scene flow: content-error handling, shortcuts, drag guards,
## campaign finish telemetry and result routing.

const Main = preload("res://scripts/main.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleResultOverlay = preload("res://scripts/ui/battle/battle_result_overlay.gd")
const CampaignFixture = preload("res://tests/support/campaign_support.gd")
const Fixture = preload("res://tests/support/support.gd")
const UiFixture = preload("res://tests/support/ui_support.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")
const RunLog = preload("res://scripts/core/campaign_run_log.gd")
const TEST_SAVE := "user://main_scene_test.json"
const TEST_LOG := "user://main_scene_test_log.json"

var _saved_campaign: Dictionary = {}


class LeaveStub extends Main:
	var left_to: Array = []

	func _leave_battle(scene_path: String) -> void:
		left_to.append(scene_path)


func before_each() -> void:
	_saved_campaign = CampaignFixture.begin_case(TEST_SAVE, TEST_LOG)


func after_each() -> void:
	CampaignFixture.end_case(_saved_campaign, TEST_SAVE, TEST_LOG)


func _key_event(keycode: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func _free_main(main: Node) -> void:
	if main.presenter != null and is_instance_valid(main.presenter):
		main.presenter.free()
	main.free()


func _prepare_hydra_run(hp: int) -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.run["phase"] = "complete"
	CampaignSession.run["profile_recorded"] = true
	CampaignSession.run["hydra_attempted"] = false
	CampaignSession.profile["clears"] = 1
	CampaignSession.profile["hydra_hp"] = hp
	CampaignSession.profile["hydra_clears"] = 0


func _overlay_texts(overlay: Node) -> Array:
	var texts: Array = []
	for raw_label in overlay.find_children("*", "Label", true, false):
		if raw_label is Label:
			texts.append((raw_label as Label).text)
	return texts


func test_apply_loaded_content_shows_error_screen_for_errors_and_validation() -> void:
	CampaignSession.battle_active = false
	var load_failed := Main.new()
	assert_false(load_failed._apply_loaded_content({"ok": false, "error": "cards missing"}))
	assert_eq(load_failed.load_error, "cards missing")
	assert_eq(load_failed.get_child_count(), 1)
	assert_eq(load_failed.get_child(0).name, "ErrorScreen")
	_free_main(load_failed)

	var invalid := Main.new()
	assert_false(invalid._apply_loaded_content({"ok": true, "cards": {}, "setup": {}}))
	assert_true(invalid.load_error.begins_with("Content validation failed"))
	assert_eq(invalid.get_child(0).name, "ErrorScreen")
	_free_main(invalid)


func test_campaign_battle_finish_passes_real_rounds_to_session() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.battle_active = true
	CampaignSession.run["node"] = 0
	var main := Main.new()
	seed(12345)
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(main.campaign_battle)
	var enemy_caption := ""
	for raw_label in main.find_children("*", "Label", true, false):
		var label_text := str(raw_label.text)
		if label_text in ["FOREST TRAIL", "THICKET PROWLERS"]:
			enemy_caption = label_text
	assert_eq(enemy_caption, "FOREST TRAIL", "battle caption shows the encounter title, not the deck name")
	UiFixture.pause_battle_playback(main)
	main.engine.round = 7
	main.engine.is_over = true
	main.engine.win_user_id = main.engine.own.user_id
	main._playback_finished()
	await get_tree().process_frame
	assert_true(main.result_shown)
	assert_eq(str(CampaignSession.run.get("phase", "")), "draft")
	var entries: Array = CampaignSession.run_log.get("entries", [])
	assert_gt(entries.size(), 0)
	var last: Dictionary = entries[entries.size() - 1]
	assert_eq(str(last.get("event", "")), "battle")
	assert_eq(str(last.get("node_id", "")), "w1")
	assert_true(bool(last.get("won", false)))
	assert_eq(int(last.get("rounds", -1)), 7)
	assert_eq(main._result_title, str(main.setup.get("title", "")))
	remove_child(main)
	_free_main(main)


# dup-ok: UI trace test repeats standard campaign setup and readable assertions
func test_campaign_timeout_loss_retries_the_encounter_in_place() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.battle_active = true
	CampaignSession.run["node"] = 0
	var main := Main.new()
	seed(12345)
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(main.campaign_battle)
	var battle_id := str(main.setup.get("battle_id", ""))
	var node_id := str(CampaignSession.current_node().get("id", ""))
	var battle_seed := CampaignSession.battle_seed(CampaignSession.run_seed(), CampaignSession.node_index())
	var enemy_roster: Array = main.setup.get("enemy_deck", {}).get("monsters", []).duplicate()
	var enemy_hand_ids: Array = []
	for card in main.engine.enemy.hand_card:
		if card is Dictionary:
			enemy_hand_ids.append(str(card.get("id", "")))
	UiFixture.pause_battle_playback(main)
	main.presenter.speed = 0.02
	# Leave one player monster against a larger enemy force, then end round 50.
	main.engine.round = 50
	main.engine.own.monster_card = []
	main.engine.own.hand_card = [null, null, null, null]
	for pos in range(3):
		main.engine.own.battle_slot[pos] = null
	var survivor_id := str(main.setup.get("player_deck", {}).get("monsters", [])[0])
	var survivor: Dictionary = main.engine._make_card_instance(
		main.engine.cards[survivor_id], "timeout_survivor", main.engine.own.user_id
	)
	main.engine.own.set_hand_card(0, survivor)
	assert_gt(main.engine.enemy.get_monster_total(), main.engine.own.get_monster_total())
	assert_eq(main.engine.handle_attack(), "")
	assert_true(main.engine.is_over)
	assert_eq(main.engine.end_reason, BattleEngine.END_TIMEOUT)
	assert_eq(main.engine.win_user_id, "enemy")
	main.presenter.enqueue(main.engine.take_commands())
	var guard := 0
	while not main.result_shown and guard < 600:
		await get_tree().process_frame
		guard += 1
	assert_true(main.result_shown, "timeout result overlay appears after playback")
	assert_eq(str(CampaignSession.phase()), "failed")
	var overlay := main._result_overlay as BattleResultOverlay
	assert_not_null(overlay)
	var shows_time_limit := false
	var shows_heading := false
	for node in main.find_children("*", "Label", true, false):
		if node is Label and (node as Label).text.contains("Time limit reached"):
			shows_time_limit = true
		if node is Label and (node as Label).text == "TIME LIMIT REACHED":
			shows_heading = true
	assert_true(shows_time_limit, "result overlay shows the timeout reason")
	assert_true(shows_heading, "result overlay heading names the time limit")
	if overlay != null:
		assert_eq(overlay.primary_button.text, "Retry encounter")
		overlay.primary_button.pressed.emit()
		await get_tree().process_frame
		assert_false(main.result_shown, "retry resets the result state")
		assert_false(main.engine.is_over)
		assert_eq(main.engine.round, 1)
		assert_eq(main.engine.end_reason, "")
		assert_eq(str(CampaignSession.phase()), "route")
		assert_eq(str(CampaignSession.current_node().get("id", "")), node_id)
		assert_eq(int(CampaignSession.run.get("node", -1)), 0)
		assert_eq(str(main.setup.get("battle_id", "")), battle_id)
		assert_eq(CampaignSession.battle_seed(CampaignSession.run_seed(), CampaignSession.node_index()), battle_seed)
		assert_eq(main.setup.get("enemy_deck", {}).get("monsters", []), enemy_roster)
		var retry_hand_ids: Array = []
		for card in main.engine.enemy.hand_card:
			if card is Dictionary:
				retry_hand_ids.append(str(card.get("id", "")))
		assert_eq(retry_hand_ids, enemy_hand_ids, "retry repeats the enemy opening hand and seed")
		assert_true(CampaignSession.battle_active)
	UiFixture.pause_battle_playback(main)
	remove_child(main)
	_free_main(main)


# dup-ok: UI trace test repeats standard campaign setup and readable assertions
func test_campaign_ui_battle_actions_are_logged_for_last_run() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_primary_faction("war")
	CampaignSession.choose_secondary_faction("fortune")
	CampaignSession.battle_active = true
	var main := Main.new()
	seed(12345)
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(main.campaign_battle)
	UiFixture.pause_battle_playback(main)
	main.show_action_errors = false
	var hand_index := -1
	var slot_pos := -1
	for i in range(4):
		var targets: Dictionary = main.engine.get_place_slots(i)
		var own_slots: Array = targets.get("own", [])
		if not own_slots.is_empty():
			hand_index = i
			slot_pos = int(own_slots[0])
			break
	assert_true(hand_index >= 0, "opening hand has a playable card")
	main.interaction.on_hand_pressed(hand_index)
	main.interaction.on_slot_pressed("player", slot_pos)
	UiFixture.pause_battle_playback(main)
	main.interaction.end_turn()
	UiFixture.pause_battle_playback(main)
	main.engine.round = 5
	main.engine.is_over = true
	main.engine.win_user_id = main.engine.own.user_id
	main._playback_finished()
	await get_tree().process_frame
	var entries: Array = CampaignSession.run_log.get("entries", [])
	var events: Array = []
	var start_entry: Dictionary = {}
	var play_entry: Dictionary = {}
	var end_entry: Dictionary = {}
	for raw in entries:
		var entry: Dictionary = raw
		var event_name := str(entry.get("event", ""))
		events.append(event_name)
		if event_name == "battle_start":
			start_entry = entry
		elif event_name == "play":
			play_entry = entry
		elif event_name == "end_turn":
			end_entry = entry
	assert_has(events, "faction")
	assert_has(events, "battle_start")
	assert_has(events, "play")
	assert_has(events, "end_turn")
	assert_eq(str(events[events.size() - 1]), "battle")
	assert_eq(int(start_entry.get("player_crystals", -1)), 4)
	assert_eq(int(start_entry.get("enemy_crystals", -1)), 3)
	assert_gt(int(start_entry.get("enemy_monsters", 0)), 0)
	assert_eq(str(play_entry.get("target_side", "")), "player")
	assert_eq(int(play_entry.get("round", -1)), 1)
	assert_false(str(play_entry.get("card_name", "")).is_empty())
	assert_eq(int(end_entry.get("round", -1)), 1)
	var transcript := FileAccess.get_file_as_string(RunLog.text_path_for(TEST_LOG))
	assert_true(transcript.contains("FACTION | War + Fortune"))
	assert_true(transcript.contains("crystals 4v3"))
	assert_true(transcript.contains("PLAY |"))
	assert_true(transcript.contains("END TURN"))
	assert_true(transcript.contains("RESULT | WIN in 5 rounds"))
	remove_child(main)
	_free_main(main)


# dup-ok: focused UI trace test repeats standard campaign battle setup
func test_campaign_ui_logs_board_sacrifice_and_surrender() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	CampaignSession.battle_active = true
	var main := Main.new()
	seed(12345)
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	UiFixture.pause_battle_playback(main)
	main.show_action_errors = false
	var hand_index := -1
	var slot_pos := -1
	for i in range(4):
		var targets: Dictionary = main.engine.get_place_slots(i)
		var own_slots: Array = targets.get("own", [])
		if not own_slots.is_empty():
			hand_index = i
			slot_pos = int(own_slots[0])
			break
	assert_true(hand_index >= 0)
	main.interaction.on_hand_pressed(hand_index)
	main.interaction.on_slot_pressed("player", slot_pos)
	UiFixture.pause_battle_playback(main)
	main.interaction._submit_sacrifice(false, slot_pos)
	UiFixture.pause_battle_playback(main)
	main.interaction.surrender()
	UiFixture.pause_battle_playback(main)
	main._playback_finished()
	await get_tree().process_frame
	var entries: Array = CampaignSession.run_log.get("entries", [])
	var events: Array = []
	var sacrifice_entry: Dictionary = {}
	var surrender_entry: Dictionary = {}
	for raw in entries:
		var entry: Dictionary = raw
		var event_name := str(entry.get("event", ""))
		events.append(event_name)
		if event_name == "sacrifice":
			sacrifice_entry = entry
		elif event_name == "surrender":
			surrender_entry = entry
	assert_has(events, "sacrifice")
	assert_has(events, "surrender")
	assert_has(events, "battle")
	assert_eq(str(sacrifice_entry.get("from", "")), "board")
	assert_eq(int(sacrifice_entry.get("round", -1)), 1)
	assert_false(str(sacrifice_entry.get("card_name", "")).is_empty())
	assert_eq(int(surrender_entry.get("round", -1)), 1)
	var transcript := FileAccess.get_file_as_string(RunLog.text_path_for(TEST_LOG))
	assert_true(transcript.contains("SACRIFICE |"))
	assert_true(transcript.contains("board slot %d" % slot_pos))
	assert_true(transcript.contains("SURRENDER"))
	assert_true(transcript.contains("LOSS in 1 round"))
	remove_child(main)
	_free_main(main)


func test_started_battle_uses_new_normal_speed_baseline() -> void:
	var previous_rate := PlaybackSettings.load_rate()
	PlaybackSettings.save_rate(1.0)
	CampaignSession.battle_active = false
	var main = await UiFixture.open_training_battle(self)
	UiFixture.pause_battle_playback(main)
	var normal_speed: float = main.presenter.speed
	var playback_speed: float = main.presenter.playback.speed
	var board_speed: float = main.presenter.board_view.speed
	var hud_speed: float = main.presenter.hud.speed
	var effects_speed: float = main.presenter.effects.speed
	remove_child(main)
	_free_main(main)
	PlaybackSettings.save_rate(1.5)
	var fast = await UiFixture.open_training_battle(self)
	UiFixture.pause_battle_playback(fast)
	var fast_speed: float = fast.presenter.speed
	remove_child(fast)
	_free_main(fast)
	PlaybackSettings.save_rate(previous_rate)
	assert_almost_eq(normal_speed, 2.0, 0.0001, "a started 1.0× battle uses the old 0.5× duration base")
	assert_almost_eq(playback_speed, 2.0, 0.0001)
	assert_almost_eq(board_speed, 2.0, 0.0001)
	assert_almost_eq(hud_speed, 2.0, 0.0001)
	assert_almost_eq(effects_speed, 2.0, 0.0001)
	assert_almost_eq(fast_speed, PlaybackSettings.speed_for_rate(1.5), 0.0001, "a started 1.5× battle uses its saved faster rate")


func test_started_battle_uses_saved_monster_stats_size() -> void:
	var previous_scale := PlaybackSettings.load_stats_scale()
	PlaybackSettings.save_stats_scale(3)
	CampaignSession.battle_active = false
	var main = await UiFixture.open_framed_training_battle(self)
	var board = main.presenter.board_view
	assert_eq(board.stats_scale, 3, "saved 3× monster stats size loads with the battle")
	var card: Dictionary = main.engine._make_card_instance(main.cards["110011"], "scale_start", "player")
	var unit = board.spawn_unit("player", 0, card, 4, 0, null)
	assert_eq(unit.stats_scale, 3)
	assert_eq(unit._stats_label.get_theme_font_size("font_size"), 36)
	remove_child(main)
	_free_main(main)
	PlaybackSettings.save_stats_scale(previous_scale)


func test_saved_ui_scale_and_live_change_relayout_battle() -> void:
	var previous_scale := PlaybackSettings.load_ui_scale()
	var previous_factor := get_window().content_scale_factor
	PlaybackSettings.save_ui_scale(130)
	CampaignSession.battle_active = false
	seed(12345)
	var main := Main.new()
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(main)
	for _i in range(4):
		await get_tree().process_frame
	UiFixture.pause_battle_playback(main)
	assert_almost_eq(get_window().content_scale_factor, 1.3, 0.001, "saved 130% UI scale applies when the battle opens")
	var viewport: Vector2 = get_window().get_visible_rect().size
	assert_almost_eq(viewport.x, 1600.0 / 1.3, 1.0, "130% shrinks the logical viewport")
	assert_almost_eq(main.size.x, viewport.x, 1.5, "the battle root follows the scaled viewport")
	for index in range(main.hand_buttons.size()):
		var hand_card: Control = main.hand_buttons[index]
		assert_lte(hand_card.get_global_rect().end.y, viewport.y + 0.5, "hand card %d stays inside the scaled viewport" % index)
		assert_gte(hand_card.size.y, 208.0, "hand cards stay large at 130%")
	var expected: Array = Layout.hand_layout(main.hand_view.size, main.hand_buttons.size())
	assert_almost_eq(main.hand_buttons[0].size.x, float(expected[0].size.x), 0.5, "hand cards use the scaled layout size")
	# Changing the scale from the settings dialog re-lays out the open battle.
	main._open_settings()
	for _i in range(2):
		await get_tree().process_frame
	var dialog: AcceptDialog = null
	for child in main.get_children():
		if child is AcceptDialog:
			dialog = child
	assert_not_null(dialog, "battle settings dialog opens")
	if dialog != null:
		var ui_options := dialog.find_child("UiScaleOption", true, false) as OptionButton
		assert_not_null(ui_options, "settings dialog has a UI scale option")
		if ui_options != null:
			ui_options.select(1)
			ui_options.item_selected.emit(1)
			for _i in range(4):
				await get_tree().process_frame
			assert_eq(PlaybackSettings.load_ui_scale(), 110, "live UI scale choice saves")
			assert_almost_eq(get_window().content_scale_factor, 1.1, 0.001, "live UI scale applies to the window")
			var scaled_viewport: Vector2 = get_window().get_visible_rect().size
			assert_almost_eq(scaled_viewport.x, 1600.0 / 1.1, 1.0, "live UI scale resizes the logical viewport")
			assert_almost_eq(main.size.x, scaled_viewport.x, 1.5, "the battle root follows the live scale change")
			var scaled_layout: Array = Layout.hand_layout(main.hand_view.size, main.hand_buttons.size())
			assert_almost_eq(main.hand_buttons[0].custom_minimum_size.x, float(scaled_layout[0].size.x), 0.5, "live UI scale change relayouts the hand")
		dialog.hide()
	for _i in range(2):
		await get_tree().process_frame
	remove_child(main)
	_free_main(main)
	get_window().content_scale_factor = previous_factor
	PlaybackSettings.save_ui_scale(previous_scale)


func test_keyboard_shortcuts_and_guards() -> void:
	var main = await UiFixture.open_training_battle(self)
	UiFixture.pause_battle_playback(main)
	# Escape clears a pending selection and is a no-op without one.
	main.selected = 2
	main._unhandled_key_input(_key_event(KEY_ESCAPE))
	assert_eq(main.selected, -1)
	main._unhandled_key_input(_key_event(KEY_ESCAPE))
	assert_eq(main.selected, -1)
	# Echo keys and non-key events are ignored.
	var echo := _key_event(KEY_F)
	echo.echo = true
	var speed_before: float = main.presenter.speed
	main._unhandled_key_input(echo)
	main._unhandled_key_input(InputEventMouseButton.new())
	assert_eq(main.presenter.speed, speed_before)
	# F cycles and saves the playback rate.
	var saved_rate := PlaybackSettings.load_rate()
	main._unhandled_key_input(_key_event(KEY_F))
	assert_ne(main.presenter.speed, speed_before)
	PlaybackSettings.save_rate(saved_rate)
	# Escape also cancels armed sacrifice and restores its status.
	main.sacrifice_armed = true
	main._status_before_sacrifice = "Ready"
	main._unhandled_key_input(_key_event(KEY_ESCAPE))
	assert_false(main.sacrifice_armed)
	# N restarts a training battle.
	var old_engine = main.engine
	main._unhandled_key_input(_key_event(KEY_N))
	assert_ne(main.engine, old_engine)
	UiFixture.pause_battle_playback(main)
	# N does nothing in a campaign battle.
	main.campaign_battle = true
	var campaign_engine = main.engine
	main._unhandled_key_input(_key_event(KEY_N))
	assert_eq(main.engine, campaign_engine)
	# Space ends the turn when input is unlocked.
	var before_round: int = main.engine.round
	main._unhandled_key_input(_key_event(KEY_SPACE))
	assert_gt(main.engine.round, before_round)
	remove_child(main)
	_free_main(main)


func test_drag_end_clears_selection_only_when_unlocked() -> void:
	var main = await UiFixture.open_training_battle(self)
	UiFixture.pause_battle_playback(main)
	main.selected = 1
	main._notification(NOTIFICATION_DRAG_END)
	assert_eq(main.selected, -1, "a failed drag clears the selected card")
	# A locked battle keeps the selection while the result is resolving.
	main.engine.is_over = true
	main.selected = 1
	main._notification(NOTIFICATION_DRAG_END)
	assert_eq(main.selected, 1)
	# Armed sacrifice also keeps its selection state.
	main.engine.is_over = false
	main.sacrifice_armed = true
	main._notification(NOTIFICATION_DRAG_END)
	assert_eq(main.selected, 1)
	main.sacrifice_armed = false
	remove_child(main)
	_free_main(main)


func test_input_handlers_reject_bad_drops_and_route_valid_actions() -> void:
	var main = await UiFixture.open_training_battle(self)
	UiFixture.pause_battle_playback(main)
	main.show_action_errors = false
	main.selected = -1
	main._on_slot_pressed("enemy", 0)
	assert_eq(main.selected, -1)
	main._on_hand_pressed(0)
	assert_eq(main.selected, 0)
	main._on_hand_pressed(0)
	assert_eq(main.selected, -1)
	main._on_hand_drag(1)
	assert_eq(main.selected, 1)
	main._on_hand_dropped(0, "player", 0, "wrong_uid")
	assert_true(main.selected >= 0, "a mismatched drop keeps input unchanged")
	# Toggling sacrifice arms and then submits a hand sacrifice.
	main.selected = -1
	main._toggle_sacrifice()
	assert_true(main.sacrifice_armed)
	main._on_hand_pressed(0)
	assert_false(main.sacrifice_armed)
	remove_child(main)
	_free_main(main)


func test_leave_to_menu_clears_return_to_route_for_campaign_battles() -> void:
	var stub := LeaveStub.new()
	stub.campaign_battle = true
	CampaignSession.return_to_route = true
	stub._leave_to_menu()
	assert_false(CampaignSession.return_to_route)
	assert_eq(stub.left_to, ["res://scenes/menu.tscn"])
	_free_main(stub)


# dup-ok: Hydra result assertions repeat standard overlay checks
func test_hydra_battle_loads_persisted_hp_and_timeout_loss_keeps_damage() -> void:
	_prepare_hydra_run(73)
	assert_true(CampaignSession.begin_hydra_battle())
	var main := LeaveStub.new()
	seed(12345)
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	UiFixture.pause_battle_playback(main)
	assert_true(main.campaign_battle)
	assert_eq(str(main.setup.get("battle_id", "")), "hydra")
	assert_eq(str(main.setup.get("title", "")), "The Chromatic Hydra")
	assert_eq(main.setup.get("enemy_deck", {}).get("monsters", []), ["990001"])
	var boss = main.engine.enemy.get_battle_card(0)
	assert_not_null(boss)
	assert_eq(str(boss.monster.id), "990001")
	assert_eq(boss.cur_hp, 73, "battle starts at the profile HP")
	assert_eq(int(boss.monster.hp), 100)
	var start_entry: Dictionary = {}
	for raw in CampaignSession.run_log.get("entries", []):
		if raw is Dictionary and str(raw.get("event", "")) == "battle_start":
			start_entry = raw
	assert_eq(str(start_entry.get("node_id", "")), "hydra")
	assert_eq(str(start_entry.get("title", "")), "The Chromatic Hydra")
	assert_eq(str(start_entry.get("act", "")), "postgame")
	boss.cur_hp = 30
	main.engine.round = 50
	main.engine.is_over = true
	main.engine.win_user_id = "enemy"
	main.engine.end_reason = BattleEngine.END_TIMEOUT
	main._playback_finished()
	await get_tree().process_frame
	assert_true(main.result_shown)
	assert_eq(CampaignSession.phase(), "complete", "Hydra battle never advances the campaign node")
	assert_true(bool(CampaignSession.run.get("hydra_attempted", false)))
	assert_eq(CampaignSession.hydra_hp(), 30, "timeout loss keeps dealt damage")
	assert_false(CampaignSession.battle_active)
	assert_false(CampaignSession.hydra_battle_active)
	assert_true(CampaignSession.return_to_route)
	var overlay := main._result_overlay as BattleResultOverlay
	assert_not_null(overlay)
	if overlay != null:
		assert_eq(overlay.primary_button.text, "Return to Shadow Road")
		var texts := _overlay_texts(overlay)
		assert_true("TIME LIMIT REACHED" in texts)
		assert_true("The Hydra endures. Damage dealt is kept for your next run." in texts)
		assert_true("Hydra HP left" in texts)
		assert_true("30 / 100" in texts)
		assert_true("Damage dealt" in texts)
		assert_true("43" in texts)
		overlay.primary_button.pressed.emit()
	await get_tree().process_frame
	assert_eq(main.left_to, ["res://scenes/menu.tscn"], "Hydra timeout returns to the run end, never retries in place")
	assert_false(CampaignSession.battle_active)
	remove_child(main)
	_free_main(main)


# dup-ok: Hydra result assertions repeat standard overlay checks
func test_hydra_kill_result_slays_boss_and_records_clear() -> void:
	_prepare_hydra_run(40)
	assert_true(CampaignSession.begin_hydra_battle())
	var main := LeaveStub.new()
	seed(12345)
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	UiFixture.pause_battle_playback(main)
	var boss = main.engine.enemy.get_battle_card(0)
	assert_not_null(boss)
	assert_eq(boss.cur_hp, 40)
	if boss != null:
		var events: Array = []
		main.engine._damage_slot(boss, 40, events, null, "others")
		main.engine.check_game_over()
	assert_true(main.engine.is_over)
	assert_eq(main.engine.end_reason, BattleEngine.END_HYDRA_SLAIN)
	assert_eq(main.engine.win_user_id, main.engine.own.user_id)
	main._playback_finished()
	await get_tree().process_frame
	assert_true(main.result_shown)
	assert_eq(CampaignSession.hydra_hp(), 0)
	assert_eq(CampaignSession.hydra_clears(), 1)
	assert_true(bool(CampaignSession.run.get("hydra_attempted", false)))
	assert_eq(CampaignSession.phase(), "complete")
	var overlay := main._result_overlay as BattleResultOverlay
	assert_not_null(overlay)
	if overlay != null:
		assert_eq(overlay.primary_button.text, "Return to Shadow Road")
		var texts := _overlay_texts(overlay)
		assert_true("HYDRA SLAIN" in texts)
		assert_true("The Chromatic Hydra falls. Its heads are silent." in texts)
		assert_true("POST-GAME BOSS · THE CHROMATIC HYDRA" in texts)
		assert_true("0 / 100" in texts)
		assert_true("40" in texts)
		overlay.primary_button.pressed.emit()
	await get_tree().process_frame
	assert_eq(main.left_to, ["res://scenes/menu.tscn"])
	assert_false(CampaignSession.hydra_battle_active)
	remove_child(main)
	_free_main(main)


# dup-ok: Hydra result assertions repeat standard overlay checks
func test_hydra_unsaved_result_shows_dealt_damage_and_keeps_profile_hp() -> void:
	_prepare_hydra_run(70)
	assert_true(CampaignSession.begin_hydra_battle())
	var main := LeaveStub.new()
	seed(12345)
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	UiFixture.pause_battle_playback(main)
	var boss = main.engine.enemy.get_battle_card(0)
	assert_not_null(boss)
	if boss != null:
		boss.cur_hp = 25
	main.engine.round = 7
	main.engine.is_over = true
	main.engine.win_user_id = "enemy"
	main.engine.end_reason = "wipeout"
	CampaignSession.profile_path = "user://missing_shadow_road_dir/profile.json"
	CampaignSession.save_error = ""
	main._playback_finished()
	await get_tree().process_frame
	assert_true(main.result_shown)
	assert_eq(CampaignSession.hydra_hp(), 70, "unsaved damage leaves the profile HP")
	assert_false(bool(CampaignSession.run.get("hydra_attempted", false)))
	assert_true(CampaignSession.hydra_available(), "the failed attempt is not consumed")
	assert_ne(CampaignSession.save_error, "")
	var overlay := main._result_overlay as BattleResultOverlay
	assert_not_null(overlay)
	if overlay != null:
		var texts := _overlay_texts(overlay)
		assert_true("The Hydra endures. Its damage could not be saved." in texts)
		assert_true("70 / 100" in texts)
		assert_true("45" in texts)
		assert_true("Damage dealt" in texts)
	remove_child(main)
	_free_main(main)


func test_interaction_controller_owns_selection_state() -> void:
	var main := Main.new()
	assert_not_null(main.interaction)
	main.selected = 2
	assert_eq(main.interaction.selected, 2)
	main.interaction.selected = -1
	assert_eq(main.selected, -1)
	main.sacrifice_armed = true
	assert_true(main.interaction.sacrifice_armed)
	main._status_before_sacrifice = "Ready"
	assert_eq(main.interaction.status_before_sacrifice, "Ready")
	main.interaction.reset()
	assert_false(main.sacrifice_armed)
	_free_main(main)
