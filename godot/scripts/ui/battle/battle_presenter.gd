extends Node

## Composition root for battle presentation.
##
## The engine mutates its state synchronously; this node forwards input
## signals and exposes a stable facade while focused helpers own the work:
##   board_view : BoardView - unit views, geometry, board tweens
##   hud        : HudView   - hand, totals, crystals, status
##   battle_log : BattleLog - combat log widget and line wording
##   effects    : BattleEffects   - feedback tweens and floating text
##   playback   : BattlePlayback  - command queue and command handlers
## Playback drains the engine command stream, then syncs from the engine when
## the queue empties so visual drift can never corrupt game state.

signal hand_card_pressed(hand_index: int)
signal hand_drag_started(hand_index: int)
signal slot_pressed(side: String, pos: int)
signal slot_inspect_requested(side: String, pos: int)
signal hand_dropped(hand_index: int, side: String, pos: int, card_uid: String)
signal playback_finished()
signal battle_over(winner: String)

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const BoardView = preload("res://scripts/ui/battle/battle_board_view.gd")
const HudView = preload("res://scripts/ui/battle/battle_hud_view.gd")
const BattlePlayback = preload("res://scripts/ui/battle/battle_playback.gd")
const BattleEffects = preload("res://scripts/ui/battle/battle_effects.gd")
const BattleLog = preload("res://scripts/ui/battle/battle_log.gd")
const CrystalGem = preload("res://scripts/ui/battle/crystal_gem.gd")

var engine: BattleEngine = null
var speed: float = 1.0:
	set(value):
		speed = value
		if playback != null:
			playback.speed = value
		if board_view != null:
			board_view.speed = value
		if hud != null:
			hud.speed = value
		if effects != null:
			effects.speed = value

var board_view: BoardView
var hud: HudView
var effects: BattleEffects = BattleEffects.new()
var battle_log: BattleLog = BattleLog.new()
var playback: BattlePlayback

# Facade properties keep main.gd and tests on one stable presenter API.
var board_layer: Control:
	get:
		return board_view.board_layer
	set(value):
		board_view.board_layer = value
var frames: Dictionary:
	get:
		return board_view.frames
	set(value):
		board_view.frames = value
var units: Dictionary:
	get:
		return board_view.units
var hand_buttons: Array:
	get:
		return hud.hand_buttons
	set(value):
		hud.hand_buttons = value
var crystal_host: CrystalGem:
	get:
		return hud.crystal_host
	set(value):
		hud.crystal_host = value
var round_label: Label:
	get:
		return hud.round_label
	set(value):
		hud.round_label = value
var status_label: Label:
	get:
		return hud.status_label
	set(value):
		hud.status_label = value
var enemy_info_label: Label:
	get:
		return hud.enemy_info_label
	set(value):
		hud.enemy_info_label = value
var log_box: VBoxContainer:
	get:
		return battle_log.log_box
	set(value):
		battle_log.log_box = value
var banner_host: Control:
	get:
		return effects.banner_host
	set(value):
		effects.banner_host = value
var hand_cards: Dictionary:
	get:
		return hud.hand_cards
var totals: Dictionary:
	get:
		return hud.totals
var crystals: Dictionary:
	get:
		return hud.crystals
var busy: bool:
	get:
		return playback.busy
	set(value):
		playback.busy = value


func _init() -> void:
	playback = BattlePlayback.new()
	playback.name = "Playback"
	add_child(playback)
	board_view = BoardView.new()
	board_view.name = "BoardView"
	add_child(board_view)
	hud = HudView.new()
	playback.bind(board_view, hud, effects, battle_log)
	playback.battle_over.connect(_on_playback_battle_over)
	playback.playback_finished.connect(_on_playback_finished)
	playback.speed = speed
	board_view.speed = speed
	hud.speed = speed
	effects.speed = speed


func _on_playback_battle_over(winner: String) -> void:
	battle_over.emit(winner)


func _on_playback_finished() -> void:
	playback_finished.emit()


# ---------------------------------------------------------------- lifecycle

func setup(new_engine: BattleEngine) -> void:
	engine = new_engine
	playback.setup(new_engine)
	board_view.clear_units()
	hud.reset_hud()
	effects.host = self
	effects.board_layer = board_layer
	effects.banner_host = banner_host
	effects.speed = speed
	effects.reset()
	_connect_once()


func _connect_once() -> void:
	for index in range(hand_buttons.size()):
		var button = hand_buttons[index]
		if not button.card_selected.is_connected(_on_hand_pressed):
			button.card_selected.connect(_on_hand_pressed)
		if not button.card_drag_started.is_connected(_on_hand_drag):
			button.card_drag_started.connect(_on_hand_drag)
	for side in ["player", "enemy"]:
		for frame in frames[side]:
			if not frame.slot_clicked.is_connected(_on_slot_pressed):
				frame.slot_clicked.connect(_on_slot_pressed)
			if not frame.slot_inspect_requested.is_connected(_on_slot_inspect_requested):
				frame.slot_inspect_requested.connect(_on_slot_inspect_requested)
			if not frame.card_dropped.is_connected(_on_slot_dropped):
				frame.card_dropped.connect(_on_slot_dropped)


func _on_hand_pressed(index: int) -> void:
	hand_card_pressed.emit(index)


func _on_hand_drag(index: int) -> void:
	hand_drag_started.emit(index)


func _on_slot_pressed(side: String, pos: int) -> void:
	slot_pressed.emit(side, pos)


func _on_slot_inspect_requested(side: String, pos: int) -> void:
	slot_inspect_requested.emit(side, pos)


func _on_slot_dropped(hand_index: int, side: String, pos: int, uid: String) -> void:
	hand_dropped.emit(hand_index, side, pos, uid)


## Enqueue engine commands; drains one at a time with tweens.
func enqueue(commands: Array) -> void:
	playback.enqueue(commands)


## Stop queued playback and clear transient feedback (used by UI/tests).
func pause_playback() -> void:
	effects.reset()
	playback.clear_pending()


# ---------------------------------------------------------------- rendering

## Main calls this after selection/target changes. `interactive` is false
## while a batch of commands is still playing. In sacrifice mode any held
## card becomes selectable regardless of cost or targets.
func render_hand(
	selected: int, targets: Dictionary, interactive: bool, sacrifice_mode: bool = false
) -> void:
	hud.render_hand(engine, selected, targets, interactive, sacrifice_mode, board_view.frames)


func set_targets(targets: Dictionary) -> void:
	hud.set_targets(targets, board_view.frames)


func set_status(text_value: String) -> void:
	hud.set_status(text_value)


## Apply the saved/selected monster stats size to live and future board units.
func set_stats_scale(scale: int) -> void:
	if board_view != null:
		board_view.apply_stats_scale(scale)
