extends Control

## Monster Battle scene composition root.
##
## The scene owns flow and input only: content loading, battle lifecycle,
## player actions, result routing and presenter wiring. Layout construction
## lives in BattleScreenLayout; rules live in BattleEngine; animation lives in
## BattlePresenter. Each step of _ready stays small and typed.

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BattleContent = preload("res://scripts/core/battle_content.gd")
const ContentLoader = preload("res://scripts/core/content_loader.gd")
const Presenter = preload("res://scripts/ui/battle/battle_presenter.gd")
const BattleInteractionController = preload("res://scripts/ui/battle/battle_interaction_controller.gd")
const BattleHandView = preload("res://scripts/ui/battle/battle_hand_view.gd")
const BattleResultOverlay = preload("res://scripts/ui/battle/battle_result_overlay.gd")
const BattleErrorScreen = preload("res://scripts/ui/battle/battle_error_screen.gd")
const BattleScreenLayout = preload("res://scripts/ui/battle/battle_screen_layout.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")
const CardDetailPopup = preload("res://scripts/ui/cards/card_detail_popup.gd")
const CrystalGem = preload("res://scripts/ui/battle/crystal_gem.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")

var cards: Dictionary = {}
var setup: Dictionary = {}
var engine: BattleEngine = null
var load_error := ""

var presenter := Presenter.new()
var interaction: BattleInteractionController = null
var selected: int:
	get:
		return interaction.selected
	set(value):
		interaction.selected = value
var sacrifice_armed: bool:
	get:
		return interaction.sacrifice_armed
	set(value):
		interaction.sacrifice_armed = value
var _status_before_sacrifice: String:
	get:
		return interaction.status_before_sacrifice
	set(value):
		interaction.status_before_sacrifice = value
var _equip_confirm: ConfirmationDialog:
	get:
		return interaction._equip_confirm
	set(value):
		interaction._equip_confirm = value

var round_label: Label
var status_label: Label
var crystal_host: CrystalGem
var log_box: VBoxContainer
var log_host: Control
var log_button: Button
var _log_visible := false
var sacrifice_button: Button
var end_turn_button: Button
var surrender_button: Button
var speed_label: Label
var hand_buttons: Array = []
var hand_view: BattleHandView = null
var frames := {"player": [], "enemy": []}
var hand_host: Control
var campaign_battle := false
var result_shown := false
## Action-error popups are development aids; release builds keep only the sound.
var show_action_errors := OS.is_debug_build()
var _result_overlay: Control = null
var _result_title := ""
var _result_hydra := false
var _result_hydra_before := 0
var _result_hydra_after := 0
var _result_hydra_damage := 0
var _result_hydra_saved := false
var _detail_popup: PopupPanel = null
var _banner_host: Control = null


func _init() -> void:
	interaction = BattleInteractionController.new(self)


func _ready() -> void:
	theme = UIFactory.dark_theme()
	PlaybackSettings.apply_ui_scale(self, PlaybackSettings.load_ui_scale())
	var loaded: Dictionary = ContentLoader.load_game_content(
		"res://data/cards.json",
		"res://data/battle_setup.json"
	)
	if not _apply_loaded_content(loaded):
		_discard_presenter()
		return
	_build_layout()
	_set_playback_rate(PlaybackSettings.load_rate())
	_set_stats_scale(PlaybackSettings.load_stats_scale())
	add_child(presenter)
	_start_battle.call_deferred()


## Validate loaded content and campaign setup, then store it for the scene.
## Returns false after showing the content-error screen.
func _apply_loaded_content(loaded: Dictionary) -> bool:
	if not bool(loaded.get("ok", false)):
		load_error = str(loaded.get("error", "Content could not be loaded."))
		_build_error_screen()
		return false
	cards = loaded.cards
	setup = loaded.setup
	campaign_battle = CampaignSession.battle_active
	if campaign_battle:
		if CampaignSession.hydra_battle_active:
			setup = CampaignSession.hydra_encounter(setup)
		else:
			setup = CampaignSession.encounter(setup)
	var content_errors: Array = BattleContent.validate_content(cards, setup)
	if not content_errors.is_empty():
		load_error = "Content validation failed:\n" + "\n".join(content_errors)
		_build_error_screen()
		return false
	return true


