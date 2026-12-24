extends GutTest

## Real viewport input smoke tests for basic UI controls. These drive mouse
## clicks, right-clicks, and keys through the scene tree instead of calling
## handlers directly, so Godot wiring and freed-control errors surface early.

const Main = preload("res://scripts/main.gd")
const CampaignMenu = preload("res://scripts/ui/campaign/campaign_menu.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const CardDetailPopup = preload("res://scripts/ui/cards/card_detail_popup.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const CampaignFixture = preload("res://tests/support/campaign_support.gd")
const UiFixture = preload("res://tests/support/ui_support.gd")
const Model = preload("res://scripts/core/battle_model.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")

const TEST_SAVE := "user://ui_input_smoke_test.json"
const TEST_LOG := "user://ui_input_smoke_test_log.json"


class BattleStub extends Main:
	var left_to: Array = []

	func _leave_battle(scene_path: String) -> void:
		left_to.append(scene_path)


class MenuStub extends CampaignMenu:
	var launches := 0
	var trainings := 0

	func _launch() -> void:
		launches += 1

	func _training() -> void:
		trainings += 1


var _saved_campaign: Dictionary = {}
var _saved_rate := 1.0
var _saved_stats_scale := 1
var _gut_layer_visible := true


func before_each() -> void:
	_saved_campaign = CampaignFixture.begin_case(TEST_SAVE, TEST_LOG)
	_saved_rate = PlaybackSettings.load_rate()
	_saved_stats_scale = PlaybackSettings.load_stats_scale()
	CampaignSession.run = {}
	CampaignSession.battle_active = false
	CampaignSession.return_to_route = false
	# GUT's runner UI sits above the root viewport and can catch mouse clicks
	# aimed at the bottom and corners of the game screen. Hide it for real input.
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	if gut_layer != null:
		_gut_layer_visible = gut_layer.visible
		gut_layer.visible = false


func after_each() -> void:
	var root := get_tree().root
	if root.gui_is_dragging():
		root.gui_cancel_drag()
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	if gut_layer != null:
		gut_layer.visible = _gut_layer_visible
	PlaybackSettings.save_rate(_saved_rate)
	PlaybackSettings.save_stats_scale(_saved_stats_scale)
	CampaignFixture.end_case(_saved_campaign, TEST_SAVE, TEST_LOG)
	UIFactory._dark_theme = null


func _settle(frames: int = 2) -> void:
	for _i in range(frames):
		await get_tree().process_frame


## Convert a control point into root viewport coordinates, stepping out of any
## embedded popup windows on the way.
func _root_point(control: Control) -> Vector2:
	var point: Vector2 = control.get_global_rect().get_center()
	var viewport: Viewport = control.get_viewport()
	var root := get_tree().root
	while viewport != null and viewport != root:
		if viewport is Window and (viewport as Window).is_embedded():
			point += Vector2((viewport as Window).position)
			var parent := (viewport as Window).get_parent()
			viewport = parent.get_viewport() if parent != null else null
		else:
			break
	return point


func _push_click(at: Vector2, button_index: int) -> void:
	var root := get_tree().root
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	await get_tree().process_frame
	var down := InputEventMouseButton.new()
	down.button_index = button_index
	down.pressed = true
	down.position = at
	down.global_position = at
	root.push_input(down, true)
	await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = button_index
	up.pressed = false
	up.position = at
	up.global_position = at
	root.push_input(up, true)
	await get_tree().process_frame
	await get_tree().process_frame


func _push_drag(from: Vector2, to: Vector2, steps: int = 8) -> void:
	var root := get_tree().root
	var start := InputEventMouseMotion.new()
	start.position = from
	start.global_position = from
	root.push_input(start, true)
	await get_tree().process_frame
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	down.global_position = from
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(down, true)
	await get_tree().process_frame
	var previous := from
	for step in range(1, steps + 1):
		var at := from.lerp(to, float(step) / float(steps))
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = at - previous
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		previous = at
		await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to
	up.global_position = to
	root.push_input(up, true)
	await get_tree().process_frame
	await get_tree().process_frame


func _click_control(control: Control, button_index: int = MOUSE_BUTTON_LEFT) -> void:
	assert_not_null(control, "clicked control exists")
	if control == null:
		return
	assert_true(is_instance_valid(control), "clicked control is still valid")
	if not is_instance_valid(control):
		return
	assert_true(control.is_inside_tree() and control.is_visible_in_tree(), "clicked control is visible: %s" % control)
	if not control.is_inside_tree() or not control.is_visible_in_tree():
		return
	await _push_click(_root_point(control), button_index)


func _press_key(keycode: int, shift: bool = false, target: Viewport = null) -> void:
	var viewport: Viewport = target if target != null else get_viewport()
	var down := InputEventKey.new()
	down.keycode = keycode
	down.physical_keycode = keycode
	down.shift_pressed = shift
	down.pressed = true
	viewport.push_input(down, true)
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.shift_pressed = shift
	up.pressed = false
	viewport.push_input(up, true)
	await get_tree().process_frame
	await get_tree().process_frame


func _focus_label(menu) -> String:
	var owner: Control = menu.get_viewport().gui_get_focus_owner()
	if owner is Button:
		var caption = owner.get("caption")
		if caption is String and not str(caption).is_empty():
			return str(caption)
		return (owner as Button).text
	return ""


func _focus_meta(menu, key: String) -> String:
	var owner: Control = menu.get_viewport().gui_get_focus_owner()
	if owner != null and owner.has_meta(key):
		return str(owner.get_meta(key))
	return ""


func _find_button_text(node: Node, caption: String) -> Button:
	if node is Button and (str(node.get("caption")) == caption or (node as Button).text == caption):
		return node
	for child in node.get_children():
		var found := _find_button_text(child, caption)
		if found != null:
			return found
	return null


func _find_meta_button(node: Node, key: String, value: String) -> Button:
	if node is Button and node.has_meta(key) and str(node.get_meta(key)) == value:
		return node
	for child in node.get_children():
		var found := _find_meta_button(child, key, value)
		if found != null:
			return found
	return null


func _collect_meta_buttons(node: Node, key: String, out: Array) -> void:
	if node is Button and node.has_meta(key):
		out.append(node)
	for child in node.get_children():
		_collect_meta_buttons(child, key, out)


## Every Button that carries the given metadata key, in screen order.
func _meta_buttons(node: Node, key: String) -> Array:
	var out: Array = []
	_collect_meta_buttons(node, key, out)
	return out


func _other_meta_button(body: Node, key: String, current_value: String) -> Button:
	for raw_button in _meta_buttons(body, key):
		if raw_button is Button and str(raw_button.get_meta(key)) != current_value:
			return raw_button
	return null


func _collect_meta_controls(node: Node, key: String, out: Array) -> void:
	if node is Control and node.has_meta(key):
		out.append(node)
	for child in node.get_children():
		_collect_meta_controls(child, key, out)


func _meta_controls(node: Node, key: String) -> Array:
	var out: Array = []
	_collect_meta_controls(node, key, out)
	return out


func _first_button_in(node: Node) -> Button:
	if node is Button:
		return node
	for child in node.get_children():
		var found := _first_button_in(child)
		if found != null:
			return found
	return null


## Clickable button inside the camp panel labelled with the given option id.
func _camp_option_button(menu, option: String) -> Button:
	for raw_panel in _meta_controls(menu.body, "camp_option"):
		if raw_panel is Control and str(raw_panel.get_meta("camp_option")) == option:
			return _first_button_in(raw_panel)
	return null


func _max_card_cost(cards: Dictionary) -> int:
	var highest := 0
	for raw_id in cards:
		var card = cards[raw_id]
		if card is Dictionary:
			highest = maxi(highest, int(card.get("cost", 0)))
	return highest


func _camp_node_index() -> int:
	for index in range(CampaignSession.nodes().size()):
		if CampaignSession.camp_after_node(index):
			return index
	return -1


func _faction_ids() -> Array:
	var ids: Array = []
	for info in CampaignSession.factions:
		if info is Dictionary and not str(info.get("id", "")).is_empty():
			ids.append(str(info["id"]))
	return ids


## First faction card button, skipping an excluded faction when needed.
func _first_faction_button(menu, excluded_id: String = "") -> Button:
	for raw_button in _meta_buttons(menu.body, "choose_faction"):
		if raw_button is Button and str(raw_button.get_meta("choose_faction")) != excluded_id:
			return raw_button
	return null


## Find a monster with keywords and an item card from the loaded content.
func _find_unit_and_item_cards(cards: Dictionary) -> Array:
	# dup-ok: content scan shares card-entry filtering with equipment picker
	var monster_id := ""
	var item_id := ""
	for raw_id in cards:
		var card = cards[raw_id]
		if not (card is Dictionary):
			continue
		var card_type := str(card.get("type", ""))
		if monster_id.is_empty() and card_type == "monster" and not card.get("power_list", []).is_empty():
			monster_id = str(raw_id)
		elif item_id.is_empty() and card_type in ["equip", "armor"] and not str(card.get("name", "")).is_empty():
			item_id = str(raw_id)
		if not monster_id.is_empty() and not item_id.is_empty():
			break
	return [monster_id, item_id]


## Find one monster and two affordable equipment cards that fit its kind.
func _find_equipment_replace_cards(cards: Dictionary, all_kind_flag: int) -> Array:
	var monster_ids: Array = []
	var item_ids: Array = []
	for raw_id in cards:
		var card = cards[raw_id]
		if not (card is Dictionary):
			continue
		var card_type := str(card.get("type", ""))
		if card_type == "monster":
			monster_ids.append(str(raw_id))
		elif card_type in ["equip", "armor"]:
			item_ids.append(str(raw_id))
	for monster_id in monster_ids:
		var monster_kind := int((cards[monster_id] as Dictionary).get("kind", 0))
		if monster_kind == 0:
			continue
		var matching: Array = []
		for item_id in item_ids:
			var item_kind := int((cards[item_id] as Dictionary).get("kind", 0))
			if item_kind == 0:
				continue
			if (item_kind & all_kind_flag) != 0 or (monster_kind & item_kind) == item_kind:
				matching.append(item_id)
				if matching.size() >= 2:
					return [monster_id, matching[0], matching[1]]
	return []


func _find_button_tooltip(node: Node, tooltip: String) -> Button:
	if node is Button and (node as Button).tooltip_text == tooltip:
		return node
	for child in node.get_children():
		var found := _find_button_tooltip(child, tooltip)
		if found != null:
			return found
	return null


func _find_accept_dialog(node: Node, title: String = "") -> AcceptDialog:
	if node is AcceptDialog and (title.is_empty() or node.title == title):
		return node
	for child in node.get_children():
		var found := _find_accept_dialog(child, title)
		if found != null:
			return found
	return null


func _has_label(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	for child in node.get_children():
		if _has_label(child, needle):
			return true
	return false


func _open_training(owner: Node) -> Node:
	return await UiFixture.open_framed_training_battle(owner)


func _open_battle_ready(owner: Node) -> Node:
	var main = await _open_training(owner)
	main.engine.own.cur_crystal = _max_card_cost(main.cards) + 1
	main._render_ui(true)
	await _settle()
	return main


## Open a training battle that fills the current logical viewport size.
func _open_scaled_battle(owner: Node) -> Node:
	CampaignSession.battle_active = false
	seed(12345)
	var main = Main.new()
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner.add_child(main)
	await _settle(4)
	main.presenter.pause_playback()
	main.engine.own.cur_crystal = _max_card_cost(main.cards) + 1
	main._render_ui(true)
	await _settle(2)
	return main


func _click_dialog_cancel(button: Button, missing_message: String, visible_message: String) -> bool:
	assert_not_null(button, missing_message)
	if button == null:
		return false
	assert_true(button.is_visible_in_tree(), visible_message)
	await _click_control(button)
	return true


func _assert_settings_dialog_size(settings: AcceptDialog, context: String) -> void:
	assert_not_null(settings, "%s opens the settings dialog" % context)
	if settings == null:
		return
	assert_eq(settings.size.x, 460, "%s settings dialog keeps its requested width" % context)
	assert_gte(settings.size.y, 260, "%s settings dialog keeps at least its requested height" % context)


func _assert_open_detail_and_close(host, message: String) -> void:
	var detail = host._detail_popup
	assert_true(is_instance_valid(detail) and detail.visible, message)
	if detail != null and is_instance_valid(detail):
		await _close_detail(host, detail)


func _start_two_faction_draft() -> Array:
	var faction_ids := _faction_ids()
	assert_gte(faction_ids.size(), 2, "content has at least two factions")
	if faction_ids.size() < 2:
		return faction_ids
	CampaignSession.new_run()
	CampaignSession.choose_faction(str(faction_ids[0]))
	CampaignSession.finish_battle(true)
	CampaignSession.choose_draft_faction(str(faction_ids[1]))
	return faction_ids


func _open_menu() -> MenuStub:
	var menu := MenuStub.new()
	menu.position = Vector2.ZERO
	menu.size = Vector2(1600, 900)
	add_child(menu)
	await _settle()
	return menu


## Scroll a clipped control into view with real mouse wheel input when it sits
## inside a ScrollContainer, so a real click can reach it.
func _scroll_into_view(control: Control, steps: int = 16) -> void:
	var scroll: ScrollContainer = null
	var node := control.get_parent()
	while node != null:
		if node is ScrollContainer:
			scroll = node
			break
		node = node.get_parent()
	if scroll == null:
		return
	for _i in range(steps):
		var view_rect := scroll.get_global_rect()
		var control_rect := control.get_global_rect()
		if control_rect.position.y >= view_rect.position.y - 1.0 and control_rect.end.y <= view_rect.end.y + 1.0:
			return
		var wheel := MOUSE_BUTTON_WHEEL_DOWN if control_rect.position.y > view_rect.position.y else MOUSE_BUTTON_WHEEL_UP
		await _push_click(_root_point(scroll), wheel)
	await _settle()


func _close_detail(host, popup) -> void:
	if popup == null or not is_instance_valid(popup):
		return
	assert_gt(popup.size.y, 100, "detail popup opens tall enough to read and click")
	var close_button := _find_button_text(popup, "Close")
	assert_not_null(close_button, "detail popup has a Close button")
	if close_button == null:
		popup.hide()
		return
	await _scroll_into_view(close_button)
	await _click_control(close_button)
	await _settle()
	assert_false(is_instance_valid(popup), "Close frees the detail popup")
	assert_null(host._detail_popup, "Close clears the owner detail handle")


func _playable_hand_monster(main) -> Array:
	for index in range(main.hand_buttons.size()):
		var card_data = main.presenter.hand_cards["player"][index]
		if not (card_data is Dictionary) or str(card_data.get("type", "")) != "monster":
			continue
		var slots: Dictionary = main.engine.get_place_slots(index)
		var own: Array = slots.get("own", [])
		if not own.is_empty():
			return [index, int(own[0])]
	return [-1, -1]


func _wait_until_idle(main, limit: int = 160) -> bool:
	# Presenter speed is a duration multiplier: small values mean fast playback.
	main.presenter.speed = 0.001
	var guard := 0
	while main.presenter.busy and guard < limit:
		await get_tree().process_frame
		guard += 1
	return not main.presenter.busy


func test_battle_real_click_selects_deselects_and_deploys_hand_card() -> void:
	var main = await _open_battle_ready(self)
	var pick: Array = _playable_hand_monster(main)
	var monster_index: int = pick[0]
	var target_pos: int = pick[1]
	assert_gte(monster_index, 0, "training opening hand offers a playable monster")
	if monster_index < 0:
		remove_child(main)
		main.free()
		return
	var hand_button: CardView = main.hand_buttons[monster_index]
	assert_false(hand_button.disabled, "playable hand card is enabled")
	await _click_control(hand_button)
	assert_eq(main.selected, monster_index, "left-click selects the hand card")
	await _click_control(hand_button)
	assert_eq(main.selected, -1, "second left-click deselects the hand card")
	await _click_control(hand_button)
	assert_eq(main.selected, monster_index, "card can be selected again")
	get_viewport().gui_release_focus()
	await _press_key(KEY_ESCAPE)
	assert_eq(main.selected, -1, "Escape clears the selected hand card")
	await _click_control(hand_button)
	main.presenter.speed = 0.001
	await _click_control(main.frames["player"][target_pos])
	assert_eq(main.selected, -1, "accepted play clears selection")
	assert_not_null(main.engine.own.get_battle_card(target_pos), "clicked slot holds the deployed monster")
	assert_true(await _wait_until_idle(main), "deployment playback finishes")
	remove_child(main)
	main.free()


func test_hover_preview_does_not_block_clicking_covered_player_slot() -> void:
	var previous_scale := PlaybackSettings.load_ui_scale()
	var previous_factor := get_window().content_scale_factor
	for percent in [100, 130]:
		PlaybackSettings.save_ui_scale(percent)
		get_window().content_scale_factor = float(percent) / 100.0
		await _settle(2)
		var main = await _open_scaled_battle(self)
		assert_almost_eq(get_window().content_scale_factor, float(percent) / 100.0, 0.001)
		var pick: Array = _playable_hand_monster(main)
		var hand_index := int(pick[0])
		assert_gte(hand_index, 0, "training hand offers a playable monster at %d%%" % percent)
		if hand_index >= 0:
			var slot_pos := int(pick[1])
			var hand_button: CardView = main.hand_buttons[hand_index]
			var slot: Button = main.frames["player"][slot_pos]
			var card_point := _root_point(hand_button)
			var hover := InputEventMouseMotion.new()
			hover.position = card_point
			hover.global_position = card_point
			get_tree().root.push_input(hover, true)
			await _settle(2)
			assert_eq(main.hand_view.hovered_card, hand_index, "hover preview starts at %d%%" % percent)
			await get_tree().create_timer(0.22).timeout
			await _push_click(card_point, MOUSE_BUTTON_LEFT)
			assert_eq(main.selected, hand_index, "hovered card selects at %d%%" % percent)
			await get_tree().create_timer(0.22).timeout
			# The enlarged preview covers this slot. A real click must still reach it.
			await _push_click(_root_point(slot), MOUSE_BUTTON_LEFT)
			assert_not_null(main.engine.own.get_battle_card(slot_pos), "hover preview does not block its covered player slot at %d%%" % percent)
			assert_true(await _wait_until_idle(main), "deploy finish at %d%%" % percent)
			main.presenter.pause_playback()
		remove_child(main)
		if main.presenter != null and is_instance_valid(main.presenter):
			main.presenter.free()
		main.free()
		await _settle(2)
	get_window().content_scale_factor = previous_factor
	PlaybackSettings.save_ui_scale(previous_scale)
	await _settle(2)


func test_battle_real_drag_deploys_hand_card() -> void:
	var main = await _open_battle_ready(self)
	var pick := _playable_hand_monster(main)
	assert_gt(int(pick[0]), -1, "training hand has a playable monster")
	if int(pick[0]) < 0:
		remove_child(main)
		main.free()
		return
	var hand_index := int(pick[0])
	var slot_pos := int(pick[1])
	var hand_button: CardView = main.hand_buttons[hand_index]
	var slot: Button = main.frames["player"][slot_pos]
	main.presenter.speed = 0.001
	await _push_drag(_root_point(hand_button), _root_point(slot))
	await _settle(3)
	assert_not_null(main.engine.own.get_battle_card(slot_pos), "drag and drop deploys the monster")
	assert_eq(int(main.selected), -1, "drag deploy does not leave the card selected")
	assert_true(await _wait_until_idle(main), "drag deploy playback finishes")
	main.presenter.pause_playback()
	# A drag released away from a legal slot must cancel cleanly too.
	main.engine.own.cur_crystal = _max_card_cost(main.cards) + 1
	main._render_ui(true)
	await _settle()
	var next_pick := _playable_hand_monster(main)
	var board_before: Array = []
	for pos in range(3):
		if main.engine.own.get_battle_card(pos) != null:
			board_before.append(pos)
	if int(next_pick[0]) >= 0:
		var next_button: CardView = main.hand_buttons[int(next_pick[0])]
		await _push_drag(_root_point(next_button), Vector2(30, 150))
		await _settle()
		assert_eq(int(main.selected), -1, "a failed drag clears the selected card")
		var board_after: Array = []
		for pos in range(3):
			if main.engine.own.get_battle_card(pos) != null:
				board_after.append(pos)
		assert_eq(board_after, board_before, "a failed drag does not deploy a card")
		# A finished failed drag leaves no successful-drag state for later tests.
		assert_false(get_tree().root.gui_is_drag_successful(), "failed drag clears viewport drag success")
	remove_child(main)
	main.free()


func test_battle_equip_replace_confirmation_real_clicks() -> void:
	var main = await _open_training(self)
	var engine = main.engine
	var board = main.presenter.board_view
	var picked: Array = _find_equipment_replace_cards(main.cards, BattleEngine.KIND_ALL_FLAG)
	assert_eq(picked.size(), 3, "content has a monster and two compatible equipment cards")
	if picked.size() < 3:
		remove_child(main)
		main.free()
		return
	var slot = Model.Slot.new()
	slot.actor = engine.own
	slot.pos = 0
	var monster: Dictionary = engine._make_card_instance(main.cards[str(picked[0])], "equip_monster", "player")
	slot.set_monster(monster)
	var old_item: Dictionary = engine._make_card_instance(main.cards[str(picked[1])], "old_item", "player")
	slot.item = old_item
	engine.own.battle_slot[0] = slot
	board.spawn_unit("player", 0, monster, 4, 0, old_item)
	var new_item: Dictionary = engine._make_card_instance(main.cards[str(picked[2])], "new_item", "player")
	var new_cost := int((main.cards[str(picked[2])] as Dictionary).get("cost", 0))
	var crystal_budget := _max_card_cost(main.cards) + 1
	engine.own.set_hand_card(0, new_item)
	engine.own.cur_crystal = crystal_budget
	main.presenter.hud.set_crystal_count("player", crystal_budget)
	main._render_ui(true)
	await _settle()
	main.presenter.speed = 0.001
	await _click_control(main.hand_buttons[0])
	assert_eq(int(main.selected), 0, "equip card selects from the hand")
	await _click_control(main.frames["player"][0])
	await _settle(3)
	var dialog: ConfirmationDialog = main._equip_confirm
	assert_not_null(dialog, "equipping onto an occupied slot opens Replace confirmation")
	if dialog == null:
		remove_child(main)
		main.free()
		return
	assert_eq(dialog.size.x, 460, "Replace confirmation keeps its requested width")
	assert_gte(dialog.size.y, 220, "Replace confirmation keeps at least its requested height")
	assert_eq(str(slot.item.uid), "old_item", "item stays unchanged before confirmation")
	var cancel_button: Button = dialog.get_cancel_button()
	var cancel_clicked: bool = await _click_dialog_cancel(
		cancel_button, "Replace confirmation has a Cancel button", "Replace Cancel button is visible"
	)
	if cancel_clicked:
		await _settle(3)
		assert_false(is_instance_valid(dialog), "Cancel closes the Replace confirmation")
		assert_eq(str(slot.item.uid), "old_item", "Cancel keeps the old item equipped")
		assert_eq(int(main.selected), -1, "Cancel clears the pending selection")
		assert_null(main._equip_confirm, "Cancel clears the pending confirmation handle")
	engine.own.cur_crystal = crystal_budget
	main._render_ui(true)
	await _settle()
	await _click_control(main.hand_buttons[0])
	await _click_control(main.frames["player"][0])
	await _settle(3)
	var dialog2: ConfirmationDialog = main._equip_confirm
	assert_not_null(dialog2, "Replace confirmation opens again")
	if dialog2 != null:
		var replace_button: Button = dialog2.get_ok_button()
		assert_not_null(replace_button, "Replace confirmation has a Replace button")
		if replace_button != null:
			assert_true(replace_button.is_visible_in_tree(), "Replace confirm button is visible")
			await _click_control(replace_button)
			await _settle(3)
			assert_false(is_instance_valid(dialog2), "Replace closes the confirmation")
			assert_eq(str(slot.item.uid), "new_item", "Replace equips the new item")
			assert_eq(int(engine.own.cur_crystal), crystal_budget - new_cost, "Replace spends the card cost")
			assert_true(await _wait_until_idle(main), "equip replacement playback finishes")
	main.presenter.pause_playback()
	await _settle()
	remove_child(main)
	main.free()


func test_battle_illegal_target_popup_settings_and_sacrifice_real_clicks() -> void:
	var main = await _open_battle_ready(self)
	main.show_action_errors = true
	var pick: Array = _playable_hand_monster(main)
	var monster_index: int = pick[0]
	assert_gte(monster_index, 0, "training opening hand offers a playable monster")
	if monster_index < 0:
		remove_child(main)
		main.free()
		return
	var legal: Dictionary = main.engine.get_place_slots(monster_index)
	var illegal_pos := -1
	for pos in range(3):
		if pos not in legal.get("enemy", []):
			illegal_pos = pos
			break
	assert_gte(illegal_pos, 0, "enemy slot is not a legal monster target")
	await _click_control(main.hand_buttons[monster_index])
	await _click_control(main.frames["enemy"][illegal_pos])
	var error_dialog := _find_accept_dialog(main, "Action not available")
	assert_not_null(error_dialog, "illegal target opens the action error dialog")
	if error_dialog != null:
		assert_eq(error_dialog.size, Vector2i(420, 170), "action error dialog keeps its requested size")
		await _click_control(error_dialog.get_ok_button())
		await _settle()
		assert_false(is_instance_valid(error_dialog), "OK closes the action error dialog")
	assert_eq(main.selected, monster_index, "illegal target keeps the card selected")
	get_viewport().gui_release_focus()
	await _press_key(KEY_ESCAPE)
	var settings_button := _find_button_text(main, "SETTINGS")
	assert_not_null(settings_button, "battle has a SETTINGS button")
	if settings_button != null:
		await _click_control(settings_button)
		var settings := _find_accept_dialog(main, "Settings")
		_assert_settings_dialog_size(settings, "battle")
		if settings != null:
			var stats_option := settings.find_child("StatsScaleOption", true, false) as OptionButton
			assert_not_null(stats_option, "settings has a monster stats size control")
			if stats_option != null:
				assert_eq(stats_option.item_count, 3, "stats size offers 1×, 2× and 3×")
				stats_option.select(2)
				stats_option.item_selected.emit(2)
				await _settle()
				assert_eq(main.presenter.board_view.stats_scale, 3, "choosing 3× applies to the battle immediately")
				assert_eq(PlaybackSettings.load_stats_scale(), 3, "stats size choice persists")
			await _click_control(settings.get_ok_button())
			await _settle()
			assert_false(is_instance_valid(settings), "Done closes the settings dialog")
	await _click_control(main.sacrifice_button)
	assert_true(main.sacrifice_armed, "SACRIFICE arms sacrifice mode")
	await _click_control(main.hand_buttons[0])
	assert_false(main.sacrifice_armed, "sacrificing a hand card disarms sacrifice")
	assert_eq(main.selected, -1, "sacrifice clears the selection")
	main.presenter.pause_playback()
	await _settle()
	remove_child(main)
	main.free()


func test_battle_end_turn_button_advances_round() -> void:
	var main = await _open_training(self)
	main.presenter.speed = 0.01
	var round_before: int = main.engine.round
	await _click_control(main.end_turn_button)
	await _settle(4)
	assert_gt(main.engine.round, round_before, "END TURN advances the round")
	await _wait_until_idle(main)
	main.presenter.pause_playback()
	await _settle()
	remove_child(main)
	main.free()


func test_battle_log_toggle_button_with_real_click() -> void:
	var main = await _open_training(self)
	assert_not_null(main.log_host, "battle builds a log host")
	assert_false(main.log_host.visible, "battle log is hidden by default")
	var show_button := _find_button_text(main, "SHOW LOG")
	assert_not_null(show_button, "battle has a SHOW LOG button")
	if show_button != null:
		await _click_control(show_button)
		assert_true(main.log_host.visible, "SHOW LOG opens the battle log")
		var hide_button := _find_button_text(main, "HIDE LOG")
		assert_not_null(hide_button, "log button changes to HIDE LOG")
		if hide_button != null:
			await _click_control(hide_button)
			assert_false(main.log_host.visible, "HIDE LOG closes the battle log")
			assert_not_null(_find_button_text(main, "SHOW LOG"), "log button returns to SHOW LOG")
	remove_child(main)
	main.free()


func test_battle_keyboard_shortcuts_with_real_key_events() -> void:
	var main = await _open_battle_ready(self)
	var pick: Array = _playable_hand_monster(main)
	assert_gte(int(pick[0]), 0, "training hand offers a playable monster")
	if int(pick[0]) < 0:
		remove_child(main)
		main.free()
		return
	await _click_control(main.hand_buttons[int(pick[0])])
	assert_eq(main.selected, int(pick[0]))
	get_viewport().gui_release_focus()
	var speed_before: float = main.presenter.speed
	await _press_key(KEY_F)
	assert_ne(main.presenter.speed, speed_before, "F cycles battle speed")
	var round_before: int = main.engine.round
	await _press_key(KEY_SPACE)
	assert_gt(main.engine.round, round_before, "Space ends the turn")
	main.presenter.pause_playback()
	await _settle()
	var old_engine = main.engine
	await _press_key(KEY_N)
	assert_ne(main.engine, old_engine, "N restarts a training battle")
	main.presenter.pause_playback()
	await _settle()
	remove_child(main)
	main.free()


func test_deployed_unit_equipment_and_info_buttons_with_real_clicks() -> void:
	var main = await _open_training(self)
	var board = main.presenter.board_view
	var picked: Array = _find_unit_and_item_cards(main.cards)
	assert_ne(str(picked[0]), "", "content has a monster with keywords")
	assert_ne(str(picked[1]), "", "content has an equipment card")
	if str(picked[0]).is_empty() or str(picked[1]).is_empty():
		remove_child(main)
		main.free()
		return
	var unit_card: Dictionary = main.engine._make_card_instance(main.cards[str(picked[0])], "unit_smoke", "player")
	unit_card["uid"] = "unit_smoke"
	var item: Dictionary = main.engine._make_card_instance(main.cards[str(picked[1])], "item_smoke", "player")
	item["uid"] = "item_smoke"
	var unit = board.spawn_unit("player", 0, unit_card, 4, 0, item)
	await _settle()
	assert_false(unit.item.is_empty(), "unit has an equipped item")
	assert_true(unit._equipment_tab.visible, "equipped unit shows the equipment tab")
	await _click_control(unit._equipment_tab)
	var equip_popup = unit._equipment_popup
	assert_true(is_instance_valid(equip_popup) and equip_popup.visible, "equipment tab opens the equipment popup")
	if equip_popup != null and is_instance_valid(equip_popup):
		assert_gt(equip_popup.size.y, 100, "equipment popup opens tall enough to show its card")
	if equip_popup != null and is_instance_valid(equip_popup):
		var views: Array = []
		UiFixture.find_card_views(equip_popup, views)
		assert_eq(views.size(), 1, "equipment popup shows its item card")
		if not views.is_empty():
			var preview: CardView = views[0]
			await _click_control(preview)
			var detail = unit._detail_popup
			assert_true(is_instance_valid(detail) and detail.visible, "clicking the item card opens item detail")
			if detail != null and is_instance_valid(detail):
				assert_true(_has_label(detail, str(item.get("name", ""))), "item detail names the item")
				await _close_detail(unit, detail)
		if is_instance_valid(equip_popup) and equip_popup.visible:
			var equip_close := _find_button_text(equip_popup, "Close")
			assert_not_null(equip_close, "equipment popup has a Close button")
			if equip_close != null:
				await _click_control(equip_close)
				await _settle()
				assert_false(equip_popup.visible, "Close hides the equipment popup")
		await _click_control(unit._equipment_tab)
		var reopened = unit._equipment_popup
		assert_true(is_instance_valid(reopened) and reopened.visible, "equipment tab reopens its popup")
		if reopened != null and is_instance_valid(reopened):
			var close_again := _find_button_text(reopened, "Close")
			if close_again != null:
				await _click_control(close_again)
				await _settle()
	assert_true(unit._info_button.visible, "unit with keywords shows the ? button")
	await _click_control(unit._info_button)
	var unit_detail = unit._detail_popup
	assert_true(is_instance_valid(unit_detail) and unit_detail.visible, "? opens the unit detail popup")
	if unit_detail != null and is_instance_valid(unit_detail):
		assert_true(_has_label(unit_detail, str(unit_card.get("name", ""))), "unit detail names the unit")
		await _close_detail(unit, unit_detail)
	remove_child(main)
	main.free()


func test_campaign_home_navigation_and_dialogs_with_real_clicks() -> void:
	var menu = await _open_menu()
	var training := _find_button_text(menu, "Training battle")
	assert_not_null(training, "home has a Training battle button")
	if training != null:
		await _click_control(training)
		assert_eq(menu.trainings, 1, "Training battle button requests the battle scene")
	var explorer_button := _find_button_text(menu, "Card Explorer")
	assert_not_null(explorer_button, "home has a Card Explorer button")
	if explorer_button != null:
		await _click_control(explorer_button)
		await _settle()
		assert_true(_has_label(menu.body, "CARD EXPLORER"), "Card Explorer opens from home")
		var next_button := _find_meta_button(menu.body, "explorer_page", "next")
		assert_not_null(next_button, "explorer has a next page button")
		if next_button != null:
			await _click_control(next_button)
			assert_true(_has_label(menu.body, "Page 2 /"), "next page click advances the explorer")
		var prev_button := _find_meta_button(menu.body, "explorer_page", "prev")
		if prev_button != null:
			await _click_control(prev_button)
			assert_true(_has_label(menu.body, "Page 1 /"), "previous page click returns to page 1")
		var other_sort := _other_meta_button(menu.body, "explorer_sort", str(menu.explorer_sort))
		assert_not_null(other_sort, "explorer has another sort option")
		if other_sort != null:
			var chosen_sort := str(other_sort.get_meta("explorer_sort"))
			await _click_control(other_sort)
			assert_eq(str(menu.explorer_sort), chosen_sort, "sort click changes explorer sort")
		var other_filter := _other_meta_button(menu.body, "explorer_filter", str(menu.explorer_filter))
		assert_not_null(other_filter, "explorer has another filter option")
		if other_filter != null:
			var chosen_filter := str(other_filter.get_meta("explorer_filter"))
			await _click_control(other_filter)
			assert_eq(str(menu.explorer_filter), chosen_filter, "filter click changes explorer filter")
		var views: Array = []
		UiFixture.find_card_views(menu.body, views)
		assert_gt(views.size(), 0, "filtered explorer shows card tiles")
		if not views.is_empty():
			var tile: CardView = views[0]
			await _click_control(tile, MOUSE_BUTTON_RIGHT)
			await _assert_open_detail_and_close(menu, "right-clicking an explorer card opens detail")
			await _click_control(tile)
			var left_detail = menu._detail_popup
			assert_true(is_instance_valid(left_detail) and left_detail.visible, "clicking an explorer card opens detail")
			if left_detail != null and is_instance_valid(left_detail):
				await _close_detail(menu, left_detail)
		var explorer_back := _find_button_text(menu.body, "Main menu")
		assert_not_null(explorer_back, "explorer has a Main menu button")
		if explorer_back != null:
			await _click_control(explorer_back)
			await _settle()
			assert_not_null(_find_button_text(menu, "Profile"), "explorer back returns home")
	var profile_button := _find_button_text(menu, "Profile")
	assert_not_null(profile_button, "home has a Profile button")
	if profile_button != null:
		await _click_control(profile_button)
		await _settle()
		assert_true(_has_label(menu.body, "PROFILE  /  RUN HISTORY"), "Profile opens from home")
		var profile_back := _find_button_text(menu.body, "Main menu")
		if profile_back != null:
			await _click_control(profile_back)
			await _settle()
	var settings_button := _find_button_text(menu, "Settings")
	assert_not_null(settings_button, "home has a Settings button")
	if settings_button != null:
		await _click_control(settings_button)
		await _settle()
		var settings := _find_accept_dialog(menu, "Settings")
		_assert_settings_dialog_size(settings, "home")
		if settings != null:
			await _click_control(settings.get_ok_button())
			await _settle(3)
			assert_false(is_instance_valid(settings), "Done closes home settings")
	remove_child(menu)
	menu.free()


func test_campaign_faction_picker_route_and_scout_popup_real_clicks() -> void:
	var menu = await _open_menu()
	var new_campaign := _find_button_text(menu, "New campaign")
	assert_not_null(new_campaign, "home has a New campaign button")
	if new_campaign == null:
		remove_child(menu)
		menu.free()
		return
	await _click_control(new_campaign)
	await _settle()
	assert_eq(CampaignSession.phase(), "faction", "New campaign opens faction pick")
	assert_true(_has_label(menu.body, "Pick your first faction"))
	var mode_before := CampaignSession.opening_mode()
	var other_mode := _other_meta_button(menu.body, "opening_mode", mode_before)
	assert_not_null(other_mode, "faction picker has another opening mode pill")
	if other_mode != null:
		var other_mode_id := str(other_mode.get_meta("opening_mode"))
		await _click_control(other_mode)
		await _settle()
		assert_eq(CampaignSession.opening_mode(), other_mode_id, "opening mode pill switches mode")
		assert_gt(_meta_buttons(menu.body, "choose_faction").size(), 1, "faction cards stay visible after mode switch")
	var restore_mode: Button = _find_meta_button(menu.body, "opening_mode", mode_before)
	assert_not_null(restore_mode, "opening mode pill can switch back")
	if restore_mode != null:
		await _click_control(restore_mode)
		await _settle()
		assert_eq(CampaignSession.opening_mode(), mode_before, "opening mode pill switches back")
	var help_buttons := _meta_buttons(menu.body, "help_option")
	assert_gt(help_buttons.size(), 0, "faction picker has help option pills")
	if not help_buttons.is_empty():
		var help_button: Button = help_buttons[0]
		var help_option := str(help_button.get_meta("help_option"))
		var help_before := CampaignSession.help_option_enabled(help_option)
		await _click_control(help_button)
		await _settle()
		assert_eq(CampaignSession.help_option_enabled(help_option), not help_before, "help pill toggles")
		var help_button_again := _find_meta_button(menu.body, "help_option", help_option)
		assert_not_null(help_button_again, "help pill can toggle back")
		if help_button_again != null:
			await _click_control(help_button_again)
			await _settle()
			assert_eq(CampaignSession.help_option_enabled(help_option), help_before, "help pill toggles back")
	var primary_button := _first_faction_button(menu)
	assert_not_null(primary_button, "first picker offers faction cards")
	if primary_button != null:
		var primary_id := str(primary_button.get_meta("choose_faction"))
		await _click_control(primary_button)
		await _settle()
		assert_true(CampaignSession.awaiting_second_faction(), "a faction card picks the first faction")
		assert_eq(CampaignSession.faction_id(), primary_id, "first faction card matches the chosen faction")
		assert_true(_has_label(menu.body, "Pick your second faction"))
	var change_first := _find_button_text(menu.body, "Change first faction")
	assert_not_null(change_first, "partner picker offers Change first faction")
	if change_first != null:
		await _click_control(change_first)
		await _settle()
		assert_true(_has_label(menu.body, "Pick your first faction"), "Change first faction returns to the first picker")
	var primary_again := _first_faction_button(menu)
	assert_not_null(primary_again, "first picker offers faction cards again")
	var chosen_primary := ""
	if primary_again != null:
		chosen_primary = str(primary_again.get_meta("choose_faction"))
		await _click_control(primary_again)
		await _settle()
	var partner_button := _first_faction_button(menu, chosen_primary)
	assert_not_null(partner_button, "partner picker offers another faction card")
	var chosen_partner := ""
	if partner_button != null:
		chosen_partner = str(partner_button.get_meta("choose_faction"))
		await _click_control(partner_button)
		await _settle()
	assert_eq(CampaignSession.phase(), "route", "second faction finishes the starter setup")
	assert_eq(CampaignSession.faction_id(), chosen_primary, "route keeps the chosen first faction")
	assert_eq(CampaignSession.secondary_faction_id(), chosen_partner, "route keeps the chosen partner faction")
	assert_true(_has_label(menu.body, str(CampaignSession.warband_name())), "route names the chosen warband")
	var scout_views: Array = []
	UiFixture.find_card_views(menu.body, scout_views)
	assert_eq(scout_views.size(), 3, "route shows the enemy scout cards")
	if not scout_views.is_empty():
		await _click_control(scout_views[0])
		await _assert_open_detail_and_close(menu, "clicking a route scout card opens detail")
	var view_deck := _find_button_text(menu.body, "View deck")
	assert_not_null(view_deck, "route screen has a View deck button")
	if view_deck != null:
		await _click_control(view_deck)
		await _settle(3)
		var deck_popup = menu._deck_popup
		assert_true(is_instance_valid(deck_popup) and deck_popup.visible, "route View deck opens the current deck popup")
		if deck_popup != null and is_instance_valid(deck_popup):
			assert_true(_has_label(deck_popup, "WARBAND  /  CURRENT DECK"), "deck popup names the current deck")
			var deck_views: Array = []
			UiFixture.find_card_views(deck_popup, deck_views)
			assert_eq(deck_views.size(), CampaignSession.deck_card_count(), "deck popup shows every deck card")
			if not deck_views.is_empty():
				await _click_control(deck_views[0])
				var deck_detail = menu._detail_popup
				assert_true(is_instance_valid(deck_detail) and deck_detail.visible, "clicking a deck popup card opens its detail popup")
				if deck_detail != null and is_instance_valid(deck_detail):
					await _close_detail(menu, deck_detail)
			if is_instance_valid(deck_popup) and deck_popup.visible:
				var deck_close := _find_button_text(deck_popup, "Close")
				assert_not_null(deck_close, "deck popup has a Close button")
				if deck_close != null:
					await _click_control(deck_close)
					await _settle(3)
					assert_false(is_instance_valid(deck_popup), "deck Close frees the popup")
					assert_null(menu._deck_popup, "deck Close clears the owner popup handle")
		else:
			assert_null(menu._deck_popup, "closing the card detail does not leave a stale deck popup handle")
	var enter_seal := _find_button_tooltip(menu.body, "Enter current encounter")
	assert_not_null(enter_seal, "route map has an enter seal")
	if enter_seal != null:
		await _click_control(enter_seal)
		assert_eq(menu.launches, 1, "clicking the route map seal launches the encounter")
	var enter_button := _find_button_text(menu.body, "Enter encounter")
	assert_not_null(enter_button, "route screen has an Enter encounter button")
	if enter_button != null:
		await _click_control(enter_button)
		assert_eq(menu.launches, 2, "Enter encounter button launches the encounter")
	var route_home := _find_button_text(menu.body, "Main menu")
	assert_not_null(route_home, "route screen has a Main menu button")
	if route_home != null:
		await _click_control(route_home)
		await _settle()
		var cont := _find_button_text(menu, "Continue campaign")
		assert_not_null(cont, "home offers Continue campaign while a run is active")
		if cont != null:
			await _click_control(cont)
			await _settle()
			assert_true(_has_label(menu.body, "CAMPAIGN  /  ROUTE"), "Continue campaign returns to the route")
	remove_child(menu)
	menu.free()


func test_campaign_draft_camp_and_remove_real_clicks() -> void:
	var faction_ids := _start_two_faction_draft()
	if faction_ids.size() < 2:
		return
	var menu = await _open_menu()
	menu._show_route()
	await _settle()
	assert_eq(CampaignSession.phase(), "draft")
	assert_true(_has_label(menu.body, "NEXT ENCOUNTER"))
	var scout_button := _find_meta_button(menu.body, "enemy_scout", "true")
	assert_not_null(scout_button, "draft header has an enemy scout button")
	if scout_button != null:
		await _click_control(scout_button)
		await _settle(3)
		var popup = menu._scout_popup
		assert_true(is_instance_valid(popup) and popup.visible, "scout button opens the enemy popup")
		if popup != null and is_instance_valid(popup):
			assert_gt(popup.size.y, 200, "scout popup opens tall enough to show its cards")
			var popup_views: Array = []
			UiFixture.find_card_views(popup, popup_views)
			assert_eq(popup_views.size(), 3, "scout popup shows three enemy cards")
			if not popup_views.is_empty():
				await _click_control(popup_views[0])
				await _assert_open_detail_and_close(menu, "scout popup card opens detail")
			# Opening the detail popup can close the scout popup with it.
			if is_instance_valid(popup) and popup.visible:
				var scout_close := _find_button_text(popup, "Close")
				assert_not_null(scout_close, "scout popup has a Close button")
				if scout_close != null:
					await _click_control(scout_close)
					await _settle(3)
					assert_false(is_instance_valid(popup), "scout Close frees the popup")
					assert_null(menu._scout_popup, "scout Close clears the owner popup handle")
	var scout_again := _find_meta_button(menu.body, "enemy_scout", "true")
	assert_not_null(scout_again, "draft header keeps its enemy scout button")
	if scout_again != null:
		await _click_control(scout_again)
		await _settle(3)
		var popup2 = menu._scout_popup
		assert_true(is_instance_valid(popup2) and popup2.visible, "scout popup reopens")
		if popup2 != null and is_instance_valid(popup2):
			var scout_close2 := _find_button_text(popup2, "Close")
			assert_not_null(scout_close2, "scout popup has a Close button")
			if scout_close2 != null:
				await _click_control(scout_close2)
				await _settle(3)
				assert_false(is_instance_valid(popup2), "scout Close frees the popup")
				assert_null(menu._scout_popup, "scout Close clears the reopened popup handle")
	var draft_tab := _other_meta_button(menu.body, "faction_tab", CampaignSession.draft_faction())
	assert_not_null(draft_tab, "draft screen has another faction crest tab")
	if draft_tab != null:
		var chosen_tab := str(draft_tab.get_meta("faction_tab"))
		await _click_control(draft_tab)
		await _settle()
		assert_eq(str(CampaignSession.run.get("draft_faction", "")), chosen_tab, "crest tab switches draft faction")
		var offer_views: Array = []
		UiFixture.find_card_views(menu.body, offer_views)
		assert_gt(offer_views.size(), 0, "draft tab shows its offers")
		var before_size: int = CampaignSession.deck_card_count()
		if not offer_views.is_empty():
			await _click_control(offer_views[0])
			await _settle()
			assert_eq(CampaignSession.phase(), "route", "recruiting an offer returns to the route")
			assert_eq(CampaignSession.deck_card_count(), before_size + 1, "recruiting adds one card")
	CampaignSession.finish_battle(true)
	menu._show_draft()
	await _settle()
	var draft_view_deck := _find_button_text(menu.body, "View deck")
	assert_not_null(draft_view_deck, "draft screen offers View deck")
	var deck_before_skip: int = CampaignSession.deck_card_count()
	if draft_view_deck != null:
		await _click_control(draft_view_deck)
		await _settle(3)
		var draft_deck_popup = menu._deck_popup
		assert_true(is_instance_valid(draft_deck_popup) and draft_deck_popup.visible, "draft View deck opens the current deck popup")
		if draft_deck_popup != null and is_instance_valid(draft_deck_popup):
			assert_true(_has_label(draft_deck_popup, "WARBAND  /  CURRENT DECK"))
			var draft_deck_views: Array = []
			UiFixture.find_card_views(draft_deck_popup, draft_deck_views)
			assert_eq(draft_deck_views.size(), deck_before_skip, "draft deck popup shows every deck card")
			var draft_deck_close := _find_button_text(draft_deck_popup, "Close")
			assert_not_null(draft_deck_close, "draft deck popup has Close")
			if draft_deck_close != null:
				await _click_control(draft_deck_close)
				await _settle(3)
				assert_false(is_instance_valid(draft_deck_popup), "draft deck Close frees the popup")
				assert_null(menu._deck_popup, "draft deck Close clears the handle")
	var skip := _find_button_text(menu.body, "Skip recruit")
	assert_not_null(skip, "draft screen offers Skip recruit")
	if skip != null:
		await _click_control(skip)
		await _settle()
		assert_eq(CampaignSession.phase(), "route", "Skip recruit returns to the route")
		assert_eq(CampaignSession.deck_card_count(), deck_before_skip, "Skip recruit leaves the deck unchanged")
		assert_true(_has_label(menu.body, "CAMPAIGN  /  ROUTE"), "route shows after skipping the recruit")
	var camp_node := _camp_node_index()
	assert_gte(camp_node, 0, "campaign data has an inter-act camp node")
	if camp_node >= 0:
		CampaignSession.run["node"] = camp_node
		CampaignSession.run["phase"] = "camp"
		menu._show_route()
		await _settle()
		assert_true(_has_label(menu.body, "INTERLUDE  /  CAMP"), "camp screen opens")
		var camp_view_deck := _find_button_text(menu.body, "View deck")
		assert_not_null(camp_view_deck, "camp screen offers View deck")
		if camp_view_deck != null:
			await _click_control(camp_view_deck)
			await _settle(3)
			var camp_deck_popup = menu._deck_popup
			assert_true(is_instance_valid(camp_deck_popup) and camp_deck_popup.visible, "camp View deck opens the deck popup")
			if camp_deck_popup != null and is_instance_valid(camp_deck_popup):
				var camp_deck_views: Array = []
				UiFixture.find_card_views(camp_deck_popup, camp_deck_views)
				assert_eq(camp_deck_views.size(), CampaignSession.deck_card_count(), "camp deck popup shows every deck card")
				var camp_deck_close := _find_button_text(camp_deck_popup, "Close")
				assert_not_null(camp_deck_close, "camp deck popup has Close")
				if camp_deck_close != null:
					await _click_control(camp_deck_close)
					await _settle(3)
					assert_false(is_instance_valid(camp_deck_popup), "camp deck Close frees the popup")
					assert_null(menu._deck_popup, "camp deck Close clears the handle")
		var recruit := _camp_option_button(menu, CampaignSession.CAMP_OPTION_RECRUIT)
		assert_not_null(recruit, "camp offers a recruit option")
		if recruit != null:
			await _click_control(recruit)
			await _settle()
			assert_eq(CampaignSession.phase(), "draft", "camp recruit opens a bonus draft")
			assert_true(_has_label(menu.body, "CAMP  /  BONUS RECRUIT"))
			var back_camp := _find_button_text(menu.body, "Back to camp")
			assert_not_null(back_camp, "bonus draft offers Back to camp")
			if back_camp != null:
				await _click_control(back_camp)
				await _settle()
				assert_eq(CampaignSession.phase(), "camp", "Back to camp returns to camp")
		var rest_count: int = CampaignSession.camp_rest_removals()
		var rest_heading := "Remove one card from your warband" if rest_count == 1 else "Remove %d cards from your warband" % rest_count
		var rest := _camp_option_button(menu, CampaignSession.CAMP_OPTION_REST)
		assert_not_null(rest, "camp offers its rest option")
		if rest != null:
			await _click_control(rest)
			await _settle()
			assert_eq(CampaignSession.phase(), "remove", "camp rest opens the removal screen")
			assert_true(_has_label(menu.body, rest_heading))
			var back_camp2 := _find_button_text(menu.body, "Back to camp")
			assert_not_null(back_camp2, "camp rest offers Back to camp")
			if back_camp2 != null:
				await _click_control(back_camp2)
				await _settle()
				assert_eq(CampaignSession.phase(), "camp", "leaving rest returns to camp")
		var crystal_boon := _camp_option_button(menu, CampaignSession.CAMP_OPTION_CRYSTAL)
		assert_not_null(crystal_boon, "camp offers a crystal option")
		if crystal_boon != null:
			var bonus_before := CampaignSession.camp_crystal_bonus()
			await _click_control(crystal_boon)
			await _settle()
			assert_eq(CampaignSession.phase(), "route", "camp crystal boon returns to route")
			assert_gt(CampaignSession.camp_crystal_bonus(), bonus_before, "crystal boon raises starting crystals")
	remove_child(menu)
	menu.free()


func test_campaign_pack_build_and_deck_editor_real_clicks() -> void:
	var menu = await _open_menu()
	var new_campaign := _find_button_text(menu, "New campaign")
	assert_not_null(new_campaign)
	if new_campaign == null:
		remove_child(menu)
		menu.free()
		return
	await _click_control(new_campaign)
	await _settle()
	var pack_pill := _find_meta_button(menu.body, "opening_mode", CampaignSession.OPENING_PACK)
	assert_not_null(pack_pill, "faction picker has a Pack draft pill")
	if pack_pill == null:
		remove_child(menu)
		menu.free()
		return
	await _click_control(pack_pill)
	await _settle()
	assert_eq(CampaignSession.opening_mode(), CampaignSession.OPENING_PACK, "Pack draft pill selects pack mode")
	var faction_buttons := _meta_buttons(menu.body, "choose_faction")
	assert_gt(faction_buttons.size(), 0, "pack faction picker offers faction cards")
	if faction_buttons.is_empty():
		remove_child(menu)
		menu.free()
		return
	var faction_button: Button = faction_buttons[0]
	var chosen_faction := str(faction_button.get_meta("choose_faction"))
	await _click_control(faction_button)
	await _settle()
	assert_eq(CampaignSession.phase(), "build", "pack faction pick opens deck build")
	assert_eq(CampaignSession.faction_id(), chosen_faction, "pack build uses the chosen faction")
	assert_true(_has_label(menu.body, "PACK DRAFT  /  BUILD YOUR DECK"))
	var deck_tab := _find_meta_button(menu.body, "deck_tab", "deck")
	assert_not_null(deck_tab, "build screen has Deck and Reserve tabs")
	if deck_tab != null:
		await _click_control(deck_tab)
		await _settle()
		assert_true(_has_label(menu.body, "Your deck is empty. Add cards from the reserve."))
		var empty_views: Array = []
		UiFixture.find_card_views(menu.body, empty_views)
		assert_eq(empty_views.size(), 0)
	var reserve_tab := _find_meta_button(menu.body, "deck_tab", "reserve")
	assert_not_null(reserve_tab)
	if reserve_tab != null:
		await _click_control(reserve_tab)
		await _settle()
	var reserve_views: Array = []
	UiFixture.find_card_views(menu.body, reserve_views)
	assert_eq(reserve_views.size(), CampaignSession.collection_card_count(), "reserve lists all owned pack cards")
	assert_gt(reserve_views.size(), 0, "reserve has cards to move")
	if not reserve_views.is_empty():
		await _click_control(reserve_views[0], MOUSE_BUTTON_RIGHT)
		await _assert_open_detail_and_close(menu, "right-clicking a reserve card opens detail")
	var moved_id := ""
	if not reserve_views.is_empty() and is_instance_valid(reserve_views[0]):
		moved_id = str(reserve_views[0]._data.get("id", ""))
		await _click_control(reserve_views[0])
		await _settle()
		assert_eq(CampaignSession.deck_card_count(), 1, "clicking a reserve card moves it to the deck")
		assert_eq(str(menu.deck_tab), "reserve", "moving a card keeps the reserve tab open")
	var deck_tab2 := _find_meta_button(menu.body, "deck_tab", "deck")
	assert_not_null(deck_tab2, "build screen keeps its Deck tab")
	if deck_tab2 != null and not moved_id.is_empty():
		await _click_control(deck_tab2)
		await _settle()
		assert_not_null(UiFixture.find_card_view_by_id(menu.body, moved_id), "moved card shows in the deck tab")
	var auto_button := _find_button_text(menu.body, "Auto-build")
	assert_not_null(auto_button, "build screen has Auto-build")
	if auto_button != null:
		await _click_control(auto_button)
		await _settle()
		assert_eq(int(CampaignSession.deck_pile_sizes().monsters), CampaignSession.BUILD_DECK_MONSTERS, "Auto-build fills the creature quota")
		assert_eq(int(CampaignSession.deck_pile_sizes().items), CampaignSession.BUILD_DECK_ITEMS, "Auto-build fills the item quota")
		assert_eq(str(menu.deck_tab), "deck")
	var start_button := _find_button_text(menu.body, "Start run")
	assert_not_null(start_button, "build screen has Start run")
	if start_button != null:
		await _click_control(start_button)
		await _settle()
		assert_eq(CampaignSession.phase(), "route", "Start run opens the route")
		assert_true(_has_label(menu.body, str(CampaignSession.warband_name())), "route names the chosen warband")
	var edit_button := _find_button_text(menu.body, "Edit deck")
	assert_not_null(edit_button, "pack route offers Edit deck")
	if edit_button != null:
		await _click_control(edit_button)
		await _settle()
		assert_eq(CampaignSession.phase(), "deck", "Edit deck opens the deck editor")
		assert_true(_has_label(menu.body, "WARBAND  /  DECK EDITOR"))
		var expected_reserve: int = CampaignSession.collection_card_count() - CampaignSession.deck_card_count()
		var editor_views: Array = []
		UiFixture.find_card_views(menu.body, editor_views)
		assert_eq(editor_views.size(), expected_reserve, "deck editor opens on the reserve")
		assert_gt(editor_views.size(), 0, "deck editor has reserve cards to move")
		var before_edit: int = CampaignSession.deck_card_count()
		var added_id := ""
		if not editor_views.is_empty():
			added_id = str(editor_views[0]._data.get("id", ""))
			await _click_control(editor_views[0])
			await _settle()
			assert_eq(CampaignSession.deck_card_count(), before_edit + 1, "editor click moves a reserve card into the deck")
		var deck_tab3 := _find_meta_button(menu.body, "deck_tab", "deck")
		assert_not_null(deck_tab3, "deck editor has a Deck tab")
		if deck_tab3 != null:
			await _click_control(deck_tab3)
			await _settle()
			if not added_id.is_empty():
				assert_not_null(UiFixture.find_card_view_by_id(menu.body, added_id), "editor deck tab shows the moved card")
		var done_button := _find_button_text(menu.body, "Done")
		assert_not_null(done_button, "deck editor has Done")
		if done_button != null:
			await _click_control(done_button)
			await _settle()
			assert_eq(CampaignSession.phase(), "route", "Done closes the deck editor")
			assert_true(_has_label(menu.body, "CAMPAIGN  /  ROUTE"))
	remove_child(menu)
	menu.free()


func test_campaign_new_run_overwrite_confirmation_real_clicks() -> void:
	var faction_ids := _start_two_faction_draft()
	if faction_ids.size() < 2:
		return
	var offers: Array = CampaignSession.run.get("draft", [])
	assert_gt(offers.size(), 0, "setup draft has an offer to recruit")
	if not offers.is_empty():
		CampaignSession.choose_recruit(str(offers[0]))
	assert_eq(CampaignSession.phase(), "route", "setup run reaches the route")
	# The menu consumes this flag when it returns from battle; this test opens
	# the menu fresh, so clear it to land on the home screen.
	CampaignSession.return_to_route = false
	var menu = await _open_menu()
	var new_button := _find_button_text(menu, "New campaign")
	assert_not_null(new_button, "home offers New campaign with an active run")
	assert_not_null(_find_button_text(menu, "Continue campaign"), "home offers Continue campaign with an active run")
	if new_button == null:
		remove_child(menu)
		menu.free()
		return
	await _click_control(new_button)
	await _settle(3)
	var confirm: ConfirmationDialog = menu._new_campaign_confirm
	assert_not_null(confirm, "New campaign with an active run opens confirmation")
	if confirm != null:
		var cancel_button: Button = confirm.get_cancel_button()
		var cancel_clicked: bool = await _click_dialog_cancel(
			cancel_button, "overwrite confirmation has a Cancel button", "Cancel button is visible"
		)
		if cancel_clicked:
			await _settle(3)
			assert_false(is_instance_valid(confirm), "Cancel frees the overwrite confirmation")
			assert_eq(CampaignSession.phase(), "route", "Cancel keeps the active run")
			assert_null(menu._new_campaign_confirm, "Cancel clears the confirmation handle")
	var new_button2 := _find_button_text(menu, "New campaign")
	assert_not_null(new_button2, "New campaign button remains after Cancel")
	if new_button2 != null:
		await _click_control(new_button2)
		await _settle(3)
		var confirm2: ConfirmationDialog = menu._new_campaign_confirm
		assert_not_null(confirm2, "overwrite confirmation reopens")
		if confirm2 != null:
			var ok_button: Button = confirm2.get_ok_button()
			assert_not_null(ok_button, "overwrite confirmation has an OK button")
			if ok_button != null:
				assert_true(ok_button.is_visible_in_tree(), "OK button is visible")
				await _click_control(ok_button)
				await _settle(3)
				assert_false(is_instance_valid(confirm2), "OK frees the overwrite confirmation")
				assert_null(menu._new_campaign_confirm, "OK clears the confirmation handle")
				assert_eq(CampaignSession.phase(), "faction", "OK starts a new run at faction pick")
				assert_true(_has_label(menu.body, "Pick your first faction"), "menu shows the new faction picker")
	remove_child(menu)
	menu.free()


func test_long_detail_popup_real_wheel_scroll_and_close() -> void:
	var host := Control.new()
	host.position = Vector2.ZERO
	host.size = Vector2(1600, 900)
	add_child(host)
	await _settle()
	var powers: Array = []
	var keywords: Array = KeywordSymbols.KEYWORDS.keys()
	for index in range(mini(10, keywords.size())):
		powers.append({"name": str(keywords[index]), "value": 1})
	var long_card := {
		"id": "smoke_long",
		"name": "Long Scroll",
		"type": "monster",
		"hp": 5,
		"quality": "normal",
		"kind_list": [],
		"lore": "A long list of keyword rules that makes the detail popup scroll.",
		"power_list": powers,
	}
	var popup = CardDetailPopup.open(host, long_card)
	await _settle()
	assert_gt(popup.size.y, 100, "long detail popup opens readable")
	var close_button := _find_button_text(popup, "Close")
	assert_not_null(close_button, "long detail popup has a Close button")
	if close_button != null:
		var scroll: ScrollContainer = null
		var node := close_button.get_parent()
		while node != null:
			if node is ScrollContainer:
				scroll = node
				break
			node = node.get_parent()
		assert_not_null(scroll, "long detail content scrolls")
		if scroll != null:
			var view_rect := scroll.get_global_rect()
			assert_gt(close_button.get_global_rect().position.y, view_rect.end.y, "Close starts below the visible scroll area")
			await _scroll_into_view(close_button)
			assert_true(
				close_button.get_global_rect().position.y < scroll.get_global_rect().end.y,
				"mouse wheel scroll brings Close into view")
			await _click_control(close_button)
			await _settle()
			assert_false(is_instance_valid(popup), "Close after wheel scroll frees the detail popup")
	remove_child(host)
	host.free()


func test_battle_result_overlay_real_clicks() -> void:
	seed(12345)
	CampaignSession.battle_active = false
	var main := BattleStub.new()
	add_child(main)
	await _settle()
	main.position = Vector2.ZERO
	main.size = Vector2(1600, 900)
	UiFixture.pause_battle_playback(main)
	await _settle()
	main.engine.is_over = true
	main.engine.win_user_id = main.engine.own.user_id
	main._playback_finished()
	await _settle(3)
	var overlay = main._result_overlay
	assert_not_null(overlay, "victory opens the result overlay")
	if overlay != null and is_instance_valid(overlay):
		assert_eq(overlay.primary_button.text, "Rematch")
		await _click_control(overlay.menu_button)
		assert_eq(main.left_to, ["res://scenes/menu.tscn"], "Main menu button requests the menu scene")
		await _click_control(overlay.primary_button)
		await _settle(3)
		assert_false(main.result_shown, "Rematch resets the result overlay")
		assert_null(main._result_overlay)
		assert_false(main.engine.is_over, "Rematch starts a new battle")
	main.presenter.pause_playback()
	await _settle()
	remove_child(main)
	main.free()


# dup-ok: keyboard smoke tests share the standard menu setup and key press block
func test_campaign_menu_keyboard_navigation_and_defeat_retry_enter() -> void:
	var menu = await _open_menu()
	assert_eq(_focus_label(menu), "New campaign", "home focuses its primary action")
	await _press_key(KEY_ENTER)
	assert_eq(CampaignSession.phase(), "faction", "Enter starts a new campaign from home")
	assert_true(_has_label(menu.body, "Pick your first faction"), "Enter opens the faction picker")
	var faction_buttons := _meta_buttons(menu.body, "choose_faction")
	assert_gte(faction_buttons.size(), 2, "faction picker offers multiple factions")
	if faction_buttons.size() < 2:
		remove_child(menu)
		menu.free()
		return
	var first_id := str(faction_buttons[0].get_meta("choose_faction"))
	var second_id := str(faction_buttons[1].get_meta("choose_faction"))
	assert_eq(_focus_meta(menu, "choose_faction"), first_id, "first faction action takes focus")
	menu.get_viewport().gui_release_focus()
	await _press_key(KEY_ENTER)
	assert_false(CampaignSession.awaiting_second_faction(), "Enter without focus does not pick a faction for you")
	assert_eq(_focus_meta(menu, "choose_faction"), first_id, "Enter without focus shows the focus ring on non-primary screens")
	await _press_key(KEY_RIGHT)
	assert_eq(_focus_meta(menu, "choose_faction"), second_id, "Right moves focus to the next faction")
	await _press_key(KEY_LEFT)
	assert_eq(_focus_meta(menu, "choose_faction"), first_id, "Left moves focus back")
	await _press_key(KEY_TAB)
	assert_eq(_focus_meta(menu, "choose_faction"), second_id, "Tab moves focus forward")
	await _press_key(KEY_TAB, true)
	assert_eq(_focus_meta(menu, "choose_faction"), first_id, "Shift+Tab moves focus back")
	await _press_key(KEY_DOWN)
	assert_eq(_focus_meta(menu, "choose_faction"), second_id, "Down moves focus forward")
	await _press_key(KEY_UP)
	assert_eq(_focus_meta(menu, "choose_faction"), first_id, "Up moves focus back")
	await _press_key(KEY_ENTER)
	assert_true(CampaignSession.awaiting_second_faction(), "Enter picks the focused faction")
	assert_true(_has_label(menu.body, "Pick your second faction"), "second faction picker opens")
	var partner := _focus_meta(menu, "choose_faction")
	assert_false(partner.is_empty(), "partner picker focuses a faction action")
	assert_ne(partner, first_id, "partner picker skips the first faction")
	await _press_key(KEY_TAB)
	var next_partner := _focus_meta(menu, "choose_faction")
	assert_ne(next_partner, partner, "Tab moves to another partner faction")
	await _press_key(KEY_ENTER)
	assert_eq(CampaignSession.phase(), "route", "Enter picks the partner and opens the route")
	assert_true(_has_label(menu.body, "CAMPAIGN  /  ROUTE"), "route screen shows after partner pick")
	assert_eq(_focus_label(menu), "Enter encounter", "route screen focuses Enter encounter")
	await _press_key(KEY_RIGHT)
	assert_eq(_focus_label(menu), "Main menu", "Right moves from Enter encounter to Main menu")
	await _press_key(KEY_LEFT)
	assert_eq(_focus_label(menu), "Enter encounter", "Left returns focus to Enter encounter")
	await _press_key(KEY_LEFT)
	await _press_key(KEY_LEFT)
	assert_eq(_focus_label(menu), "View deck", "Left reaches View deck through Edit deck")
	await _press_key(KEY_ENTER)
	await _settle(3)
	var deck_popup = menu._deck_popup
	assert_true(is_instance_valid(deck_popup) and deck_popup.visible, "Enter opens the View deck popup")
	if deck_popup != null and is_instance_valid(deck_popup):
		var deck_close := _find_button_text(deck_popup, "Close")
		assert_not_null(deck_close, "deck popup has a Close button")
		assert_eq(deck_popup.gui_get_focus_owner(), deck_close, "deck popup focuses Close")
		await _press_key(KEY_DOWN)
		assert_true(is_instance_valid(deck_popup) and deck_popup.visible, "menu keys stay out of an open popup")
		assert_eq(deck_popup.gui_get_focus_owner(), deck_close, "popup keeps focus while open")
		await _press_key(KEY_ENTER, false, deck_popup)
		await _settle(2)
		assert_false(is_instance_valid(deck_popup), "Enter closes the deck popup")
		assert_null(menu._deck_popup, "deck popup handle clears after keyboard close")
	assert_eq(_focus_label(menu), "Enter encounter", "closing the popup restores route focus")
	menu.get_viewport().gui_release_focus()
	await _press_key(KEY_ENTER)
	assert_eq(menu.launches, 1, "Enter with no focus still starts the route encounter")
	CampaignSession.finish_battle(false, 3)
	assert_eq(CampaignSession.phase(), "failed", "a lost battle marks the run failed")
	remove_child(menu)
	menu.free()
	var failed_menu = await _open_menu()
	assert_true(_has_label(failed_menu.body, "RUN ENDED"), "returning after a defeat shows the run-end screen")
	assert_eq(_focus_label(failed_menu), "Retry encounter", "run-end screen focuses Retry encounter")
	await _press_key(KEY_ENTER)
	assert_eq(CampaignSession.phase(), "route", "Enter retries the failed encounter")
	assert_true(_has_label(failed_menu.body, "CAMPAIGN  /  ROUTE"), "retry returns to the route screen")
	assert_eq(_focus_label(failed_menu), "Enter encounter", "route focuses Enter encounter after retry")
	await _press_key(KEY_ENTER)
	assert_eq(failed_menu.launches, 1, "Enter starts the encounter after a defeat retry")
	CampaignSession.finish_battle(false, 2)
	failed_menu._show_route()
	await _settle()
	var retry_button := _find_button_text(failed_menu.body, "Retry encounter")
	assert_not_null(retry_button, "run-end screen shows Retry encounter")
	if retry_button != null:
		await _click_control(retry_button)
		await _settle()
		assert_eq(CampaignSession.phase(), "route", "clicking Retry encounter returns to the route")
		var enter_button := _find_button_text(failed_menu.body, "Enter encounter")
		assert_not_null(enter_button, "route shows Enter encounter after a click retry")

		if enter_button != null:
			await _click_control(enter_button)
			assert_eq(failed_menu.launches, 2, "clicking Enter encounter starts the encounter after a retry")
	# Regression: pressing Enter after a mouse Retry must work on the first try.
	CampaignSession.finish_battle(false, 2)
	failed_menu._show_route()
	await _settle()
	retry_button = _find_button_text(failed_menu.body, "Retry encounter")
	assert_not_null(retry_button, "run-end screen shows Retry encounter again")
	if retry_button != null:
		await _click_control(retry_button)
		await _settle(2)
		assert_eq(CampaignSession.phase(), "route", "clicking Retry returns to the route")
		assert_eq(_focus_label(failed_menu), "Enter encounter", "click retry restores route focus")
		await _press_key(KEY_ENTER)
		assert_eq(failed_menu.launches, 3, "Enter starts the encounter right after a click retry")
	remove_child(failed_menu)
	failed_menu.free()



func test_card_detail_popup_keyboard_focus_and_enter_closes() -> void:
	var host := Control.new()
	host.position = Vector2.ZERO
	host.size = Vector2(1600, 900)
	add_child(host)
	await _settle()
	var card := {
		"id": "kb_detail_test", "name": "Keyboard Test", "type": "monster",
		"cost": 1, "hp": 2, "quality": "normal", "kind_list": ["war"],
		"description": "A test card.", "power_list": [],
	}
	var popup = CardDetailPopup.open(host, card)
	await _settle(3)
	assert_true(is_instance_valid(popup) and popup.visible, "card detail popup opens")
	if popup != null and is_instance_valid(popup):
		var close := _find_button_text(popup, "Close")
		assert_not_null(close, "card detail popup has a Close button")
		assert_eq(popup.gui_get_focus_owner(), close, "card detail popup focuses Close")
		await _press_key(KEY_ENTER, false, popup)
		await _settle(2)
		assert_false(is_instance_valid(popup), "Enter closes the card detail popup")
	remove_child(host)
	host.free()


func test_campaign_draft_keyboard_card_focus_and_recruit() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("nature")
	CampaignSession.finish_battle(true)
	assert_eq(CampaignSession.phase(), "draft", "first victory opens the recruit draft")
	CampaignSession.choose_draft_faction("chaos")
	assert_eq(CampaignSession.phase(), "draft", "choosing a draft faction shows its offers")
	var menu = await _open_menu()
	menu._show_draft()
	await _settle(2)
	var owner: Control = menu.get_viewport().gui_get_focus_owner()
	assert_true(owner is CardView, "draft screen focuses a recruit card")
	assert_false(owner is CardView and bool(owner.get_meta("nav_primary", false)), "draft card focus does not auto-recruit")
	if owner is CardView:
		assert_true(bool(owner.get_meta("nav_default", false)), "first offer is the draft screen default")
		assert_eq(owner.focus_mode, Control.FOCUS_ALL, "draft offer accepts keyboard focus")
		assert_true(owner._focus_ring != null and owner._focus_ring.visible, "focused draft offer shows its focus ring")
		var offer_id := str(owner._data.get("id", ""))
		assert_true(CampaignSession.run.draft.has(offer_id), "focused draft offer is one of the offered cards")
		var before_size: int = CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size()
		await _press_key(KEY_ENTER)
		await _settle(2)
		assert_eq(CampaignSession.phase(), "route", "Enter recruits the focused card")
		assert_eq(CampaignSession.run.deck.monsters.size() + CampaignSession.run.deck.items.size(), before_size + 1, "Enter adds the offer to the deck")
		assert_eq(_focus_label(menu), "Enter encounter", "route focuses Enter encounter after recruiting")
	remove_child(menu)
	menu.free()


func test_campaign_explorer_focus_kept_after_keyboard_rebuild() -> void:
	var menu = await _open_menu()
	menu._open_card_explorer()
	await _settle(2)
	var owner: Control = menu.get_viewport().gui_get_focus_owner()
	assert_true(owner is CardView, "explorer starts on its first card tile")
	var filters := _meta_buttons(menu.body, "explorer_filter")
	assert_gte(filters.size(), 2, "explorer shows filter pills")
	if filters.size() >= 2:
		var target := filters[1] as Button
		var filter_key := str(target.get_meta("explorer_filter"))
		target.grab_focus()
		await _settle()
		assert_eq(menu.get_viewport().gui_get_focus_owner(), target, "filter pill takes focus")
		await _press_key(KEY_ENTER)
		await _settle(2)
		assert_eq(menu.explorer_filter, filter_key, "Enter applies the focused filter")
		assert_eq(_focus_meta(menu, "focus_key"), "explorer_filter:" + filter_key, "filter keeps focus after the screen rebuild")
		await _press_key(KEY_RIGHT)
		var moved_key := _focus_meta(menu, "focus_key")
		assert_ne(moved_key, "explorer_filter:" + filter_key, "Right moves focus to another filter or sort pill")
	remove_child(menu)
	menu.free()


# dup-ok: keyboard smoke tests share the standard overlay setup and key press block
func test_battle_result_overlay_keyboard_navigation_and_enter() -> void:
	seed(12345)
	CampaignSession.battle_active = false
	var main := BattleStub.new()
	add_child(main)
	await _settle()
	main.position = Vector2.ZERO
	main.size = Vector2(1600, 900)
	UiFixture.pause_battle_playback(main)
	await _settle()
	main.engine.is_over = true
	main.engine.win_user_id = main.engine.own.user_id
	main._playback_finished()
	await _settle(4)
	var overlay = main._result_overlay
	assert_not_null(overlay, "victory opens the result overlay")
	if overlay != null and is_instance_valid(overlay):
		assert_eq(main.get_viewport().gui_get_focus_owner(), overlay.primary_button, "result overlay focuses its primary action")
		await _press_key(KEY_DOWN)
		assert_eq(main.get_viewport().gui_get_focus_owner(), overlay.menu_button, "Down moves focus to Main menu")
		await _press_key(KEY_UP)
		assert_eq(main.get_viewport().gui_get_focus_owner(), overlay.primary_button, "Up moves focus back to the primary action")
		await _press_key(KEY_TAB)
		assert_eq(main.get_viewport().gui_get_focus_owner(), overlay.menu_button, "Tab cycles focus")
		await _press_key(KEY_TAB, true)
		assert_eq(main.get_viewport().gui_get_focus_owner(), overlay.primary_button, "Shift+Tab cycles focus back")
		await _press_key(KEY_RIGHT)
		assert_eq(main.get_viewport().gui_get_focus_owner(), overlay.menu_button, "Right moves focus")
		await _press_key(KEY_LEFT)
		assert_eq(main.get_viewport().gui_get_focus_owner(), overlay.primary_button, "Left moves focus back")
		await _press_key(KEY_SPACE)
		assert_true(main.result_shown, "Space does not confirm the result overlay")
		assert_true(is_instance_valid(overlay) and overlay.visible, "result overlay stays open after Space")
		await _press_key(KEY_ENTER)
		await _settle(3)
		assert_false(main.result_shown, "Enter on the primary action starts a rematch")
		assert_null(main._result_overlay, "rematch removes the result overlay")
	main.presenter.pause_playback()
	main.engine.is_over = true
	main.engine.win_user_id = main.engine.own.user_id
	main._playback_finished()
	await _settle(4)
	var overlay2 = main._result_overlay
	assert_not_null(overlay2, "second result overlay opens")
	if overlay2 != null and is_instance_valid(overlay2):
		await _press_key(KEY_DOWN)
		assert_eq(main.get_viewport().gui_get_focus_owner(), overlay2.menu_button, "Down focuses Main menu on the reopened overlay")
		await _press_key(KEY_ENTER)
		assert_eq(main.left_to, ["res://scenes/menu.tscn"], "Enter on Main menu leaves to the menu scene")
	main.presenter.pause_playback()
	await _settle()
	remove_child(main)
	main.free()


# dup-ok: smoke tests share the standard navigation and click assertion block
func test_popup_close_does_not_swallow_next_real_click() -> void:
	CampaignSession.new_run()
	CampaignSession.choose_faction("war")
	var menu = await _open_menu()
	menu._show_route()
	await _settle(3)
	var view_deck := _find_button_text(menu.body, "View deck")
	assert_not_null(view_deck)
	await _click_control(view_deck)
	await _settle(3)
	var deck_popup = menu._deck_popup
	assert_true(is_instance_valid(deck_popup) and deck_popup.visible, "View deck opens the popup")
	if deck_popup != null and is_instance_valid(deck_popup):
		var close := _find_button_text(deck_popup, "Close")
		assert_not_null(close)
		await _click_control(close)
		await _settle(2)
		assert_false(is_instance_valid(deck_popup), "Close frees the deck popup")
	var enter_button := _find_button_text(menu.body, "Enter encounter")
	assert_not_null(enter_button)
	await _click_control(enter_button)
	assert_eq(menu.launches, 1, "first click after closing the deck popup reaches Enter encounter")
	var scout_views: Array = []
	UiFixture.find_card_views(menu.body, scout_views)
	assert_gt(scout_views.size(), 0, "route shows scout cards")
	if not scout_views.is_empty():
		await _click_control(scout_views[0])
		await _settle(3)
		await _assert_open_detail_and_close(menu, "scout card opens detail")
	await _click_control(_find_button_text(menu.body, "View deck"))
	await _settle(3)
	assert_true(is_instance_valid(menu._deck_popup) and menu._deck_popup.visible, "first click after detail close opens View deck")
	menu._dismiss_deck_popup()
	await _settle(2)
	await _click_control(_find_button_text(menu.body, "Edit deck"))
	await _settle(2)
	assert_eq(CampaignSession.phase(), "deck", "first click after dismissing a popup opens Edit deck")
	remove_child(menu)
	menu.free()


# dup-ok: battle smoke tests share the standard deploy setup and click block
func test_hand_slot_clears_before_deploy_animation_ends() -> void:
	var main = await _open_battle_ready(self)
	var pick: Array = _playable_hand_monster(main)
	var hand_index := int(pick[0])
	var target_pos := int(pick[1])
	assert_gte(hand_index, 0, "training hand offers a playable monster")
	if hand_index < 0:
		remove_child(main)
		main.free()
		return
	var hand_button: CardView = main.hand_buttons[hand_index]
	var played = main.presenter.hand_cards["player"][hand_index]
	assert_true(played is Dictionary and not played.is_empty())
	await _click_control(hand_button)
	assert_eq(main.selected, hand_index)
	main.presenter.speed = 6.0
	await _click_control(main.frames["player"][target_pos])
	assert_eq(main.selected, -1, "accepted play clears selection")
	assert_not_null(main.engine.own.get_battle_card(target_pos), "clicked slot holds the deployed monster")
	assert_true(main.presenter.busy, "deploy animation is still playing")
	var slot_card = main.presenter.hand_cards["player"][hand_index]
	var played_uid := str(played.get("uid", ""))
	if slot_card is Dictionary and not slot_card.is_empty():
		assert_ne(str(slot_card.get("uid", "")), played_uid, "played card leaves the hand slot before the animation ends")
	else:
		assert_true(slot_card == null or slot_card.is_empty(), "hand slot is cleared during the deploy animation")
	main.presenter.pause_playback()
	remove_child(main)
	if main.presenter != null and is_instance_valid(main.presenter):
		main.presenter.free()
	main.free()
