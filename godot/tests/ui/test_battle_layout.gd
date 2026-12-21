extends GutTest

## Layout checks that need no running scene: hand fan fit, hover clearance
## below the player row, and the campaign route map's enter button.

const Main = preload("res://scripts/main.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")
const RouteMap = preload("res://scripts/ui/campaign/route_map.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")


func test_hand_stays_on_screen_and_hover_clears_player_units() -> void:
	var host_size := Vector2(1600.0 * Layout.HAND_SPAN.x, 900.0 * Layout.HAND_SPAN.y)
	var host_top := 900.0 * Layout.HAND_ANCHOR.y
	for count in [1, 2, 3, 4]:
		var layout: Array = Layout.hand_layout(host_size, count)
		assert_eq(layout.size(), count)
		for spec in layout:
			var pos: Vector2 = spec.position
			var size: Vector2 = spec.size
			var rotation: float = spec.rotation
			assert_gte(pos.x, 0.0, "card starts inside the host")
			assert_lte(pos.x + size.x, host_size.x + 0.01, "card ends inside the host")
			assert_gte(pos.y, 0.0)
			# Fanned bottom corners stay above the 900px viewport edge.
			var bottom: float = host_top + pos.y + size.y + absf(sin(rotation)) * size.x * 0.5
			assert_lte(bottom, 900.0)
			# Hovered card top stays below the player units, which end at y ~ 539.
			var hover_top: float = host_top + pos.y - Layout.HOVER_LIFT - (Layout.HOVER_SCALE - 1.0) * (spec.pivot as Vector2).y
			assert_gt(hover_top, 539.0, "hover card must not cover player units")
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