func _unhandled_key_input(event: InputEvent) -> void:
	interaction.handle_key(event)


func _notification(what: int) -> void:
	if what != NOTIFICATION_DRAG_END:
		return
	if hand_view != null and is_instance_valid(hand_view):
		hand_view.end_drag()
	# A drag released outside a legal slot must not leave the card selected.
	if not get_viewport().gui_is_drag_successful():
		interaction.handle_drag_end()


# ---------------------------------------------------------------- battle flow

func _start_battle() -> void:
	_reset_battle_state()
	_set_log_visible(false)
	engine = BattleEngine.new(cards, setup, _battle_seed())
	engine.start()
	presenter.setup(engine)
	_reset_hand_pose()
	status_label.text = "Battle joined — wipe out the enemy deck."
	presenter.battle_log.clear()
	_render_ui(false)
	_trace_battle_start()
	presenter.enqueue(engine.take_commands())


## Record a campaign battle start (enemy size and starting crystals) best-effort.
func _trace_battle_start() -> void:
	if not campaign_battle or not CampaignSession.has_run():
		return
	var hydra_fight := CampaignSession.hydra_battle_active
	var node: Dictionary = (
		{"id": "hydra", "name": "The Chromatic Hydra", "type": "postgame"}
		if hydra_fight else CampaignSession.current_node()
	)
	var act_id := "postgame" if hydra_fight else str(CampaignSession.current_act().get("id", ""))
	var enemy_deck: Dictionary = setup.get("enemy_deck", {})
	var monsters = enemy_deck.get("monsters", [])
	var items = enemy_deck.get("items", [])
	CampaignSession.log_run_event({
		"event": "battle_start",
		"node": CampaignSession.node_index(),
		"node_id": str(node.get("id", "")),
		"title": str(node.get("name", "")),
		"node_type": str(node.get("type", "")),
		"act": act_id,
		"enemy_monsters": monsters.size() if monsters is Array else 0,
		"enemy_items": items.size() if items is Array else 0,
		"player_crystals": int(engine.own.cur_crystal),
		"enemy_crystals": int(engine.enemy.cur_crystal),
	})


func _reset_battle_state() -> void:
	interaction.reset()
	result_shown = false
	_result_title = ""
	_result_hydra = false
	_result_hydra_before = 0
	_result_hydra_after = 0
	_result_hydra_damage = 0
	_result_hydra_saved = false
	_dismiss_result_overlay()
	CardDetailPopup.dismiss(_detail_popup)
	_detail_popup = null
	sacrifice_button.disabled = false
	end_turn_button.disabled = false
	surrender_button.disabled = false


func _dismiss_result_overlay() -> void:
	if _result_overlay != null and is_instance_valid(_result_overlay):
		_result_overlay.queue_free()
	_result_overlay = null


func _discard_presenter() -> void:
	if presenter != null and is_instance_valid(presenter):
		presenter.free()
		presenter = null


func _battle_seed() -> int:
	if campaign_battle:
		return CampaignSession.battle_seed(CampaignSession.run_seed(), CampaignSession.node_index())
	return int(randi() % CampaignSession.MAX_RUN_SEED)


func _input_locked() -> bool:
	return engine == null or presenter.busy or bool(engine.is_over)


## One player action has been accepted: re-render locked, then play back.
func _after_action() -> void:
	selected = -1
	sacrifice_armed = false
	if hand_view != null and hand_view.hovered_card >= 0:
		var previous := hand_view.hovered_card
		hand_view.hovered_card = -1
		hand_view.update_pose(previous)
	_render_ui(false)
	presenter.enqueue(engine.take_commands())


