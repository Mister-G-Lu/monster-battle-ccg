extends Control

## Campaign composition root and screen controller. It builds the fixed
## backdrop/body stack, routes phases and owns menu actions/popups; each
## screen's widget layout lives in a focused campaign_*_screen.gd helper.

const BattleTable = preload("res://scripts/ui/common/battle_table.gd")
const CardDetailPopup = preload("res://scripts/ui/cards/card_detail_popup.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const TitleBackdrop = preload("res://scripts/ui/campaign/title_backdrop.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")
const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")
const CampaignHomeScreen = preload("res://scripts/ui/campaign/campaign_home_screen.gd")
const CampaignFactionScreen = preload("res://scripts/ui/campaign/campaign_faction_screen.gd")
const CampaignRouteScreen = preload("res://scripts/ui/campaign/campaign_route_screen.gd")
const CampaignDraftScreen = preload("res://scripts/ui/campaign/campaign_draft_screen.gd")
const CampaignRemoveScreen = preload("res://scripts/ui/campaign/campaign_remove_screen.gd")
const CampaignCampScreen = preload("res://scripts/ui/campaign/campaign_camp_screen.gd")
const CampaignDeckScreen = preload("res://scripts/ui/campaign/campaign_deck_screen.gd")
const CampaignExplorerScreen = preload("res://scripts/ui/campaign/campaign_explorer_screen.gd")
const CampaignProfileScreen = preload("res://scripts/ui/campaign/campaign_profile_screen.gd")
const CardExplorer = preload("res://scripts/core/card_explorer.gd")

const ACTIVE_RUN_PHASES := ["faction", "build", "route", "deck", "draft", "remove", "camp", "failed"]

var body: VBoxContainer
var _screen_scroll: ScrollContainer
var _margins: MarginContainer
var veil: ColorRect
var title_backdrop: Control
var _detail_popup: PopupPanel = null
var _scout_popup: PopupPanel = null
var _deck_popup: PopupPanel = null
var _new_campaign_confirm: ConfirmationDialog = null
var deck_tab := "reserve"
var explorer_filter := CardExplorer.FILTER_ALL
var explorer_sort := CardExplorer.SORT_FACTION
var explorer_page := 0


func _ready() -> void:
	theme = UIFactory.dark_theme()
	PlaybackSettings.apply_ui_scale(self, PlaybackSettings.load_ui_scale())
	var background := BattleTable.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	title_backdrop = TitleBackdrop.new()
	title_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_backdrop)
	veil = ColorRect.new()
	veil.color = Color("#101c1c", 0.42)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	_screen_scroll = ScrollContainer.new()
	_screen_scroll.name = "ScreenScroll"
	_screen_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_screen_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(_screen_scroll)
	_margins = MarginContainer.new()
	_margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margins.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_screen_scroll.add_child(_margins)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	_margins.add_child(body)
	resized.connect(_apply_page_margins)
	_apply_page_margins()
	if CampaignSession.return_to_route:
		CampaignSession.return_to_route = false
		_show_route()
	else:
		_show_home()


func _apply_page_margins() -> void:
	if _margins == null:
		return
	var logical := size
	if logical.x <= 1.0 or logical.y <= 1.0:
		logical = get_viewport().get_visible_rect().size
	var side := CampaignWidgets.page_side_margin(logical.x)
	var vertical := CampaignWidgets.page_top_margin(logical.y)
	for edge in ["left", "right"]:
		_margins.add_theme_constant_override("margin_" + edge, side)
	for edge in ["top", "bottom"]:
		_margins.add_theme_constant_override("margin_" + edge, vertical)


func _on_ui_scale_changed(_percent: int) -> void:
	_apply_page_margins.call_deferred()


func _run_phase() -> String:
	var current: String = CampaignSession.phase()
	return current if not current.is_empty() else "route"


func _has_active_run() -> bool:
	return CampaignSession.has_run() and _run_phase() in ACTIVE_RUN_PHASES


func _dismiss_new_campaign_confirm() -> void:
	if _new_campaign_confirm == null or not is_instance_valid(_new_campaign_confirm):
		return
	var confirm := _new_campaign_confirm
	_new_campaign_confirm = null
	confirm.hide()
	confirm.queue_free()


func _navigate_to_phase() -> void:
	_show_route()


func _clear() -> void:
	_dismiss_new_campaign_confirm()
	if _screen_scroll != null:
		_screen_scroll.scroll_vertical = 0
		_screen_scroll.scroll_horizontal = 0
	body.add_theme_constant_override("separation", 18)
	CardDetailPopup.dismiss(_detail_popup)
	_detail_popup = null
	_dismiss_scout_popup()
	_dismiss_deck_popup()
	if title_backdrop != null:
		title_backdrop.hide()
		veil.color = Color("#101c1c", 0.42)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()


func _begin_screen(veil_color: Color, separation: int = -1) -> void:
	_clear()
	title_backdrop.show()
	veil.color = veil_color
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	if separation >= 0:
		body.add_theme_constant_override("separation", separation)


