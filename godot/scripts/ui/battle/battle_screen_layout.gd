extends RefCounted

## Builds the code-driven battle screen widgets and placement.
## Main owns flow, input and wiring; this helper owns layout construction so the
## scene script stays a thin composition root.

const BattleTable = preload("res://scripts/ui/common/battle_table.gd")
const BattleEffects = preload("res://scripts/ui/battle/battle_effects.gd")
const BattleHandView = preload("res://scripts/ui/battle/battle_hand_view.gd")
const CrystalGem = preload("res://scripts/ui/battle/crystal_gem.gd")
const LaneSlot = preload("res://scripts/ui/battle/lane_slot.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const BattleLog = preload("res://scripts/ui/battle/battle_log.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")


static func build(
	host: Control,
	setup: Dictionary,
	campaign_battle: bool,
	battle_log: BattleLog,
	on_settings: Callable,
	on_sacrifice: Callable,
	on_end_turn: Callable,
	is_locked: Callable
) -> Dictionary:
	var background := BattleTable.new()
	background.name = "BattleTable"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(background)

	var frames := {"player": [], "enemy": []}
	var enemy_caption := _quiet_label(
		str(setup.get("enemy_name", "OPPONENT")).to_upper() if campaign_battle else "OPPONENT",
		11, Color("#e9c5a0"), true)
	_place(host, enemy_caption, Vector2(0.115, 0.145), Vector2(0.18, 0.035))
	var player_caption := _quiet_label("YOUR CREATURES", 11, Color("#c5d5a7"), true)
	_place(host, player_caption, Vector2(0.115, 0.410), Vector2(0.22, 0.035))

	var enemy_row := _build_terrain_row("enemy", frames)
	_place(host, enemy_row, Vector2(0.105, 0.18), Vector2(0.79, 0.20))
	var player_row := _build_terrain_row("player", frames)
	_place(host, player_row, Vector2(0.105, 0.44), Vector2(0.79, 0.20))

	var enemy_info := _quiet_label("ENEMY DECK", 15, Color("#f3d79b"), true)
	enemy_info.autowrap_mode = TextServer.AUTOWRAP_OFF
	_place(host, enemy_info, Vector2(0.035, 0.025), Vector2(0.36, 0.05))
	var round_label := _quiet_label("ROUND 01", 12, Color("#f3d79b"), true)
	round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(host, round_label, Vector2(0.42, 0.035), Vector2(0.16, 0.035))
	var settings_button := _button("SETTINGS", Layout.C_PANEL_ALT)
	settings_button.pressed.connect(on_settings)
	_place(host, settings_button, Vector2(0.615, 0.025), Vector2(0.10, 0.045))
	var speed_label := _quiet_label("SPEED  ×1.0", 11, Layout.C_MUTED, true)
	speed_label.name = "SpeedBadge"
	speed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(host, speed_label, Vector2(0.725, 0.025), Vector2(0.15, 0.045))
	var status_label := _quiet_label("", 11, Color("#e4dfc8"))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(host, status_label, Vector2(0.28, 0.075), Vector2(0.44, 0.03))

	var crystal_host := CrystalGem.new()
	crystal_host.name = "CrystalGem"
	_place(host, crystal_host, Layout.CRYSTAL_ANCHOR, Layout.CRYSTAL_SPAN)

	var log_panel := battle_log.build_panel()
	_place(host, log_panel, Vector2(0.9, 0.105), Vector2(0.095, 0.575))

	var sacrifice_button := _button("SACRIFICE", Color("#34352d"))
	sacrifice_button.custom_minimum_size = Vector2(142, 42)
	sacrifice_button.pressed.connect(on_sacrifice)
	_place(host, sacrifice_button, Vector2(0.035, 0.93), Vector2(0.10, 0.052))
	var end_turn_button := _button("END TURN  →", Color("#d8aa5c"))
	end_turn_button.custom_minimum_size = Vector2(150, 46)
	end_turn_button.add_theme_color_override("font_color", Color("#1a1d24"))
	end_turn_button.pressed.connect(on_end_turn)
	_place(host, end_turn_button, Layout.END_TURN_ANCHOR, Layout.END_TURN_SPAN)
	var surrender_button := Button.new()
	surrender_button.visible = false
	host.add_child(surrender_button)

	var board_layer := Control.new()
	board_layer.name = "BoardLayer"
	board_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(board_layer)
	var banner_host := BattleEffects.build_banner()
	board_layer.add_child(banner_host)
	var hand_view := BattleHandView.new()
	hand_view.is_locked = is_locked
	_place(host, hand_view, Layout.HAND_ANCHOR, Layout.HAND_SPAN)

	return {
		"frames": frames,
		"enemy_info_label": enemy_info,
		"round_label": round_label,
		"settings_button": settings_button,
		"speed_label": speed_label,
		"status_label": status_label,
		"crystal_host": crystal_host,
		"log_box": battle_log.log_box,
		"sacrifice_button": sacrifice_button,
		"end_turn_button": end_turn_button,
		"surrender_button": surrender_button,
		"board_layer": board_layer,
		"banner_host": banner_host,
		"hand_view": hand_view,
		"hand_host": hand_view,
		"hand_buttons": hand_view.hand_buttons,
	}


static func _build_terrain_row(side: String, frames: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "%s_terrain" % side
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	# Engine position 0 is the front. Place it between the two rear positions.
	for pos in [1, 0, 2]:
		var slab := LaneSlot.new()
		slab.name = "%s_slot_%d" % [side, pos]
		slab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slab.custom_minimum_size = Vector2(0, 156)
		slab.configure(side, pos)
		row.add_child(slab)
		frames[side].append(slab)
	frames[side] = [frames[side][1], frames[side][0], frames[side][2]]
	return row


static func _quiet_label(text_value: String, font_size: int, color: Color, bold := false) -> Label:
	return UIFactory.quiet_label(text_value, font_size, color, bold)


static func _button(text_value: String, background: Color) -> Button:
	return UIFactory.action_button(text_value, background)


static func _place(host: Control, control: Control, anchor: Vector2, span: Vector2) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	control.anchor_left = anchor.x
	control.anchor_top = anchor.y
	control.anchor_right = anchor.x + span.x
	control.anchor_bottom = anchor.y + span.y
	control.offset_left = 0
	control.offset_top = 0
	control.offset_right = 0
	control.offset_bottom = 0
	host.add_child(control)
