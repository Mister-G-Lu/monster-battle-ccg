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
const CampaignForgeScreen = preload("res://scripts/ui/campaign/campaign_forge_screen.gd")
const CampaignDeckScreen = preload("res://scripts/ui/campaign/campaign_deck_screen.gd")
const CampaignExplorerScreen = preload("res://scripts/ui/campaign/campaign_explorer_screen.gd")
const CampaignProfileScreen = preload("res://scripts/ui/campaign/campaign_profile_screen.gd")
const CampaignBossDossierScreen = preload("res://scripts/ui/campaign/campaign_boss_dossier_screen.gd")
const CardExplorer = preload("res://scripts/core/card_explorer.gd")

const ACTIVE_RUN_PHASES := ["faction", "build", "route", "deck", "draft", "remove", "camp", "forge", "failed"]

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
var dossier_region_id := ""
var dossier_node_id := ""
var dossier_choice_index := 0
var dossier_return := "home"
var _pending_focus_key := ""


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
	_screen_scroll.focus_mode = Control.FOCUS_NONE
	_screen_scroll.follow_focus = true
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
	_remember_screen_focus()
	_release_screen_focus()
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


## Release focus held by a control that is about to be freed. Without this,
## the viewport can keep a stale focus owner and the next Enter does nothing.
func _release_screen_focus() -> void:
	if not is_inside_tree():
		return
	var owner := get_viewport().gui_get_focus_owner()
	if owner == null or not is_instance_valid(owner):
		return
	if body != null and body.is_ancestor_of(owner):
		owner.release_focus()


func _begin_screen(veil_color: Color, separation: int = -1) -> void:
	_clear()
	title_backdrop.show()
	veil.color = veil_color
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	if separation >= 0:
		body.add_theme_constant_override("separation", separation)
	_focus_screen_default.call_deferred()


## Keyboard navigation for every campaign screen: Tab and the arrow keys move
## a visible focus ring between actions, Enter activates the focused action or
## the screen's primary action, and popups keep their own keyboard handling.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _modal_window_open():
		return
	var command := UIFactory.nav_command(event)
	match command:
		UIFactory.NavCommand.PREVIOUS:
			if _move_screen_focus(-1):
				get_viewport().set_input_as_handled()
		UIFactory.NavCommand.NEXT:
			if _move_screen_focus(1):
				get_viewport().set_input_as_handled()
		UIFactory.NavCommand.ACCEPT:
			if _activate_screen_focus():
				get_viewport().set_input_as_handled()


## True while a dialog or popup window owns the keyboard.
func _modal_window_open() -> bool:
	return _subtree_has_window(self)


func _subtree_has_window(node: Node) -> bool:
	for child in node.get_children():
		if child is Window:
			if (child as Window).visible:
				return true
			continue
		if _subtree_has_window(child):
			return true
	return false


## Enabled, visible action buttons on the current screen in layout order.
func _screen_focusables() -> Array:
	var buttons: Array = []
	_collect_screen_focusables(body, buttons)
	return buttons


func _collect_screen_focusables(node: Node, buttons: Array) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		if button.focus_mode != Control.FOCUS_NONE and not button.disabled and button.is_visible_in_tree():
			buttons.append(button)
	for child in node.get_children():
		_collect_screen_focusables(child, buttons)


## Give the current screen a sensible starting focus after a rebuild.
## A control with a stable focus key (pills, tabs, titled actions) keeps
## focus when the same screen is rebuilt for a filter, sort, tab or page.
func _focus_screen_default() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or _modal_window_open():
		return
	var buttons := _screen_focusables()
	if buttons.is_empty():
		_pending_focus_key = ""
		return
	var target := _pending_focus_button(buttons)
	_pending_focus_key = ""
	if target == null:
		target = _default_focus_button(buttons)
	if target != null:
		target.grab_focus()


