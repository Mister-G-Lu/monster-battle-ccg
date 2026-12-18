extends GutTest

## Integration-level wiring for the keyword detail popup: the battle hand and
## the campaign draft both open the popup, and the popup is freed when the
## screen is rebuilt.

const Main = preload("res://scripts/main.gd")
const CampaignMenu = preload("res://scripts/ui/campaign_menu.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const UIFactory = preload("res://scripts/ui/ui_factory.gd")

var _saved_run: Dictionary = {}
var _saved_battle_active := false
var _saved_return_to_route := false
var _saved_save_error := ""


func before_each() -> void:
	_saved_run = CampaignSession.run.duplicate(true)
	_saved_battle_active = CampaignSession.battle_active
	_saved_return_to_route = CampaignSession.return_to_route
	_saved_save_error = CampaignSession.save_error


func after_each() -> void:
	CampaignSession.run = _saved_run
	CampaignSession.battle_active = _saved_battle_active
	CampaignSession.return_to_route = _saved_return_to_route
	CampaignSession.save_error = _saved_save_error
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


func _has_hint(node: Node) -> bool:
	for child in node.get_children():
		if child is Label and (child as Label).text.contains("Right-click a card"):
			return true
	return false


func test_main_hand_inspect_and_detail_popup_lifecycle() -> void:
	seed(12345)
	CampaignSession.battle_active = false
	var main = Main.new()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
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
	# Starting a new battle closes the old popup.
	main._start_battle()
	assert_eq(main._detail_popup, null)
	await get_tree().process_frame
	assert_false(is_instance_valid(second_popup), "battle restart frees the popup")
	remove_child(main)
	main.free()


func test_campaign_draft_right_click_opens_detail_and_clear_frees_it() -> void:
	var ids := _player_monster_ids(3)
	assert_eq(ids.size(), 3, "campaign card pool should have player monsters")
	CampaignSession.return_to_route = false
	CampaignSession.run = {
		"version": 1,
		"seed": 1,
		"node": 0,
		"phase": "opening",
		"deck": {"monsters": [], "items": []},
		"draft": [],
		"opening_hand": {"monsters": [], "items": []},
		"opening_offers": ids.duplicate(),
	}
	var menu = CampaignMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_opening()
	assert_true(_has_hint(menu.body), "opening draft shows the right-click hint")
	var view := _find_card_view(menu.body)
	assert_not_null(view)
	view.inspect_requested.emit(view._data)
	var first_popup = menu._detail_popup
	assert_not_null(first_popup)
	assert_true(first_popup.visible)
	# Opening another card replaces the popup and frees the old one.
	view.inspect_requested.emit(view._data)
	var second_popup = menu._detail_popup
	assert_not_null(second_popup)
	assert_ne(second_popup, first_popup)
	assert_true(second_popup.visible)
	await get_tree().process_frame
	assert_false(is_instance_valid(first_popup), "old popup is freed")
	# The recruit draft also shows the hint and opens the popup.
	CampaignSession.run.phase = "draft"
	CampaignSession.run.draft = ids.duplicate()
	menu._show_draft()
	assert_eq(menu._detail_popup, null, "rebuilding the screen frees the old popup")
	await get_tree().process_frame
	assert_false(is_instance_valid(second_popup), "screen rebuild frees the popup")
	assert_true(_has_hint(menu.body), "recruit draft shows the right-click hint")
	var draft_view := _find_card_view(menu.body)
	assert_not_null(draft_view)
	draft_view.inspect_requested.emit(draft_view._data)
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