# ------------------------------------------------------------------- input

func _try_move(hand_index: int, side: String, pos: int) -> void:
	interaction._try_move(hand_index, side, pos)


func _item_being_replaced(card: Variant, side: String, pos: int) -> Variant:
	return interaction._item_being_replaced(card, side, pos)


func _on_hand_pressed(index: int) -> void:
	interaction.on_hand_pressed(index)


func _on_hand_drag(index: int) -> void:
	interaction.on_hand_drag(index)


func _on_slot_pressed(side: String, pos: int) -> void:
	interaction.on_slot_pressed(side, pos)


func _on_slot_inspect_requested(side: String, pos: int) -> void:
	interaction.on_slot_inspect_requested(side, pos)


func _on_hand_dropped(hand_index: int, side: String, pos: int, uid: String) -> void:
	interaction.on_hand_dropped(hand_index, side, pos, uid)


func _toggle_sacrifice() -> void:
	interaction.toggle_sacrifice()


func _end_turn() -> void:
	interaction.end_turn()


func _surrender() -> void:
	interaction.surrender()


func _toggle_fast() -> void:
	Sfx.play(self, "click", -6.0)
	var current := PlaybackSettings.rate_for_speed(presenter.speed)
	var next_rate := Layout.next_playback_rate(current)
	_set_playback_rate(next_rate)
	PlaybackSettings.save_rate(next_rate)


func _toggle_log() -> void:
	Sfx.play(self, "click", -6.0)
	_set_log_visible(not _log_visible)


## Show or hide the battle log panel and keep its button label in sync.
func _set_log_visible(visible_now: bool) -> void:
	_log_visible = visible_now
	if log_host != null and is_instance_valid(log_host):
		log_host.visible = visible_now
	if log_button != null and is_instance_valid(log_button):
		log_button.text = "HIDE LOG" if visible_now else "SHOW LOG"
		var color := Layout.C_GOLD if visible_now else Layout.C_TEXT
		log_button.add_theme_color_override("font_color", color)
		log_button.add_theme_color_override("font_hover_color", color)


func _set_playback_rate(rate: float) -> void:
	presenter.speed = PlaybackSettings.speed_for_rate(rate)
	_show_speed_indicator(rate)


func _set_stats_scale(scale: int) -> void:
	if presenter != null:
		presenter.set_stats_scale(scale)


## Keeps the current battle speed on screen, gold when it is not normal.
func _show_speed_indicator(rate: float) -> void:
	if speed_label == null:
		return
	speed_label.text = "SPEED  ×%.1f" % rate
	var normal := is_equal_approx(rate, 1.0)
	speed_label.add_theme_color_override("font_color", Layout.C_MUTED if normal else Layout.C_GOLD)


func _open_settings() -> void:
	PlaybackSettings.open_dialog(self, _set_playback_rate, _set_stats_scale, _on_ui_scale_changed)


func _on_ui_scale_changed(_percent: int) -> void:
	call_deferred("_relayout_after_scale_change")


## Keep unit panels, the hand and the board aligned after a live UI scale
## change resizes the logical viewport.
func _relayout_after_scale_change() -> void:
	if hand_view != null and is_instance_valid(hand_view):
		hand_view.layout_hand()
	if presenter != null and presenter.board_view != null:
		presenter.board_view.apply_stats_scale(presenter.board_view.stats_scale)


func _show_card_detail(card: Dictionary) -> void:
	_detail_popup = CardDetailPopup.replace_owned(_detail_popup, self, card, _clear_detail_popup)


## Clear main's detail handle after its popup hides.
func _clear_detail_popup(popup: PopupPanel) -> void:
	if is_instance_valid(_detail_popup) and _detail_popup == popup:
		_detail_popup = null


