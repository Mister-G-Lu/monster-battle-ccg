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




func test_training_battle_builds_visible_battle_log_panel() -> void:
	var main = await UiFixture.open_training_battle(self)
	assert_not_null(main.log_box, "main layout must host the battle log widget")
	assert_true(main.log_box.get_parent() is PanelContainer)
	assert_eq(main.presenter.log_box, main.log_box)
	main.presenter.battle_log.line("log probe")
	assert_true(_has_label_containing(main.log_box, "log probe"))
	main.presenter.battle_log.clear()
	assert_eq(main.log_box.get_child_count(), 0, "BattleLog.clear removes every line")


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
