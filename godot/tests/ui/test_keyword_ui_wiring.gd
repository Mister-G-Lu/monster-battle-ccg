extends GutTest

## Integration-level wiring for the keyword detail popup: the battle hand and
## the campaign draft both open the popup, and the popup is freed when the
## screen is rebuilt.

const Main = preload("res://scripts/main.gd")
const CampaignMenu = preload("res://scripts/ui/campaign/campaign_menu.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const CampaignFixture = preload("res://tests/support/campaign_support.gd")
const Fixture = preload("res://tests/support/support.gd")
const UiFixture = preload("res://tests/support/ui_support.gd")
const Model = preload("res://scripts/core/battle_model.gd")

var _saved_campaign: Dictionary = {}


func before_each() -> void:
	_saved_campaign = CampaignFixture.snapshot()


func after_each() -> void:
	CampaignFixture.restore(_saved_campaign)
	UIFactory._dark_theme = null


func _find_card_view(node: Node) -> CardView:
	if node is CardView:
		return node
	for child in node.get_children():
		var found := _find_card_view(child)
		if found != null:
			return found
	return null


func _player_monster_ids(count: int) -> Array:
	var ids: Array = []
	for id in CampaignSession.cards:
		var card: Dictionary = CampaignSession.cards[id]
		if str(card.get("pool", "")) == "player" and str(card.get("type", "")) == "monster":
			ids.append(str(id))
			if ids.size() >= count:
				break
	return ids


func _has_accept_dialog(node: Node) -> bool:
	for child in node.get_children():
		if child is AcceptDialog:
			return true
	return false


func _has_label_containing(node: Node, needle: String) -> bool:
	for child in node.get_children():
		if child is Label and (child as Label).text.contains(needle):
			return true
	return false


func _has_label_deep(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	for child in node.get_children():
		if _has_label_deep(child, needle):
			return true
	return false


func _has_hint(node: Node) -> bool:
	for child in node.get_children():
		if child is Label and (child as Label).text.contains("Right-click a card"):
			return true
	return false


func _find_confirmation_dialog(node: Node) -> ConfirmationDialog:
	for child in node.get_children():
		if child is ConfirmationDialog:
			return child
	return null


func _close_enemy_detail(enemy_unit, message: String) -> void:
	enemy_unit._detail_popup.hide()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(enemy_unit._detail_popup, message)


func _click_at(at: Vector2, button_index: int = MOUSE_BUTTON_LEFT) -> void:
	# dup-ok: real input click helper repeats the smoke suite event sequence
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	get_viewport().push_input(motion, true)
	await get_tree().process_frame
	var down := InputEventMouseButton.new()
	down.button_index = button_index
	down.pressed = true
	down.position = at
	down.global_position = at
	get_viewport().push_input(down, true)
	await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = button_index
	up.pressed = false
	up.position = at
	up.global_position = at
	get_viewport().push_input(up, true)
	await get_tree().process_frame
	await get_tree().process_frame




func test_training_battle_battle_log_starts_hidden_and_toggles() -> void:
	var main = await UiFixture.open_training_battle(self)
	assert_not_null(main.log_box, "main layout must host the battle log widget")
	assert_true(main.log_box.get_parent() is PanelContainer)
	assert_not_null(main.log_host, "main layout must host the battle log panel")
	assert_false(main.log_host.visible, "battle log starts hidden")
	assert_not_null(main.log_button, "battle has a log toggle button")
	assert_eq(main.log_button.text, "SHOW LOG")
	assert_eq(main.presenter.log_box, main.log_box)
	main.presenter.battle_log.line("log probe")
	assert_true(_has_label_containing(main.log_box, "log probe"), "hidden log still records lines")
	main.log_button.pressed.emit()
	assert_true(main.log_host.visible, "log button shows the battle log")
	assert_eq(main.log_button.text, "HIDE LOG")
	main.log_button.pressed.emit()
	assert_false(main.log_host.visible, "log button hides the battle log again")
	assert_eq(main.log_button.text, "SHOW LOG")
	main.log_button.pressed.emit()
	main._start_battle()
	assert_false(main.log_host.visible, "a new battle hides the battle log")
	assert_eq(main.log_button.text, "SHOW LOG")
	main.presenter.battle_log.clear()
	assert_eq(main.log_box.get_child_count(), 0, "BattleLog.clear removes every line")
	remove_child(main)
	main.free()


func test_deployed_unit_clicks_open_full_detail_for_both_sides() -> void:
	var main = await UiFixture.open_framed_training_battle(self)
	var board = main.presenter.board_view
	var enemy_def: Dictionary = main.cards.get("140013", {})
	var player_def: Dictionary = main.cards.get("110011", {})
	assert_false(enemy_def.is_empty(), "training enemy card exists")
	assert_false(player_def.is_empty(), "training player card exists")
	var enemy_card: Dictionary = main.engine._make_card_instance(enemy_def, "enemy_inspect", "enemy")
	enemy_card["uid"] = "enemy_inspect"
	var item := {
		"name": "Moss Cloak", "type": "armor", "hp": 2, "tint": "#58c78a",
		"kind_list": ["nature"], "power_list": [{"name": "thorns", "value": 1}],
	}
	var enemy_unit = board.spawn_unit("enemy", 0, enemy_card, 4, 2, item)
	enemy_unit.set_statuses({"diseased": {"round": 2, "value": 1}})
	var player_card: Dictionary = main.engine._make_card_instance(player_def, "player_inspect", "player")
	player_card["uid"] = "player_inspect"
	var player_unit = board.spawn_unit("player", 1, player_card, 3, 0, null)
	await get_tree().process_frame
	var enemy_center: Vector2 = enemy_unit.get_global_rect().get_center()
	var player_center: Vector2 = player_unit.get_global_rect().get_center()
	# A real click on the enemy card body opens the same full detail as its ? button.
	main.selected = -1
	await _click_at(enemy_center)
	var enemy_popup = enemy_unit._detail_popup
	assert_not_null(enemy_popup, "clicking an enemy card opens its detail popup")
	assert_true(enemy_popup.visible)
	assert_true(_has_label_deep(enemy_popup, str(enemy_def.get("name", ""))))
	assert_true(_has_label_deep(enemy_popup, "HP 4 / %d" % int(enemy_card.get("hp", 1))), "enemy detail shows current and max HP")
	assert_true(_has_label_deep(enemy_popup, "Armor 2"), "enemy detail shows armor")
	assert_true(_has_label_deep(enemy_popup, "Item: Moss Cloak"), "enemy detail names its equipment")
	assert_eq(enemy_popup._keyword_rows.size(), 3, "enemy detail merges monster and item keywords")
	assert_eq(enemy_popup._status_rows.size(), 1, "enemy detail lists active statuses")
	# Closing a unit popup frees it and clears the unit handle; a real right-click
	# reopens it even while a hand monster is selected, without playing the card.
	enemy_popup.hide()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(enemy_popup), "closing a unit popup frees it")
	assert_null(enemy_unit._detail_popup, "closing a unit popup clears the unit handle")
	var monster_index := -1
	for index in range(4):
		var hand_card = main.presenter.hand_cards["player"][index]
		if hand_card is Dictionary and str(hand_card.get("type", "")) == "monster":
			monster_index = index
			break
	assert_gte(monster_index, 0, "training hand has a monster")
	main.selected = monster_index
	await _click_at(enemy_center, MOUSE_BUTTON_RIGHT)
	assert_not_null(enemy_unit._detail_popup, "right-clicking an enemy card opens its detail popup")
	assert_true(is_instance_valid(enemy_unit._detail_popup) and enemy_unit._detail_popup.visible)
	assert_eq(main.selected, monster_index, "right-click inspection keeps the selected hand card")
	# Close the large detail popup, then a real click on an own deployed card
	# opens the same full detail.
	await _close_enemy_detail(enemy_unit, "closing the enemy detail clears its handle")
	main.selected = -1
	await _click_at(player_center)
	assert_not_null(player_unit._detail_popup, "clicking an own card opens its detail popup")
	assert_true(is_instance_valid(player_unit._detail_popup) and player_unit._detail_popup.visible)
	assert_true(_has_label_deep(player_unit._detail_popup, "HP 3 / %d" % int(player_card.get("hp", 1))))
	# With a hand monster selected, a real slot click still routes to targeting.
	player_unit._detail_popup.hide()
	await get_tree().process_frame
	await get_tree().process_frame
	main.selected = monster_index
	main.show_action_errors = false
	await _click_at(enemy_center)
	assert_null(enemy_unit._detail_popup, "targeting click does not open unit detail")
	assert_eq(main.selected, monster_index, "targeting keeps the selected hand card")
	# A real click on an empty slot does nothing.
	main.selected = -1
	await _click_at(main.frames["enemy"][2].get_global_rect().get_center())
	assert_null(enemy_unit._detail_popup, "clicking an empty slot does not open unit detail")
	# Armed sacrifice left-clicks do not inspect; right-click still inspects.
	main.sacrifice_armed = true
	await _click_at(player_center)
	assert_null(player_unit._detail_popup, "sacrifice click does not open unit detail")
	assert_true(main.sacrifice_armed, "failed slot sacrifice keeps sacrifice mode armed")
	await _click_at(enemy_center, MOUSE_BUTTON_RIGHT)
	assert_not_null(enemy_unit._detail_popup, "right-click still inspects during armed sacrifice")
	assert_true(is_instance_valid(enemy_unit._detail_popup) and enemy_unit._detail_popup.visible)
	assert_true(main.sacrifice_armed, "right-click keeps sacrifice mode armed")
	main.sacrifice_armed = false
	await _close_enemy_detail(enemy_unit, "closed popup clears the enemy handle")
	# Input-locked unit clicks still open detail for inspection during playback.
	main.presenter.busy = true
	main.selected = -1
	await _click_at(enemy_center)
	assert_not_null(enemy_unit._detail_popup, "locked body click opens unit detail")
	assert_true(is_instance_valid(enemy_unit._detail_popup) and enemy_unit._detail_popup.visible)
	# A missed hide signal leaves a freed unit handle; inspection must still open.
	enemy_unit._detail_popup.free()
	await get_tree().process_frame
	enemy_unit.show_detail()
	assert_true(is_instance_valid(enemy_unit._detail_popup) and enemy_unit._detail_popup.visible, "stale freed unit popup handle does not block detail")
	main.presenter.busy = false
	remove_child(main)
	main.free()


func test_main_hand_inspect_and_detail_popup_lifecycle() -> void:
	var main = await UiFixture.open_training_battle(self)
	assert_gt(main.hand_buttons.size(), 0, "training battle should fill the hand")
	var view: CardView = main.hand_buttons[0]
	view.inspect_requested.emit(view._data)
	var first_popup = main._detail_popup
	assert_not_null(first_popup)
	assert_true(first_popup.visible)
	# Opening another card replaces the popup and frees the old one.
	var second_view: CardView = main.hand_buttons[mini(1, main.hand_buttons.size() - 1)]
	second_view.inspect_requested.emit(second_view._data)
	var second_popup = main._detail_popup
	assert_not_null(second_popup)
	assert_ne(second_popup, first_popup)
	assert_true(second_popup.visible)
	await get_tree().process_frame
	assert_false(is_instance_valid(first_popup), "old popup is freed")
	# An empty card is ignored and leaves the current popup open.
	main._show_card_detail({})
	assert_true(main._detail_popup.visible)
	# The settings button opens the shared settings dialog.
	main._open_settings()
	assert_true(_has_accept_dialog(main), "settings dialog opens from battle")
	# Starting a new battle closes the old popup.
	main._start_battle()
	assert_eq(main._detail_popup, null)
	await get_tree().process_frame
	assert_false(is_instance_valid(second_popup), "battle restart frees the popup")
	remove_child(main)
	main.free()


func _assert_snakecharmer_detail_cycle(host, at: Vector2, snake_card: Dictionary) -> void:
	await _click_at(at, MOUSE_BUTTON_RIGHT)
	var first = host._detail_popup
	assert_true(is_instance_valid(first) and first.visible, "right-clicking Snakecharmer opens detail")
	assert_true(_has_label_deep(first, "Snakecharmer"))
	first.hide()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(first), "closed popup frees itself")
	assert_null(host._detail_popup, "closing the popup clears the owner handle")
	await _click_at(at, MOUSE_BUTTON_RIGHT)
	var reopened = host._detail_popup
	assert_true(is_instance_valid(reopened) and reopened.visible, "right-clicking Snakecharmer again reopens detail")
	assert_true(_has_label_deep(reopened, "Snakecharmer"))
	# A missed hide signal leaves a freed handle; inspection must still open.
	reopened.free()
	await get_tree().process_frame
	host._show_card_detail(snake_card)
	assert_true(is_instance_valid(host._detail_popup) and host._detail_popup.visible, "stale freed handle does not block detail")
	assert_true(_has_label_deep(host._detail_popup, "Snakecharmer"))


