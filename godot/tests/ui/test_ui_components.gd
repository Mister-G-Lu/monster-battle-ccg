extends GutTest

## Headless coverage for extracted battle widgets and small UI surfaces:
## hand view, result overlay, error screen, forces bar, route map, battle
## table, settings dialog, title backdrop and shared factory helpers.

const BattleErrorScreen = preload("res://scripts/ui/battle/battle_error_screen.gd")
const BattleHandView = preload("res://scripts/ui/battle/battle_hand_view.gd")
const BattleResultOverlay = preload("res://scripts/ui/battle/battle_result_overlay.gd")
const BattleTable = preload("res://scripts/ui/common/battle_table.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const ForcesBar = preload("res://scripts/ui/battle/forces_bar.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")
const Main = preload("res://scripts/main.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const RouteMap = preload("res://scripts/ui/campaign/route_map.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")
const TitleAction = preload("res://scripts/ui/campaign/title_action.gd")
const TitleBackdrop = preload("res://scripts/ui/campaign/title_backdrop.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const Fixture = preload("res://tests/support/support.gd")
const UiFixture = preload("res://tests/support/ui_support.gd")


class CampaignResultStub extends Main:
	var left_to: Array = []
	var rematched := 0


	func _leave_battle(scene_path: String) -> void:
		left_to.append(scene_path)


	func _rematch() -> void:
		rematched += 1


func _find_label(root: Node, needle: String) -> Label:
	for node in root.find_children("*", "Label", true, false):
		if node is Label and (node as Label).text.contains(needle):
			return node
	return null


func test_ui_factory_shared_widgets() -> void:
	var label := UIFactory.quiet_label("Quiet", 12, Layout.C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(label.text, "Quiet")
	assert_eq(label.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(label.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(label.get_theme_constant("shadow_offset_y"), 2)
	var button := UIFactory.action_button("Action", Layout.C_PANEL_ALT)
	assert_eq(button.text, "Action")
	assert_not_null(button.get_theme_stylebox("normal"))
	assert_not_null(button.get_theme_stylebox("hover"))
	assert_not_null(button.get_theme_stylebox("pressed"))
	assert_not_null(button.get_theme_stylebox("disabled"))
	label.free()
	button.free()
	assert_eq(UIFactory.faction_name({"kind_list": ["white"]}), "White")
	assert_eq(UIFactory.faction_color({"kind_list": ["white"]}), Color("#f2eee2"))


func test_card_view_configure_before_ready_shows_real_card_face() -> void:
	var loaded := Fixture.load_fixture()
	var card: Dictionary = {}
	for raw_id in loaded.cards:
		var candidate = loaded.cards[raw_id]
		if candidate is Dictionary and str(candidate.get("type", "")) == "monster":
			card = (candidate as Dictionary).duplicate(true)
			break
	assert_false(card.is_empty(), "fixture data has a monster card")
	if card.is_empty():
		return
	card["uid"] = "pre_ready_card"
	var view := CardView.new()
	view.configure(card, -1, false, true)
	add_child(view)
	await get_tree().process_frame
	assert_eq(view._title_label.text, str(card.get("name", "")).strip_edges(), "pre-ready configure shows the real card name")
	assert_ne(view._title_label.text, "Creature", "pre-ready configure replaces the generic placeholder")
	assert_eq(view._cost_label.text, str(int(card.get("cost", 0))), "pre-ready configure shows the real cost")
	assert_true(view._type_label.text.begins_with(UIFactory.card_type_name(str(card.get("type", ""))).to_upper()), "pre-ready configure shows the real card type")
	var empty_view := CardView.new()
	empty_view.configure({}, 0, false, true)
	add_child(empty_view)
	var dimmed_view := CardView.new()
	dimmed_view.configure(card, -1, false, true)
	dimmed_view.set_dimmed(true)
	add_child(dimmed_view)
	await get_tree().process_frame
	assert_eq(empty_view._title_label.text, "No card", "pre-ready empty card shows the empty face")
	assert_eq(empty_view._cost_label.text, "—", "pre-ready empty card clears the cost")
	assert_true(empty_view.disabled, "pre-ready empty card is disabled")
	assert_eq(dimmed_view._title_label.text, str(card.get("name", "")).strip_edges(), "pre-ready dimmed card shows the real name")
	assert_true(dimmed_view.dimmed, "pre-ready dimmed state is kept")
	assert_almost_eq(dimmed_view.modulate.v, 1.0, 0.001, "pre-ready dimmed card stays full opacity")
	var normal_paper := (view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	var dimmed_paper := (dimmed_view._surface.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	assert_ne(dimmed_paper, normal_paper, "dimmed cards change paper colour instead of fading text")
	remove_child(empty_view)
	empty_view.free()
	remove_child(dimmed_view)
	dimmed_view.free()
	remove_child(view)
	view.free()


func test_forces_bar_updates_meter_for_both_sides() -> void:
	var bar = ForcesBar.new()
	add_child(bar)
	bar.configure("YOUR FORCES", 5, 8, true)
	assert_eq(bar.get_child_count(), 1)
	var row := bar.get_child(0) as HBoxContainer
	var progress := row.get_child(1) as ProgressBar
	assert_almost_eq(progress.max_value, 8.0, 0.001)
	assert_almost_eq(progress.value, 5.0, 0.001)
	assert_eq((row.get_child(2) as Label).text, "5 / 8 LEFT")
	var player_fill := progress.get_theme_stylebox("fill") as StyleBoxFlat
	assert_eq(player_fill.bg_color, Color("#81c7bd"))
	bar.configure("ENEMY FORCES", 2, 0, false)
	assert_eq(bar.get_child_count(), 1)
	var low_row := bar.get_child(0) as HBoxContainer
	var low_progress := low_row.get_child(1) as ProgressBar
	assert_almost_eq(low_progress.max_value, 1.0, 0.001, "max clamps to at least 1")
	assert_eq((low_row.get_child(2) as Label).text, "2 / 0 LEFT")
	var low_fill := low_progress.get_theme_stylebox("fill") as StyleBoxFlat
	assert_eq(low_fill.bg_color, Color("#d8aa5c"), "three or fewer forces turns gold")
	await get_tree().process_frame
	remove_child(bar)
	bar.free()


func test_hand_view_lays_out_hovers_and_reports_inspect() -> void:
	var view = BattleHandView.new()
	add_child(view)
	view.size = Vector2(1200, 300)
	await get_tree().process_frame
	assert_eq(view.hand_buttons.size(), 4)
	assert_eq(view.rest_positions.size(), 4)
	assert_eq(view.rest_rotations.size(), 4)
	for index in range(4):
		var card: Control = view.hand_buttons[index]
		assert_gte(card.position.x, 0.0)
		assert_gt(card.size.x, 0.0)
		assert_eq(card.z_index, index)
	var inspected: Array = []
	view.detail_requested.connect(func(card): inspected.append(card))
	var sample := {"uid": "inspect_1", "name": "Inspect", "type": "monster"}
	(view.hand_buttons[0] as Control).inspect_requested.emit(sample)
	assert_eq(inspected.size(), 1)
	assert_eq(inspected[0], sample)
	# Locked input ignores hover changes.
	view.is_locked = func() -> bool: return true
	view._on_card_hover(0, true)
	assert_eq(view.hovered_card, -1)
	view.is_locked = Callable()
	var card0: Control = view.hand_buttons[0]
	var card1: Control = view.hand_buttons[1]
	view._on_card_hover(0, true)
	assert_eq(view.hovered_card, 0)
	assert_eq(card0.z_index, 40)
	await get_tree().create_timer(0.2).timeout
	assert_almost_eq(card0.position.x, view.rest_positions[0].x, 0.1)
	assert_almost_eq(card0.position.y, view.rest_positions[0].y - Layout.HOVER_LIFT, 0.1)
	# Moving to another card lowers the previous one immediately.
	view._on_card_hover(1, true)
	assert_eq(view.hovered_card, 1)
	assert_eq(card0.z_index, 0)
	assert_eq(card1.z_index, 40)
	view._on_card_hover(1, false)
	assert_eq(view.hovered_card, -1)
	view._on_card_hover(99, true)
	view.update_pose(-1)
	view.update_pose(99)
	# Pointer sync runs without errors in headless mode.
	view.sync_hover_with_pointer(false)
	view.sync_hover_with_pointer(true)
	view.hovered_card = 2
	view.reset_pose()
	assert_eq(view.hovered_card, -1)
	assert_eq(card0.scale, Vector2.ONE)
	# Dragging collapses the hover preview and lets the pointer reach drop slots.
	view._on_card_drag_started(0)
	assert_eq(card0.mouse_filter, Control.MOUSE_FILTER_IGNORE, "hand cards ignore the pointer during a drag")
	assert_eq(card1.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(card0.scale, Vector2.ONE, "drag start collapses the hover preview immediately")
	assert_eq(card0.position, view.rest_positions[0])
	view._on_card_hover(0, true)
	assert_eq(view.hovered_card, -1, "hand ignores hover while dragging")
	view.end_drag()
	assert_eq(card0.mouse_filter, Control.MOUSE_FILTER_STOP, "drag end restores card input")
	assert_eq(card1.mouse_filter, Control.MOUSE_FILTER_STOP)
	# Real pointer motion hovers the rest card, then snaps back on leaving its
	# unscaled footprint so the enlarged preview cannot swallow board clicks.
	var motion_in := InputEventMouseMotion.new()
	motion_in.position = view.get_global_transform_with_canvas() * (view.rest_positions[0] + card0.size * 0.5)
	view._input(motion_in)
	assert_eq(view.hovered_card, 0, "motion over the rest card starts the hover preview")
	await get_tree().create_timer(0.2).timeout
	var motion_out := InputEventMouseMotion.new()
	motion_out.position = view.get_global_transform_with_canvas() * Vector2(10, 10)
	view._input(motion_out)
	assert_eq(view.hovered_card, -1, "motion off the rest card clears hover")
	assert_eq(card0.scale, Vector2.ONE, "leaving the rest footprint collapses the preview at once")
	assert_almost_eq(card0.position.y, view.rest_positions[0].y, 0.1, "the card returns to its rest height")
	assert_eq(card0.z_index, 0)
	# Zero-size hosts are ignored by the layout pass.
	view.size = Vector2.ZERO
	view.layout_hand()
	remove_child(view)
	view.free()


func test_result_overlay_renders_training_and_campaign_variants() -> void:
	var cases := [
		{
			"won": true, "is_campaign": false, "kicker": "TRAINING BATTLE",
			"rounds": 6, "player_left": 4, "enemy_left": 0,
			"heading": "VICTORY", "line": "The enemy deck is wiped out.",
			"primary": "Rematch",
		},
		{
			"won": false, "is_campaign": true, "kicker": "WOLF DEN",
			"rounds": 3, "player_left": 0, "enemy_left": 5,
			"heading": "DEFEAT", "line": "Your forces were wiped out.",
			"primary": "Continue",
		},
		{
			"won": true, "is_campaign": true, "kicker": "FOREST TRAIL",
			"rounds": 8, "player_left": 2, "enemy_left": 0,
			"heading": "VICTORY", "line": "The enemy deck is wiped out.",
			"primary": "Continue campaign",
		},
		{
			"won": false, "is_campaign": false, "kicker": "TRAINING BATTLE",
			"rounds": 2, "player_left": 0, "enemy_left": 6,
			"heading": "DEFEAT", "line": "Your forces were wiped out.",
			"primary": "Rematch",
		},
		{
			"won": true, "is_campaign": true, "timeout": true, "kicker": "FOREST TRAIL",
			"rounds": 50, "player_left": 3, "enemy_left": 1,
			"heading": "TIME LIMIT REACHED",
			"line": "Time limit reached — you outnumbered the enemy and win.",
			"primary": "Continue campaign",
		},
		{
			"won": true, "is_campaign": false, "timeout": true, "kicker": "TRAINING BATTLE",
			"rounds": 50, "player_left": 2, "enemy_left": 2,
			"heading": "TIME LIMIT REACHED",
			"line": "Time limit reached — tied forces; you survived and win.",
			"primary": "Rematch",
		},
		{
			"won": false, "is_campaign": true, "timeout": true, "kicker": "FOREST TRAIL",
			"rounds": 50, "player_left": 1, "enemy_left": 3,
			"heading": "TIME LIMIT REACHED",
			"line": "Time limit reached — the enemy outnumbered you. Retry the encounter.",
			"primary": "Retry encounter",
		},
		{
			"won": false, "is_campaign": false, "timeout": true, "kicker": "TRAINING BATTLE",
			"rounds": 50, "player_left": 1, "enemy_left": 3,
			"heading": "TIME LIMIT REACHED",
			"line": "Time limit reached — the enemy outnumbered you. Retry the encounter.",
			"primary": "Retry encounter",
		},
	]
	for payload in cases:
		var overlay = BattleResultOverlay.new()
		add_child(overlay)
		await overlay.present(payload)
		assert_eq(overlay.name, "ResultOverlay")
		assert_not_null(overlay.primary_button)
		assert_not_null(overlay.menu_button)
		assert_eq(overlay.primary_button.text, str(payload.primary))
		assert_not_null(_find_label(overlay, str(payload.heading)))
		assert_not_null(_find_label(overlay, str(payload.line)))
		assert_not_null(_find_label(overlay, str(payload.kicker)))
		assert_not_null(_find_label(overlay, str(payload.rounds)))
		assert_gte(_find_label(overlay, str(payload.kicker)).get_theme_font_size("font_size"), 16)
		assert_gte(_find_label(overlay, str(payload.line)).get_theme_font_size("font_size"), 16)
		assert_gte(_find_label(overlay, str(payload.rounds)).get_theme_font_size("font_size"), 16)
		var events: Array = []
		overlay.primary_pressed.connect(func(): events.append("primary"))
		overlay.menu_pressed.connect(func(): events.append("menu"))
		overlay.primary_button.pressed.emit()
		overlay.menu_button.pressed.emit()
		assert_eq(events, ["primary", "menu"])
		remove_child(overlay)
		overlay.free()


# dup-ok: overlay tests share the label-presence assertion block
func test_result_overlay_renders_hydra_win_and_timeout() -> void:
	var cases := [
		{
			"won": true, "is_campaign": true, "hydra_fight": true, "kicker": "POST-GAME BOSS · THE CHROMATIC HYDRA",
			"rounds": 6, "player_left": 2, "enemy_left": 0, "hydra_hp": 0, "hydra_damage": 100,
			"heading": "HYDRA SLAIN", "line": "The Chromatic Hydra falls. Its heads are silent.",
			"primary": "Return to Shadow Road", "hp_text": "0 / 100", "damage_text": "100",
		},
		{
			"won": false, "is_campaign": true, "timeout": true, "hydra_fight": true,
			"kicker": "POST-GAME BOSS · THE CHROMATIC HYDRA", "rounds": 50, "player_left": 1, "enemy_left": 1,
			"hydra_hp": 42, "hydra_damage": 58, "hydra_saved": false,
			"heading": "TIME LIMIT REACHED", "line": "The Hydra endures. Its damage could not be saved.",
			"primary": "Return to Shadow Road", "hp_text": "42 / 100", "damage_text": "58",
		},
		{
			"won": false, "is_campaign": true, "hydra_fight": true,
			"kicker": "POST-GAME BOSS · THE CHROMATIC HYDRA", "rounds": 8, "player_left": 0, "enemy_left": 2,
			"hydra_hp": 17, "hydra_damage": 41,
			"heading": "DEFEAT", "line": "The Hydra endures. Damage dealt is kept for your next run.",
			"primary": "Return to Shadow Road", "hp_text": "17 / 100", "damage_text": "41",
		},
		{
			"won": true, "is_campaign": true, "hydra_fight": true, "hydra_saved": false,
			"kicker": "POST-GAME BOSS · THE CHROMATIC HYDRA", "rounds": 4, "player_left": 1, "enemy_left": 2,
			"hydra_hp": 40, "hydra_damage": 60,
			"heading": "VICTORY", "line": "The Chromatic Hydra falls, but its damage could not be saved.",
			"primary": "Return to Shadow Road", "hp_text": "40 / 100", "damage_text": "60",
		},
	]
	for payload in cases:
		var overlay = BattleResultOverlay.new()
		add_child(overlay)
		await overlay.present(payload)
		assert_eq(overlay.primary_button.text, "Return to Shadow Road")
		assert_eq(overlay.menu_button.text, "Main menu")
		assert_not_null(_find_label(overlay, str(payload.heading)))
		assert_not_null(_find_label(overlay, str(payload.line)))
		assert_not_null(_find_label(overlay, str(payload.kicker)))
		assert_not_null(_find_label(overlay, "Hydra HP left"))
		assert_not_null(_find_label(overlay, str(payload.hp_text)))
		assert_not_null(_find_label(overlay, "Damage dealt"))
		assert_not_null(_find_label(overlay, str(payload.damage_text)))
		assert_null(_find_label(overlay, "Your creatures left"))
		assert_null(_find_label(overlay, "Enemy creatures left"))
		assert_null(_find_label(overlay, "Retry encounter"))
		remove_child(overlay)
		overlay.free()


func test_error_screen_builds_readable_message() -> void:
	var screen := BattleErrorScreen.show_error("Content validation failed:\nBad card")
	assert_eq(screen.name, "ErrorScreen")
	assert_eq(screen.get_child_count(), 2)
	assert_not_null(_find_label(screen, "Could not start battle"))
	assert_not_null(_find_label(screen, "Bad card"))
	screen.free()


func test_route_map_draws_seals_trails_and_enter_prompt() -> void:
	var map = RouteMap.new()
	add_child(map)
	map.size = Vector2(960, 540)
	var route_nodes := [
		{"id": "n0", "name": "Forest Trail", "type": "skirmish"},
		{"id": "n1", "name": "Old Mill", "type": "elite"},
		{"id": "n2", "name": "Root Heart", "type": "boss", "final": true},
		{"id": "n3", "name": "Beyond", "type": "skirmish"},
	]
	map.configure(route_nodes, "n2", ["n0", "n1"])
	await get_tree().process_frame
	map._process(0.016)
	map.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(map._segment(Vector2.ZERO, Vector2(10, 0)).size(), 17)
	assert_not_null(map.enter_button)
	map.enter_button.mouse_entered.emit()
	map.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	map.enter_button.mouse_exited.emit()
	map.queue_redraw()
	await get_tree().process_frame
	var entered: Array = []
	map.enter_requested.connect(func(): entered.append(true))
	map.enter_button.pressed.emit()
	assert_eq(entered.size(), 1)
	# Resizing repositions the prompt; an empty map and narrow size are safe.
	map.size = Vector2(600, 400)
	await get_tree().process_frame
	map.configure([], "", [])
	map._process(0.016)
	map.size = Vector2(100, 100)
	map.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	remove_child(map)
	map.free()


func test_route_map_fits_long_names_into_narrow_columns() -> void:
	var names := ["Cave Mouth", "Fungal Depths", "Smugglers' Tunnel", "Fangmaster Vault", "The Drowned Throne"]
	var route_nodes: Array = []
	for i in range(names.size()):
		route_nodes.append({"id": "c%d" % (i + 1), "name": names[i], "type": "skirmish"})
	route_nodes[3]["type"] = "elite"
	route_nodes[4]["type"] = "boss"
	route_nodes[4]["final"] = true
	var map = RouteMap.new()
	add_child(map)
	map.size = Vector2(818, 255)
	map.configure(route_nodes, "c5", [])
	await get_tree().process_frame
	var font := ThemeDB.fallback_font
	assert_not_null(font)
	var width: float = map._label_width()
	assert_gt(width, 0.0)
	for raw_node in route_nodes:
		var label_text := str(raw_node.get("name", ""))
		var font_size: int = map._name_font_size(font, label_text, width)
		assert_gte(font_size, RouteMap.NAME_MIN_FONT_SIZE)
		var measured: float = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		assert_lte(measured, width, "%s should fit its route column" % label_text)
	map.queue_redraw()
	await get_tree().process_frame
	remove_child(map)
	map.free()


func test_battle_table_renders_animated_overlay() -> void:
	var table = BattleTable.new()
	add_child(table)
	assert_not_null(table._art, "table builds its illustrated backdrop")
	table.size = Vector2(800, 450)
	await get_tree().process_frame
	table._process(0.016)
	table._notification(Control.NOTIFICATION_RESIZED)
	table.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	table.size = Vector2.ZERO
	table._process(0.016)
	table.queue_redraw()
	await get_tree().process_frame
	remove_child(table)
	table.free()


func test_playback_settings_include_slow_and_fast_rates() -> void:
	assert_true(0.5 in PlaybackSettings.RATES)
	assert_true(1.0 in PlaybackSettings.RATES)
	assert_true(2.5 in PlaybackSettings.RATES)
	assert_almost_eq(PlaybackSettings.speed_for_rate(1.0), 2.0, 0.0001, "new 1.0× matches the old 0.5× pace")
	assert_almost_eq(PlaybackSettings.speed_for_rate(2.0), 1.0, 0.0001)
	assert_almost_eq(PlaybackSettings.rate_for_speed(2.0), 1.0, 0.0001)
	assert_almost_eq(PlaybackSettings.speed_for_rate(0.0), 2.0, 0.0001)
	assert_almost_eq(PlaybackSettings.rate_for_speed(0.0), 1.0, 0.0001)
	var dialog := PlaybackSettings.new()
	add_child(dialog)
	dialog.free()


func test_playback_settings_open_dialog_connects_rate_callback() -> void:
	var host := Node.new()
	add_child(host)
	# dup-ok: independent playback settings signal spies for this test
	var seen: Array = []
	var seen_scales: Array = []
	var seen_ui: Array = []
	var dialog = PlaybackSettings.open_dialog(
		host, func(rate: float): seen.append(rate), func(scale: int): seen_scales.append(scale),
		func(percent: int): seen_ui.append(percent)
	)
	assert_true(dialog is AcceptDialog)
	assert_eq(host.get_child_count(), 1)
	dialog.emit_signal("rate_changed", 0.5)
	assert_eq(seen.size(), 1)
	assert_almost_eq(float(seen[0]), 0.5, 0.0001)
	dialog.emit_signal("stats_scale_changed", 3)
	assert_eq(seen_scales.size(), 1)
	assert_eq(int(seen_scales[0]), 3)
	dialog.emit_signal("ui_scale_changed", 120)
	assert_eq(seen_ui, [120])
	remove_child(host)
	host.free()


func test_playback_settings_persist_and_dialog_controls() -> void:
	var config_path := PlaybackSettings.CONFIG_PATH
	var had_file := FileAccess.file_exists(config_path)
	var backup := FileAccess.get_file_as_string(config_path) if had_file else ""
	var previous_rate := PlaybackSettings.load_rate()
	var previous_stats_scale := PlaybackSettings.load_stats_scale()
	var previous_ui_scale := PlaybackSettings.load_ui_scale()
	var previous_factor := get_window().content_scale_factor
	var previous_sound := Sfx.is_enabled()
	assert_eq(PlaybackSettings.save_rate(9.9), ERR_INVALID_PARAMETER)
	assert_eq(PlaybackSettings.save_stats_scale(4), ERR_INVALID_PARAMETER)
	assert_eq(PlaybackSettings.save_ui_scale(140), ERR_INVALID_PARAMETER)
	assert_true(1 in PlaybackSettings.STATS_SCALES)
	assert_true(2 in PlaybackSettings.STATS_SCALES)
	assert_true(3 in PlaybackSettings.STATS_SCALES)
	assert_true(100 in PlaybackSettings.UI_SCALES)
	assert_true(130 in PlaybackSettings.UI_SCALES)
	assert_eq(PlaybackSettings.MAX_STATS_SCALE, 3)
	var bad := ConfigFile.new()
	bad.set_value("playback", "rate", 9.9)
	bad.set_value("display", "monster_stats_scale", 9)
	bad.set_value("display", "ui_scale", 9)
	assert_eq(bad.save(config_path), OK)
	assert_almost_eq(PlaybackSettings.load_rate(), 1.0, 0.001)
	assert_eq(PlaybackSettings.load_stats_scale(), 1)
	assert_eq(PlaybackSettings.load_ui_scale(), 100)
	# dup-ok: independent playback settings signal spies for this test
	var seen: Array = []
	var seen_scales: Array = []
	var seen_ui: Array = []
	var dialog = PlaybackSettings.open_dialog(
		self, func(rate): seen.append(rate), func(scale): seen_scales.append(scale),
		func(percent): seen_ui.append(percent)
	)
	await get_tree().process_frame
	assert_eq(dialog.title, "Settings")
	var options: OptionButton = dialog.find_child("RateOption", true, false) as OptionButton
	var stats_options: OptionButton = dialog.find_child("StatsScaleOption", true, false) as OptionButton
	var ui_options: OptionButton = dialog.find_child("UiScaleOption", true, false) as OptionButton
	var toggle: CheckButton = dialog.find_child("SoundToggle", true, false) as CheckButton
	assert_not_null(options)
	assert_not_null(stats_options)
	assert_not_null(ui_options)
	assert_not_null(toggle)
	if options != null:
		options.select(3)
		options.item_selected.emit(3)
		await get_tree().process_frame
		assert_eq(seen.size(), 1)
		assert_almost_eq(float(seen[0]), 1.5, 0.001)
		assert_almost_eq(PlaybackSettings.load_rate(), 1.5, 0.001)
	if stats_options != null:
		assert_eq(stats_options.item_count, 3, "stats size lists 1×, 2× and 3×")
		stats_options.select(2)
		stats_options.item_selected.emit(2)
		await get_tree().process_frame
		assert_eq(seen_scales.size(), 1)
		assert_eq(int(seen_scales[0]), 3)
		assert_eq(PlaybackSettings.load_stats_scale(), 3)
	if ui_options != null:
		assert_eq(ui_options.item_count, 4, "UI scale lists 100%, 110%, 120% and 130%")
		ui_options.select(3)
		ui_options.item_selected.emit(3)
		await get_tree().process_frame
		assert_eq(seen_ui, [130])
		assert_eq(PlaybackSettings.load_ui_scale(), 130)
		assert_almost_eq(get_window().content_scale_factor, 1.3, 0.001, "UI scale applies immediately")
		assert_lte(dialog.size.x, int(get_window().get_visible_rect().size.x) - 32, "settings dialog stays inside the scaled viewport")
		assert_lte(dialog.size.y, int(get_window().get_visible_rect().size.y) - 32, "settings dialog stays inside the scaled viewport")
	if toggle != null:
		toggle.toggled.emit(false)
		assert_false(Sfx.is_enabled())
		toggle.toggled.emit(true)
		assert_true(Sfx.is_enabled())
	# Close the dialog; its canceled handler frees it.
	dialog.canceled.emit()
	await get_tree().process_frame
	assert_false(is_instance_valid(dialog))
	get_window().content_scale_factor = previous_factor
	PlaybackSettings.save_rate(previous_rate)
	PlaybackSettings.save_stats_scale(previous_stats_scale)
	PlaybackSettings.save_ui_scale(previous_ui_scale)
	Sfx.set_enabled(previous_sound)
	Sfx._config_loaded = false
	if had_file:
		var file := FileAccess.open(config_path, FileAccess.WRITE)
		file.store_string(backup)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(config_path))
	PlaybackSettings.load_rate()
	Sfx._config_loaded = false
	Sfx.is_enabled()


func test_disabled_button_styles_keep_text_contrast() -> void:
	var theme := UIFactory.dark_theme()
	var theme_ink: Color = theme.get_color("font_disabled_color", "Button")
	var theme_fill: Color = (theme.get_stylebox("disabled", "Button") as StyleBoxFlat).bg_color
	assert_gte(UiFixture.contrast_ratio(theme_ink, theme_fill), 4.5, "disabled theme button text keeps readable contrast")
	var button := UIFactory.action_button("Disabled", Color("#34352d"))
	button.disabled = true
	assert_gte(button.get_theme_font_size("font_size"), 16, "action button text stays at least 16px")
	var button_ink: Color = button.get_theme_color("font_disabled_color")
	var button_fill: Color = (button.get_theme_stylebox("disabled") as StyleBoxFlat).bg_color
	assert_gte(UiFixture.contrast_ratio(button_ink, button_fill), 4.5, "disabled action button text keeps readable contrast")
	button.free()
	assert_gte(UiFixture.contrast_ratio(TitleAction.DISABLED_INK, TitleAction.DISABLED_BASE), 4.5, "disabled title action text keeps readable contrast")


func test_title_backdrop_process_and_draw() -> void:
	var backdrop = TitleBackdrop.new()
	add_child(backdrop)
	backdrop.size = Vector2(800, 450)
	await get_tree().process_frame
	assert_eq(backdrop.motes.size(), 64)
	backdrop._process(0.016)
	backdrop.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	backdrop.size = Vector2.ZERO
	backdrop._process(0.016)
	backdrop.queue_redraw()
	await get_tree().process_frame
	remove_child(backdrop)
	backdrop.free()


func test_main_error_screen_builds() -> void:
	var main = Main.new()
	main.load_error = "Content validation failed:\nBad card"
	main._build_error_screen()
	assert_eq(main.get_child_count(), 1)
	assert_eq(main.get_child(0).name, "ErrorScreen")
	main.presenter.free()
	main.free()


func test_main_error_screen_ignores_battle_shortcuts() -> void:
	var main = Main.new()
	main.load_error = "Content validation failed:\nBad card"
	main._build_error_screen()
	for keycode in [KEY_N, KEY_F, KEY_SPACE, KEY_ESCAPE]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = true
		main._unhandled_key_input(event)
	assert_eq(main.get_child_count(), 1, "error screen stays in place")
	main.presenter.free()
	main.free()


func test_main_result_primary_routes_campaign_and_training() -> void:
	var stub = CampaignResultStub.new()
	stub.campaign_battle = true
	stub._on_result_primary()
	assert_eq(stub.left_to, ["res://scenes/menu.tscn"])
	stub.campaign_battle = false
	stub._on_result_primary()
	assert_eq(stub.rematched, 1)
	stub.presenter.free()
	stub.free()


func test_main_training_result_overlay() -> void:
	var main = await UiFixture.open_training_battle(self)
	UiFixture.pause_battle_playback(main)
	# Effects are a public collaborator; ensure a null projectile is safe.
	await main.presenter.effects.projectile(null, null, Color.WHITE)
	# Action cleanup lowers hovered hand cards; pose and hover helpers work.
	main._update_hand_card_pose(0)
	main.hand_view.hovered_card = 1
	main._after_action()
	assert_eq(main.hand_view.hovered_card, -1)
	main.engine.is_over = true
	main.engine.win_user_id = main.engine.enemy.user_id
	main._playback_finished()
	await get_tree().process_frame
	assert_true(main.result_shown)
	assert_not_null(main._result_overlay)
	if main._result_overlay != null:
		assert_eq(main._result_overlay.name, "ResultOverlay")
		var overlay := main._result_overlay as BattleResultOverlay
		assert_not_null(overlay)
		if overlay != null:
			assert_eq(overlay.primary_button.text, "Rematch")
			assert_not_null(_find_label(overlay, "DEFEAT"))
			assert_not_null(_find_label(overlay, "TRAINING BATTLE"))
			main.presenter.speed = 1000.0
			overlay.primary_button.pressed.emit()
			await get_tree().process_frame
			assert_false(main.result_shown, "rematch resets the result state")
			assert_null(main._result_overlay)
			assert_false(main.engine.is_over)
			var guard := 0
			while main.presenter.busy and guard < 80:
				await get_tree().process_frame
				guard += 1
	remove_child(main)
	main.free()