func _remember_screen_focus() -> void:
	if not is_inside_tree() or body == null:
		return
	var owner := get_viewport().gui_get_focus_owner()
	if owner == null or not owner.has_meta("focus_key") or not body.is_ancestor_of(owner):
		return
	_pending_focus_key = str(owner.get_meta("focus_key"))


func _pending_focus_button(buttons: Array) -> BaseButton:
	if _pending_focus_key.is_empty():
		return null
	for raw in buttons:
		var button := raw as BaseButton
		if button != null and str(button.get_meta("focus_key", "")) == _pending_focus_key:
			return button
	return null


# dup-ok: focus selection checks three independent button markers in priority order
func _default_focus_button(buttons: Array) -> BaseButton:
	for raw in buttons:
		var button := raw as BaseButton
		if button != null and bool(button.get_meta("nav_primary", false)):
			return button
	for raw in buttons:
		var button := raw as BaseButton
		if button != null and bool(button.get_meta("nav_default", false)):
			return button
	for raw in buttons:
		var button := raw as BaseButton
		if button != null and button.has_meta("choose_faction"):
			return button
	return buttons[0] as BaseButton


func _move_screen_focus(delta: int) -> bool:
	var buttons := _screen_focusables()
	return UIFactory.cycle_focus(self, buttons, delta)


func _activate_screen_focus() -> bool:
	var buttons := _screen_focusables()
	if buttons.is_empty():
		return false
	var current := get_viewport().gui_get_focus_owner()
	var focused := current as BaseButton
	if focused != null and focused in buttons:
		focused.pressed.emit()
		return true
	var target := _default_focus_button(buttons)
	if target == null:
		return false
	target.grab_focus()
	# Without a focused action only a primary action fires at once; other
	# screens just show the focus ring so a stray Enter cannot pick for you.
	if bool(target.get_meta("nav_primary", false)):
		target.pressed.emit()
	return true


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


func _open_boss_dossier() -> void:
	dossier_return = "home"
	dossier_region_id = ""
	dossier_node_id = ""
	dossier_choice_index = 0
	_show_boss_dossier()


func _open_boss_dossier_from_route() -> void:
	dossier_return = "route"
	dossier_region_id = ""
	dossier_node_id = ""
	dossier_choice_index = 0
	_focus_dossier_on_route()
	_show_boss_dossier()


func _show_boss_dossier() -> void:
	_normalize_dossier_selection()
	CampaignBossDossierScreen.new(self).build(body)


func _select_dossier_region(region_id: String) -> void:
	Sfx.play(self, "select", -4.0)
	dossier_region_id = region_id
	dossier_node_id = ""
	dossier_choice_index = 0
	_show_boss_dossier()


func _select_dossier_entry(key: String) -> void:
	Sfx.play(self, "select", -4.0)
	var parts := key.split(":", true, 1)
	if parts.size() != 2:
		return
	dossier_node_id = parts[0]
	dossier_choice_index = maxi(0, int(parts[1]))
	_show_boss_dossier()


func _close_boss_dossier() -> void:
	if dossier_return == "route" and CampaignSession.has_run():
		_show_route()
		return
	_show_home()


func _focus_dossier_on_route() -> void:
	var act: Dictionary = CampaignSession.current_act()
	dossier_region_id = str(act.get("id", ""))
	var current: Dictionary = CampaignSession.current_node()
	var current_id := str(current.get("id", ""))
	var current_enemy := str(current.get("enemyName", ""))
	for raw_region in CampaignSession.boss_dossier():
		if not (raw_region is Dictionary) or str(raw_region.get("id", "")) != dossier_region_id:
			continue
		for raw_boss in raw_region.get("bosses", []):
			if not (raw_boss is Dictionary) or str(raw_boss.get("node_id", "")) != current_id:
				continue
			var options = raw_boss.get("options", [])
			if options is Array:
				for index in range(options.size()):
					if options[index] is Dictionary and str(options[index].get("enemy_name", "")) == current_enemy:
						dossier_node_id = current_id
						dossier_choice_index = index
						return