func test_right_clicking_hand_snakecharmer_survives_popup_close_and_stale_handle() -> void:
	var main = await UiFixture.open_framed_training_battle(self)
	assert_true(main.cards.has("130041"), "Snakecharmer card exists")
	var snake: Dictionary = main.engine._make_card_instance(main.cards["130041"], "snake_hand", "player")
	main.engine.own.set_hand_card(0, snake)
	main.engine.own.cur_crystal = maxi(int(main.engine.own.cur_crystal), 3)
	main.presenter.hud.set_hand("player", 0, snake)
	main._render_ui(true)
	await get_tree().process_frame
	var view: CardView = main.hand_buttons[0]
	assert_eq(str(view._data.get("id", "")), "130041", "hand slot 0 shows Snakecharmer")
	var center: Vector2 = view.get_global_rect().get_center()
	await _assert_snakecharmer_detail_cycle(main, center, main.cards["130041"])
	# A live popup is still replaced cleanly when another card is opened.
	main._show_card_detail(main.engine._make_card_instance(main.cards["130042"], "snake_enemy", "enemy"))
	assert_true(is_instance_valid(main._detail_popup) and main._detail_popup.visible)
	main._detail_popup.hide()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(main._detail_popup, "closed replacement popup clears main's handle")
	remove_child(main)
	main.free()