func _playback_finished() -> void:
	_render_ui(not engine.is_over)
	if engine.is_over:
		_finish_battle_ui()
	else:
		_sync_hover_with_pointer(true)


func _finish_battle_ui() -> void:
	surrender_button.disabled = true
	end_turn_button.disabled = true
	sacrifice_button.disabled = true
	if result_shown:
		return
	result_shown = true
	# finish_battle advances the node, so snapshot the encounter name first.
	_result_title = str(setup.get("title", ""))
	var won := engine.win_user_id == engine.own.user_id
	var hydra_fight := campaign_battle and CampaignSession.hydra_battle_active
	if hydra_fight:
		var before := CampaignSession.hydra_hp()
		var remaining: int = engine.hydra_hp_remaining()
		_result_hydra = true
		_result_hydra_before = before
		_result_hydra_damage = clampi(engine.hydra_damage_dealt(), 0, before)
		_result_hydra_saved = CampaignSession.finish_hydra_battle(won, engine.round, remaining)
		_result_hydra_after = CampaignSession.hydra_hp() if _result_hydra_saved else before
	elif campaign_battle:
		CampaignSession.finish_battle(won, engine.round)
	_show_result_menu()


func _show_result_menu() -> void:
	_dismiss_result_overlay()
	var overlay := BattleResultOverlay.new()
	_result_overlay = overlay
	overlay.primary_pressed.connect(_on_result_primary)
	overlay.menu_pressed.connect(_leave_to_menu)
	add_child(overlay)
	var won := engine.win_user_id == engine.own.user_id
	var payload := {
		"won": won,
		"is_campaign": campaign_battle,
		"timeout": engine.end_reason == BattleEngine.END_TIMEOUT,
		"kicker": Layout.result_kicker(
			campaign_battle, _result_title,
			str(CampaignSession.current_node().get("name", "SHADOW ROAD"))
		),
		"rounds": engine.round,
		"player_left": int(presenter.totals.get("player", 0)),
		"enemy_left": int(presenter.totals.get("enemy", 0)),
	}
	if _result_hydra:
		payload["hydra_fight"] = true
		payload["hydra_hp"] = _result_hydra_after
		payload["hydra_damage"] = _result_hydra_damage
		payload["hydra_saved"] = _result_hydra_saved
		payload["kicker"] = "POST-GAME BOSS · THE CHROMATIC HYDRA"
	overlay.present(payload)


func _on_result_primary() -> void:
	if campaign_battle:
		if _result_hydra:
			_leave_battle("res://scenes/menu.tscn")
			return
		if (
			engine != null
			and engine.end_reason == BattleEngine.END_TIMEOUT
			and engine.win_user_id != engine.own.user_id
		):
			Sfx.play(self, "click", -4.0)
			if CampaignSession.phase() == "failed":
				CampaignSession.retry_current()
			CampaignSession.battle_active = true
			_start_battle()
			return
		_leave_battle("res://scenes/menu.tscn")
	else:
		_rematch()


func _leave_battle(scene_path: String) -> void:
	Sfx.play(self, "click", -4.0)
	get_tree().change_scene_to_file(scene_path)


## Leave a campaign result screen for the title instead of the route screen.
func _leave_to_menu() -> void:
	if campaign_battle:
		CampaignSession.return_to_route = false
		CampaignSession.hydra_battle_active = false
	_leave_battle("res://scenes/menu.tscn")


func _rematch() -> void:
	Sfx.play(self, "click", -4.0)
	_start_battle()


# ---------------------------------------------------------------- rendering