func _normalize_dossier_selection() -> void:
	var dossier: Array = CampaignSession.boss_dossier()
	if dossier.is_empty():
		dossier_region_id = ""
		dossier_node_id = ""
		dossier_choice_index = 0
		return
	var region: Dictionary = {}
	for raw_region in dossier:
		if raw_region is Dictionary and str(raw_region.get("id", "")) == dossier_region_id:
			region = raw_region
			break
	if region.is_empty():
		region = dossier[0]
		dossier_region_id = str(region.get("id", ""))
		dossier_node_id = ""
		dossier_choice_index = 0
	var bosses = region.get("bosses", [])
	if not (bosses is Array) or bosses.is_empty():
		dossier_node_id = ""
		dossier_choice_index = 0
		return
	for raw_boss in bosses:
		if not (raw_boss is Dictionary) or str(raw_boss.get("node_id", "")) != dossier_node_id:
			continue
		var options = raw_boss.get("options", [])
		var count: int = options.size() if options is Array else 0
		if count > 0:
			dossier_choice_index = clampi(dossier_choice_index, 0, count - 1)
			return
	var first: Dictionary = bosses[0]
	dossier_node_id = str(first.get("node_id", ""))
	dossier_choice_index = 0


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
		"forge":
			_show_forge()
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
	_release_focus_inside(popup)
	popup.hide()
	popup.queue_free()


func _release_focus_inside(popup: PopupPanel) -> void:
	var owner := popup.gui_get_focus_owner()
	if owner is Control:
		(owner as Control).release_focus()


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
	close.focus_mode = Control.FOCUS_ALL
	close.add_theme_stylebox_override("focus", UIFactory.focus_style(8, 2))
	close.text = "Close"
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func():
		_release_focus_inside(popup)
		popup.hide())
	content.add_child(close)
	popup.popup_hide.connect(on_hidden.bind(popup))
	UIFactory.popup_centered_sized(popup, popup_size)
	close.grab_focus.call_deferred()
	return popup


func _on_scout_popup_hidden(popup: PopupPanel) -> void:
	if _scout_popup == popup:
		_scout_popup = null
	_release_focus_inside(popup)
	popup.queue_free()
	_focus_screen_default.call_deferred()


func _on_deck_popup_hidden(popup: PopupPanel) -> void:
	if _deck_popup == popup:
		_deck_popup = null
	_release_focus_inside(popup)
	popup.queue_free()
	_focus_screen_default.call_deferred()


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
	get_viewport().gui_release_focus()
	_pending_focus_key = ""
	_navigate_to_phase()
	_focus_screen_default.call_deferred()


func _launch() -> void:
	if _run_phase() != "route" or CampaignSession.current_node().is_empty():
		_navigate_to_phase()
		return
	CampaignSession.battle_active = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _challenge_hydra() -> void:
	if not CampaignSession.begin_hydra_battle():
		_navigate_to_phase()
		return
	_open_battle_scene()


func _open_battle_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _show_camp() -> void:
	CampaignCampScreen.new(self).build(body)


func _choose_camp(option: String) -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.choose_camp_option(option)
	_navigate_to_phase()


func _choose_route(node_id: String) -> void:
	Sfx.play(self, "select", -4.0)
	if not CampaignSession.choose_route_node(node_id):
		return
	_pending_focus_key = ""
	_show_route_map()
	_focus_screen_default.call_deferred()


func _show_forge() -> void:
	CampaignForgeScreen.new(self).build(body)


func _forge_card(id: String) -> void:
	Sfx.play(self, "select", -4.0)
	if CampaignSession.upgrade_card(id):
		_pending_focus_key = ""
		_show_route()
		_focus_screen_default.call_deferred()


func _cancel_forge() -> void:
	Sfx.play(self, "select", -4.0)
	CampaignSession.cancel_forge()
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
	if is_instance_valid(popup):
		_release_focus_inside(popup)
	_focus_screen_default.call_deferred()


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