func _focus_if_inside_tree(button: Control) -> void:
	if is_instance_valid(button) and button.is_inside_tree():
		button.grab_focus()


func _show_home() -> void:
	CampaignHomeScreen.new(self).build(body)


func _new_campaign() -> void:
	if not _has_active_run():
		_start_run()
		return
	if _new_campaign_confirm != null and is_instance_valid(_new_campaign_confirm):
		_new_campaign_confirm.popup_centered()
		return
	var confirm := ConfirmationDialog.new()
	confirm.theme = UIFactory.dark_theme()
	confirm.title = "Start a new campaign?"
	confirm.dialog_text = "This replaces your saved run and its run log."
	confirm.confirmed.connect(_start_run)
	confirm.visibility_changed.connect(func():
		if not confirm.visible:
			if _new_campaign_confirm == confirm:
				_new_campaign_confirm = null
			confirm.queue_free())
	_new_campaign_confirm = confirm
	add_child(confirm)
	confirm.popup_centered()


func _start_run() -> void:
	CampaignSession.new_run()
	deck_tab = "reserve"
	_show_route()


func _open_card_explorer() -> void:
	explorer_page = 0
	_show_card_explorer()


func _open_profile() -> void:
	_show_profile()


func _show_profile() -> void:
	CampaignProfileScreen.new(self).build(body)


func _explorer() -> CardExplorer:
	var explorer := CardExplorer.new(CampaignSession.cards, CampaignSession.factions)
	explorer.set_filter(explorer_filter)
	explorer.set_sort(explorer_sort)
	return explorer


func _show_card_explorer() -> void:
	var explorer := _explorer()
	explorer_filter = explorer.filter_key()
	explorer_sort = explorer.sort_key()
	var ids := explorer.visible_ids()
	var pages := CardExplorer.page_count(ids.size(), CampaignExplorerScreen.PAGE_SIZE)
	explorer_page = clampi(explorer_page, 0, pages - 1)
	CampaignExplorerScreen.new(self).build(body, explorer, ids)


func _set_explorer_filter(key: String) -> void:
	Sfx.play(self, "select", -4.0)
	explorer_filter = key
	explorer_page = 0
	_show_card_explorer()


func _set_explorer_sort(key: String) -> void:
	Sfx.play(self, "select", -4.0)
	explorer_sort = key
	explorer_page = 0
	_show_card_explorer()


func _step_explorer_page(delta: int) -> void:
	Sfx.play(self, "select", -4.0)
	var ids := _explorer().visible_ids()
	var pages := CardExplorer.page_count(ids.size(), CampaignExplorerScreen.PAGE_SIZE)
	explorer_page = clampi(explorer_page + delta, 0, pages - 1)
	_show_card_explorer()


func _inspect_explorer_card(id: String) -> void:
	var card: Dictionary = CampaignSession.cards.get(id, {})
	if not card.is_empty():
		_show_card_detail(card)


func _training() -> void:
	CampaignSession.start_training()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _open_settings() -> void:
	PlaybackSettings.open_dialog(self, Callable(), Callable(), _on_ui_scale_changed)


func _show_route() -> void:
	if not CampaignSession.has_run():
		_show_home()
		return
	var phase := _run_phase()
	match phase:
		"faction":
			_show_faction_pick()
			return
		"build", "deck":
			_show_deck()
			return
		"draft":
			_show_draft()
			return
		"remove":
			_show_remove()
			return
		"camp":
			_show_camp()
			return
		"failed", "complete":
			_show_run_end(phase)
			return
		"route":
			_show_route_map()
			return
		_:
			_show_home()
			return


func _show_run_end(phase: String) -> void:
	CampaignHomeScreen.new(self).build_run_end(body, phase)


func _show_route_map() -> void:
	CampaignRouteScreen.new(self).build(body)


func _dismiss_scout_popup() -> void:
	var popup := _scout_popup
	_scout_popup = null
	_dismiss_popup(popup)


func _dismiss_deck_popup() -> void:
	var popup := _deck_popup
	_deck_popup = null
	_dismiss_popup(popup)


func _dismiss_popup(popup: PopupPanel) -> void:
	if popup == null or not is_instance_valid(popup):
		return
	popup.hide()
	popup.queue_free()


## Build a centered dark-theme popup with a Close button. on_hidden clears the
## owner's popup handle and frees the window when it closes.
func _open_popup(popup_name: String, content: Control, popup_size: Vector2i, on_hidden: Callable) -> PopupPanel:
	var popup := PopupPanel.new()
	popup.name = popup_name
	popup.theme = UIFactory.dark_theme()
	popup.wrap_controls = false
	add_child(popup)
	popup.add_child(content)
	var close := Button.new()
	close.focus_mode = Control.FOCUS_NONE
	close.text = "Close"
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): popup.hide())
	content.add_child(close)
	popup.popup_hide.connect(on_hidden.bind(popup))
	UIFactory.popup_centered_sized(popup, popup_size)
	return popup


