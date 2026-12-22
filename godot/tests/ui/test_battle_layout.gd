extends GutTest

## Layout checks that need no running scene: hand fan fit, hover clearance
## below the player row, and the campaign route map's enter button.

const Main = preload("res://scripts/main.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")
const RouteMap = preload("res://scripts/ui/campaign/route_map.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const BattleLog = preload("res://scripts/ui/battle/battle_log.gd")
const BattleScreenLayout = preload("res://scripts/ui/battle/battle_screen_layout.gd")
const LaneSlot = preload("res://scripts/ui/battle/lane_slot.gd")


func test_hand_stays_on_screen_and_hover_preview_clears_enemy_row() -> void:
	assert_gte(Layout.HOVER_SCALE, 1.35, "hand hover shows a large preview")
	for factor: float in [1.0, 1.3]:
		var viewport: Vector2 = Vector2(1600.0, 900.0) / factor
		var host_size: Vector2 = viewport * Layout.HAND_SPAN
		var host_top: float = viewport.y * Layout.HAND_ANCHOR.y
		for count in [1, 2, 3, 4]:
			var layout: Array = Layout.hand_layout(host_size, count)
			assert_eq(layout.size(), count)
			for spec in layout:
				var pos: Vector2 = spec.position
				var size: Vector2 = spec.size
				var rotation: float = spec.rotation
				assert_gte(pos.x, 0.0, "card starts inside the host at %d%%" % roundi(factor * 100.0))
				assert_lte(pos.x + size.x, host_size.x + 0.01, "card ends inside the host at %d%%" % roundi(factor * 100.0))
				assert_gte(pos.y, 0.0)
				assert_gte(size.x, 208.0, "card keeps at least its compact width")
				# Fanned bottom corners stay above the viewport edge.
				var bottom: float = host_top + pos.y + size.y + absf(sin(rotation)) * size.x * 0.5
				assert_lte(bottom, viewport.y + 0.5)
				# The large preview grows upward over the hand but stops below the enemy row.
				var hover_top: float = host_top + pos.y - Layout.HOVER_LIFT - (Layout.HOVER_SCALE - 1.0) * (spec.pivot as Vector2).y
				assert_gt(hover_top, viewport.y * 0.38, "hover preview clears the enemy row at %d%%" % roundi(factor * 100.0))
			if count > 1:
				var step: float = layout[1].position.x - layout[0].position.x
				assert_gt(step, layout[0].size.x * 0.62, "cards keep most of their face visible")
				# Fan is symmetric around the middle.
				assert_almost_eq(layout[0].rotation, -layout[count - 1].rotation, 0.0001)


func test_crystal_gem_clears_end_turn_and_hand_fan() -> void:
	var viewport := Vector2(1600.0, 900.0)
	var gem_rect := Rect2(Layout.CRYSTAL_ANCHOR * viewport, Layout.CRYSTAL_SPAN * viewport)
	var end_rect := Rect2(Layout.END_TURN_ANCHOR * viewport, Layout.END_TURN_SPAN * viewport)
	assert_false(gem_rect.intersects(end_rect), "crystal gem sits above END TURN")
	assert_lte(gem_rect.end.y, end_rect.position.y)
	assert_lte(gem_rect.end.x, viewport.x)
	assert_gte(gem_rect.position.y, 0.64 * viewport.y, "gem clears the player row")
	var host_size := viewport * Layout.HAND_SPAN
	var host_origin := viewport * Layout.HAND_ANCHOR
	var layout: Array = Layout.hand_layout(host_size, 4)
	var rightmost := 0.0
	for spec in layout:
		var pos: Vector2 = spec.position
		var size: Vector2 = spec.size
		var pivot: Vector2 = spec.pivot
		# Hovered card scales around its pivot, so its right edge grows.
		var hover_right: float = pos.x + pivot.x + (size.x - pivot.x) * Layout.HOVER_SCALE
		rightmost = maxf(rightmost, hover_right)
	assert_lte(host_origin.x + rightmost, gem_rect.position.x, "gem clears the hovered hand fan")


func test_hand_layout_rejects_empty_input() -> void:
	assert_true(Layout.hand_layout(Vector2.ZERO, 4).is_empty())
	assert_true(Layout.hand_layout(Vector2(800, 300), 0).is_empty())
	assert_eq(Layout.hand_layout(Vector2(800, 300), 3).size(), 3)


func test_route_map_places_enter_button_on_active_node() -> void:
	var map = RouteMap.new()
	add_child(map)
	map.size = Vector2(900, 520)
	var nodes := [
		{"id": "n1", "name": "Forest Trail", "type": "skirmish"},
		{"id": "n2", "name": "Old Mill", "type": "elite"},
		{"id": "n3", "name": "Root Heart", "type": "boss", "final": true},
	]
	map.configure(nodes, "n2", ["n1"])
	var requested: Array = []
	map.enter_requested.connect(func(): requested.append(true))
	assert_not_null(map.enter_button)
	assert_eq(map.enter_button.size, Vector2(78, 78))
	var target: Vector2 = map._point(1)
	assert_almost_eq(map.enter_button.position, target - Vector2(39, 39), Vector2(0.01, 0.01))
	map.enter_button.pressed.emit()
	assert_eq(requested.size(), 1)
	# Nodes without an active id still configure and keep the button off-node.
	map.configure(nodes, "", [])
	map.enter_button.pressed.emit()
	assert_eq(requested.size(), 2)
	remove_child(map)
	map.free()


func test_battle_hud_uses_large_readable_text() -> void:
	var host := Control.new()
	host.size = Vector2(1600.0 / 1.3, 900.0 / 1.3)
	add_child(host)
	var log := BattleLog.new()
	var noop := func() -> void: pass
	var toggled: Array = []
	var built: Dictionary = BattleScreenLayout.build_battle_screen(
		host, {"title": "Forest Trail"}, true, log,
		noop, noop, noop, func() -> bool: return false,
		func() -> void: toggled.append(true)
	)
	await get_tree().process_frame
	for key in ["round_label", "enemy_info_label", "speed_label", "status_label"]:
		var label: Label = built[key]
		assert_gte(label.get_theme_font_size("font_size"), 15, "%s stays readable" % key)
	var captions: Array = []
	for child in host.get_children():
		if child is Label:
			captions.append((child as Label).text)
			if (child as Label).text in ["FOREST TRAIL", "YOUR CREATURES"]:
				assert_gte((child as Label).get_theme_font_size("font_size"), 16, "battle caption stays readable")
	assert_true(captions.has("FOREST TRAIL"), "enemy caption is built")
	assert_true(captions.has("YOUR CREATURES"), "player caption is built")
	var log_host: Control = built["log_host"]
	var log_button: Button = built["log_button"]
	assert_false(log_host.visible, "battle log starts hidden")
	assert_eq(log_button.text, "SHOW LOG")
	assert_eq(log_button.tooltip_text, "Show or hide the battle log")
	assert_eq(log_button.focus_mode, Control.FOCUS_NONE, "log button keeps Space for END TURN")
	log_button.pressed.emit()
	assert_eq(toggled.size(), 1, "log button calls the toggle handler")
	var log_font: Font = log_button.get_theme_font("font")
	var log_font_size: int = log_button.get_theme_font_size("font_size")
	assert_gte(log_font_size, 16, "log button text stays readable")
	var show_width := log_font.get_string_size("SHOW LOG", HORIZONTAL_ALIGNMENT_LEFT, -1, log_font_size).x
	var hide_width := log_font.get_string_size("HIDE LOG", HORIZONTAL_ALIGNMENT_LEFT, -1, log_font_size).x
	assert_lte(maxf(show_width, hide_width) + 20.0, log_button.size.x + 0.5, "both log button labels fit at 130% UI scale")
	var button_rect := log_button.get_global_rect()
	assert_lte(button_rect.end.x, host.get_global_rect().end.x + 0.5, "log button stays inside the screen")
	var speed_rect: Rect2 = (built["speed_label"] as Label).get_global_rect()
	assert_false(button_rect.intersects(speed_rect), "log button clears the speed badge")
	assert_lte(button_rect.end.y, log_host.get_global_rect().position.y + 0.5, "log button clears the log panel")
	log.line("probe log line")
	var log_label := log.log_box.get_child(0) as Label
	assert_gte(log_label.get_theme_font_size("font_size"), 13, "battle log text is readable")
	var status_label: Label = built["status_label"]
	var longest := "NO CREATURE ON THE FIELD — Triglodite Marauders was sacrificed from your deck."
	status_label.text = longest
	assert_false(status_label.clip_text, "long status notices are not clipped")
	var status_font: Font = status_label.get_theme_font("font")
	var status_width := status_font.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	assert_lte(status_width, status_label.size.x + 0.5, "longest status notice fits at 130% UI scale")
	var crystal = built["crystal_host"]
	crystal.set_value(3)
	assert_gte(crystal._caption_label.get_theme_font_size("font_size"), 16, "crystal caption stays readable")
	assert_gte(LaneSlot.ROLE_FONT_SIZE, 16, "lane role labels stay readable")
	remove_child(host)
	host.free()


func test_battle_log_host_clips_overflow_and_keeps_fixed_bounds() -> void:
	var log := BattleLog.new()
	var log_host := log.build_panel()
	assert_true(log_host.clip_contents, "log host clips overflow at large UI scales")
	assert_true(log.log_box.get_parent() is PanelContainer, "log box stays inside its framed panel")
	add_child(log_host)
	log_host.position = Vector2.ZERO
	log_host.size = Vector2(160, 400)
	for index in range(8):
		log.line("NO CREATURE ON THE FIELD — Triglodite Marauders was sacrificed from your deck. %d" % index)
	await get_tree().process_frame
	assert_eq(log.log_box.get_child_count(), 8)
	assert_lte(log_host.size.y, 400.5, "log host keeps its anchored height")
	assert_lte(log_host.get_rect().end.y, 400.5, "log host stays inside the screen bounds")
	remove_child(log_host)
	log_host.free()


func test_result_kicker_keeps_encounter_name_after_advance() -> void:
	var fallback := "WOLF DEN"
	assert_eq(Layout.result_kicker(false, "Forest Trail", fallback), "TRAINING BATTLE")
	assert_eq(Layout.result_kicker(true, "Forest Trail", fallback), "FOREST TRAIL")
	assert_eq(Layout.result_kicker(true, "", fallback), fallback)


func test_error_message_capitalizes_and_adds_one_period() -> void:
	assert_eq(Layout.error_message("battle_crystal_not_enough"), "Battle crystal not enough.")
	assert_eq(Layout.error_message("That is not a legal target for this card."), "That is not a legal target for this card.")
	assert_eq(Layout.error_message("battle_deploy_slot_full."), "Battle deploy slot full.")
	assert_eq(Layout.error_message("  "), "")


func test_speed_cycle_steps_through_rates_and_wraps() -> void:
	assert_almost_eq(Layout.next_playback_rate(0.5), 0.75, 0.0001)
	assert_almost_eq(Layout.next_playback_rate(1.0), 1.5, 0.0001)
	assert_almost_eq(Layout.next_playback_rate(2.5), 0.5, 0.0001)


func test_speed_change_updates_visible_battle_indicator() -> void:
	var main = Main.new()
	main._set_playback_rate(1.0)
	assert_almost_eq(main.presenter.speed, 2.0, 0.0001, "normal 1.0× uses the old 0.5× duration base")
	main.speed_label = Label.new()
	main.add_child(main.speed_label)
	main._set_playback_rate(1.5)
	assert_almost_eq(main.presenter.speed, PlaybackSettings.speed_for_rate(1.5), 0.0001)
	assert_true(main.speed_label.visible)
	assert_eq(main.speed_label.text, "SPEED  ×1.5")
	assert_eq(main.speed_label.get_theme_color("font_color"), Layout.C_GOLD)
	main._set_playback_rate(1.0)
	assert_eq(main.speed_label.text, "SPEED  ×1.0")
	assert_eq(main.speed_label.get_theme_color("font_color"), Layout.C_MUTED)
	main.presenter.free()
	main.free()


func test_toggle_fast_moves_to_next_rate_and_updates_badge() -> void:
	var main = Main.new()
	main.speed_label = Label.new()
	main.add_child(main.speed_label)
	main._set_playback_rate(1.0)
	var previous_rate := PlaybackSettings.load_rate()
	main._toggle_fast()
	assert_almost_eq(main.presenter.speed, PlaybackSettings.speed_for_rate(1.5), 0.0001)
	assert_eq(main.speed_label.text, "SPEED  ×1.5")
	PlaybackSettings.save_rate(previous_rate)
	main.presenter.free()
	main.free()


func test_action_error_popup_is_debug_only() -> void:
	var main = Main.new()
	assert_eq(main.show_action_errors, OS.is_debug_build())
	main.show_action_errors = false
	main._show_error("That is not a legal target for this card.")
	assert_eq(main.get_child_count(), 0, "release builds skip the error popup")
	main.presenter.free()
	main.free()