func test_right_clicking_campaign_snakecharmer_survives_popup_close_and_stale_handle() -> void:
	assert_true(CampaignSession.cards.has("130041"), "campaign cards include Snakecharmer")
	CampaignSession.return_to_route = false
	CampaignSession.run = {
		"version": 1,
		"seed": 1,
		"node": 1,
		"phase": "draft",
		"faction": "balance",
		"deck": {"monsters": [], "items": []},
		"draft": ["130041", "130042", "130043"],
		"draft_faction": "balance",
	}
	var menu = CampaignMenu.new()
	add_child(menu)
	menu.position = Vector2.ZERO
	menu.size = Vector2(1600, 900)
	await get_tree().process_frame
	await get_tree().process_frame
	menu._show_draft()
	await get_tree().process_frame
	await get_tree().process_frame
	var view := UiFixture.find_card_view_by_id(menu.body, "130041")
	assert_not_null(view, "draft shows the Snakecharmer offer")
	if view == null:
		remove_child(menu)
		menu.free()
		return
	var center: Vector2 = view.get_global_rect().get_center()
	await _assert_snakecharmer_detail_cycle(menu, center, CampaignSession.cards["130041"])
	menu._clear()
	await get_tree().process_frame
	assert_eq(menu._detail_popup, null)
	remove_child(menu)
	menu.free()