func _render_ui(interactive: bool) -> void:
	if engine == null:
		return
	var locked := _input_locked()
	var targets := {"own": [], "enemy": []}
	if interactive and selected >= 0:
		targets = engine.get_place_slots(selected)
	elif interactive and sacrifice_armed:
		var occupied: Array = []
		for pos in range(3):
			if engine.own.get_battle_card(pos) != null:
				occupied.append(pos)
		targets = {"own": occupied, "enemy": []}
	presenter.render_hand(selected, targets, interactive and not locked, sacrifice_armed)
	sacrifice_button.disabled = locked or not bool(engine.own.is_sacrifice)
	sacrifice_button.text = "CANCEL SACRIFICE" if sacrifice_armed else "SACRIFICE"
	if sacrifice_armed:
		presenter.set_status("Choose one of your creatures or cards to sacrifice.")
	sacrifice_button.add_theme_color_override("font_color", Layout.C_GOLD if sacrifice_armed else Layout.C_TEXT)
	end_turn_button.disabled = locked
	surrender_button.disabled = locked or bool(engine.is_over)


# ------------------------------------------------------------------ layout

func _build_layout() -> void:
	var layout := BattleScreenLayout.build_battle_screen(
		self, setup, campaign_battle, presenter.battle_log,
		_open_settings, _toggle_sacrifice, _end_turn, _input_locked, _toggle_log
	)
	frames = layout.frames
	round_label = layout.round_label
	speed_label = layout.speed_label
	status_label = layout.status_label
	crystal_host = layout.crystal_host
	log_box = layout.log_box
	log_host = layout.log_host
	log_button = layout.log_button
	sacrifice_button = layout.sacrifice_button
	end_turn_button = layout.end_turn_button
	surrender_button = layout.surrender_button
	hand_view = layout.hand_view
	hand_view.detail_requested.connect(_show_card_detail)
	hand_host = layout.hand_host
	hand_buttons = layout.hand_buttons
	_banner_host = layout.banner_host
	presenter.enemy_info_label = layout.enemy_info_label
	presenter.board_layer = layout.board_layer
	_finish_wiring.call_deferred()
	_layout_hand.call_deferred()


func _finish_wiring() -> void:
	presenter.hand_buttons = hand_buttons
	presenter.frames = frames
	presenter.crystal_host = crystal_host
	presenter.round_label = round_label
	presenter.status_label = status_label
	presenter.log_box = log_box
	presenter.banner_host = _banner_host
	presenter.hand_card_pressed.connect(_on_hand_pressed)
	presenter.hand_drag_started.connect(_on_hand_drag)
	presenter.slot_pressed.connect(_on_slot_pressed)
	presenter.slot_inspect_requested.connect(_on_slot_inspect_requested)
	presenter.hand_dropped.connect(_on_hand_dropped)
	presenter.playback_finished.connect(_playback_finished)


func _layout_hand() -> void:
	if hand_view != null:
		hand_view.layout_hand()


func _reset_hand_pose() -> void:
	if hand_view != null:
		hand_view.reset_pose()


func _update_hand_card_pose(index: int) -> void:
	if hand_view != null:
		hand_view.update_pose(index)


func _sync_hover_with_pointer(enabled: bool) -> void:
	if hand_view != null:
		hand_view.sync_hover_with_pointer(enabled)


# ------------------------------------------------------------------- misc

## Action errors are a development aid. Release builds keep the error sound
## and skip the popup, so the game does not lecture players about misses.
func _show_error(code: String) -> void:
	Sfx.play(self, "error", -4.0)
	if not show_action_errors:
		return
	var popup := _make_error_popup(code)
	add_child(popup)
	UIFactory.popup_centered_sized(popup, Vector2i(420, 170))


func _make_error_popup(code: String) -> AcceptDialog:
	var popup := AcceptDialog.new()
	popup.theme = UIFactory.dark_theme()
	popup.title = "Action not available"
	popup.dialog_text = Layout.error_message(code)
	popup.confirmed.connect(popup.queue_free)
	popup.canceled.connect(popup.queue_free)
	popup.close_requested.connect(popup.queue_free)
	return popup


func _build_error_screen() -> void:
	add_child(BattleErrorScreen.show_error(load_error))
