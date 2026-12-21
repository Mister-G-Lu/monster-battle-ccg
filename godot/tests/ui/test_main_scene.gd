extends GutTest

## Main battle scene flow: content-error handling, shortcuts, drag guards,
## campaign finish telemetry and result routing.

const Main = preload("res://scripts/main.gd")
const CampaignFixture = preload("res://tests/support/campaign_support.gd")
const Fixture = preload("res://tests/support/support.gd")
const UiFixture = preload("res://tests/support/ui_support.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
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