func test_equipping_over_an_item_confirms_before_replacing() -> void:
	var main = await UiFixture.open_training_battle(self)
	# Stop the opening animation so the test can set up an item-over-item play.
	UiFixture.pause_battle_playback(main)
	main.presenter.speed = 0.05
	var engine = main.engine
	var slot = Model.Slot.new()
	slot.actor = engine.own
	slot.pos = 0
	slot.set_monster(engine._make_card_instance(main.cards["110011"], "m_test", "player"))
	slot.set_item(engine._make_card_instance(main.cards["21001"], "old_item", "player"))
	engine.own.battle_slot[0] = slot
	var new_item: Dictionary = engine._make_card_instance(main.cards["21002"], "new_item", "player")
	engine.own.set_hand_card(0, new_item)
	engine.own.cur_crystal = 9
	engine.emitted.clear()
	assert_null(main._item_being_replaced(null, "player", 0))
	assert_null(main._item_being_replaced({"type": "monster"}, "player", 0))
	assert_null(main._item_being_replaced(new_item, "enemy", 0))
	assert_null(main._item_being_replaced(new_item, "player", 1))
	assert_eq(main._item_being_replaced(new_item, "player", 0), slot.item)
	main.selected = 0
	main._try_move(0, "player", 0)
	var dialog := _find_confirmation_dialog(main)
	assert_not_null(dialog, "replacing an equipped item asks for confirmation")
	if dialog == null:
		remove_child(main)
		main.free()
		return
	assert_true(dialog.visible)
	assert_true(dialog.dialog_text.contains("Triglodite"))
	assert_true(dialog.dialog_text.contains("Plain Clothes"))
	assert_true(dialog.dialog_text.contains("Metal Cap"))
	assert_eq(str(slot.item.uid), "old_item", "nothing changes before confirmation")
	assert_eq(engine.own.cur_crystal, 9)
	# Cancelling keeps the equipped item and clears the pending prompt.
	dialog.hide()
	await get_tree().process_frame
	assert_eq(str(slot.item.uid), "old_item")
	assert_eq(main._equip_confirm, null)
	assert_eq(main.selected, -1, "cancelling clears the pending selection")
	assert_false(is_instance_valid(dialog))
	# Confirming replaces the item and spends the played card.
	main._try_move(0, "player", 0)
	var confirm := _find_confirmation_dialog(main)
	assert_not_null(confirm)
	confirm.confirmed.emit()
	assert_eq(str(slot.item.uid), "new_item")
	assert_eq(engine.own.cur_crystal, 7)
	assert_eq(main._equip_confirm, null)
	confirm.hide()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(confirm))
	# Equipping onto an item-free monster commits without a prompt.
	UiFixture.pause_battle_playback(main)
	var slot2 = Model.Slot.new()
	slot2.actor = engine.own
	slot2.pos = 1
	slot2.set_monster(engine._make_card_instance(main.cards["110011"], "m_test_2", "player"))
	engine.own.battle_slot[1] = slot2
	engine.own.cur_crystal = 9
	engine.own.set_hand_card(1, engine._make_card_instance(main.cards["21001"], "direct_item", "player"))
	engine.emitted.clear()
	main._try_move(1, "player", 1)
	assert_eq(str(slot2.item.uid), "direct_item", "a free target equips without confirmation")
	assert_eq(engine.own.cur_crystal, 8)
	assert_null(_find_confirmation_dialog(main))
	# Starting a new battle also dismisses a pending replacement prompt.
	UiFixture.pause_battle_playback(main)
	engine.own.cur_crystal = 9
	engine.own.set_hand_card(1, engine._make_card_instance(main.cards["21001"], "new_item_2", "player"))
	engine.emitted.clear()
	main._try_move(1, "player", 0)
	var pending := _find_confirmation_dialog(main)
	assert_not_null(pending)
	main._start_battle()
	assert_eq(main._equip_confirm, null)
	await get_tree().process_frame
	assert_false(is_instance_valid(pending), "battle restart frees the replacement prompt")
	main.presenter.playback.clear_pending()
	remove_child(main)
	main.free()