func _on_scout_popup_hidden(popup: PopupPanel) -> void:
	if _scout_popup == popup:
		_scout_popup = null
	popup.queue_free()


func _on_deck_popup_hidden(popup: PopupPanel) -> void:
	if _deck_popup == popup:
		_deck_popup = null
	popup.queue_free()


func _show_enemy_scout_popup() -> void:
	_dismiss_scout_popup()
	var column := CampaignWidgets.scout_panel(16, "Click a card for keyword details.", 16, _show_card_detail)
	if column == null:
		return
	_scout_popup = _open_popup("EnemyScoutPopup", column, Vector2i(700, 440), _on_scout_popup_hidden)


## Open a read-only view of the current battle deck. Used between rewards and
## battles from the reward, route and camp screens.
func _show_deck_popup() -> void:
	Sfx.play(self, "select", -4.0)
	_dismiss_deck_popup()
	var column := CampaignWidgets.deck_view_panel(_show_card_detail)
	var height := 610 if not CampaignSession.deck_card_ids().is_empty() else 250
	_deck_popup = _open_popup("DeckViewPopup", column, Vector2i(1400, height), _on_deck_popup_hidden)


func _retry() -> void:
	if _run_phase() == "failed":
		CampaignSession.retry_current()
	_navigate_to_phase()


func _launch() -> void:
	if _run_phase() != "route" or CampaignSession.current_node().is_empty():
		_navigate_to_phase()
		return
	CampaignSession.battle_active = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _show_camp() -> void:
	CampaignCampScreen.new(self).build(body)


func _choose_camp(option: String) -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.choose_camp_option(option)
	_navigate_to_phase()


func _show_faction_pick() -> void:
	CampaignFactionScreen.new(self).build(body)


func _choose_faction(id: String) -> void:
	Sfx.play(self, "select", -4.0)
	deck_tab = "reserve"
	CampaignSession.choose_primary_faction(id)
	_navigate_to_phase()


func _choose_second_faction(id: String) -> void:
	Sfx.play(self, "select", -4.0)
	deck_tab = "reserve"
	CampaignSession.choose_secondary_faction(id)
	_navigate_to_phase()


func _clear_primary_faction() -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.clear_primary_faction()
	_show_faction_pick()


func _set_opening_mode(mode: String) -> void:
	Sfx.play(self, "select", -4.0)
	if CampaignSession.set_opening_mode(mode):
		deck_tab = "reserve"
		_show_faction_pick()


func _step_tier(delta: int) -> void:
	Sfx.play(self, "select", -4.0)
	if CampaignSession.set_tier(CampaignSession.selected_tier() + delta):
		_show_faction_pick()


func _toggle_help(option: String) -> void:
	Sfx.play(self, "select", -4.0)
	if CampaignSession.set_help_option(option, not CampaignSession.help_option_enabled(option)):
		_show_faction_pick()


func _show_deck() -> void:
	CampaignDeckScreen.new(self).build(body)


func _set_deck_tab(tab: String) -> void:
	if tab not in ["deck", "reserve"]:
		return
	deck_tab = tab
	_show_deck()


func _move_deck_card(id: String) -> void:
	Sfx.play(self, "select", -4.0)
	if deck_tab == "deck":
		CampaignSession.move_to_reserve(id)
	else:
		CampaignSession.move_to_deck(id)
	_show_deck()


func _auto_build() -> void:
	Sfx.play(self, "select", -4.0)
	if CampaignSession.auto_build_deck():
		deck_tab = "deck"
		_show_deck()


func _finish_build() -> void:
	if CampaignSession.finish_build():
		Sfx.play(self, "select", -4.0)
		_navigate_to_phase()


func _open_deck_editor() -> void:
	Sfx.play(self, "select", -4.0)
	if not CampaignSession.open_deck_editor():
		return
	deck_tab = "reserve" if not CampaignSession.reserve_card_ids().is_empty() else "deck"
	_show_deck()


func _close_deck_editor() -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.close_deck_editor()
	_navigate_to_phase()


func _show_card_detail(card: Dictionary) -> void:
	_detail_popup = CardDetailPopup.replace_owned(_detail_popup, self, card, _on_detail_popup_hidden)


func _on_detail_popup_hidden(popup: PopupPanel) -> void:
	if is_instance_valid(_detail_popup) and _detail_popup == popup:
		_detail_popup = null


func _show_draft() -> void:
	CampaignDraftScreen.new(self).build(body)


func _choose_draft_faction(id: String) -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.choose_draft_faction(id)
	_navigate_to_phase()


func _skip_recruit() -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.skip_recruit()
	_navigate_to_phase()


func _show_remove() -> void:
	CampaignRemoveScreen.new(self).build(body)


func _remove_card(id: String) -> void:
	CampaignSession.remove_card(id)
	_navigate_to_phase()


func _cancel_remove() -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.cancel_remove()
	_navigate_to_phase()


func _recruit(id: String) -> void:
	CampaignSession.choose_recruit(id)
	_navigate_to_phase()