func test_campaign_draft_right_click_opens_detail_and_clear_frees_it() -> void:
	var ids := _player_monster_ids(3)
	assert_eq(ids.size(), 3, "campaign card pool should have player monsters")
	CampaignSession.return_to_route = false
	CampaignSession.run = {
		"version": 1,
		"seed": 1,
		"node": 1,
		"phase": "draft",
		"faction": "war",
		"deck": {"monsters": [], "items": []},
		"draft": ids.duplicate(),
		"draft_faction": "war",
	}
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._open_settings()
	assert_true(_has_accept_dialog(menu), "settings dialog opens from campaign menu")
	menu._show_draft()
	assert_true(_has_hint(menu.body), "recruit draft shows the right-click hint")
	var draft_view := _find_card_view(menu.body)
	assert_not_null(draft_view)
	draft_view.inspect_requested.emit(draft_view._data)
	var first_popup = menu._detail_popup
	assert_not_null(first_popup)
	assert_true(first_popup.visible)
	# Opening another card replaces the popup and frees the old one.
	draft_view.inspect_requested.emit(draft_view._data)
	var second_popup = menu._detail_popup
	assert_not_null(second_popup)
	assert_ne(second_popup, first_popup)
	assert_true(second_popup.visible)
	await get_tree().process_frame
	assert_false(is_instance_valid(first_popup), "old popup is freed")
	menu._show_draft()
	assert_eq(menu._detail_popup, null, "rebuilding the screen frees the old popup")
	await get_tree().process_frame
	assert_false(is_instance_valid(second_popup), "screen rebuild frees the popup")
	assert_true(_has_hint(menu.body), "recruit draft still shows the hint")
	var second_view := _find_card_view(menu.body)
	assert_not_null(second_view)
	second_view.inspect_requested.emit(second_view._data)
	var third_popup = menu._detail_popup
	assert_not_null(third_popup)
	assert_true(third_popup.visible)
	menu._show_card_detail({})
	assert_true(menu._detail_popup.visible)
	menu._clear()
	assert_eq(menu._detail_popup, null)
	await get_tree().process_frame
	assert_false(is_instance_valid(third_popup), "clear frees the popup")
	remove_child(menu)
	menu.free()
