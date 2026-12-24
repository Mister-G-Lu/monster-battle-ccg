extends ColorRect

## Result screen overlay for training and campaign battles. Main captures the
## encounter title before the campaign advances and passes a plain payload;
## this overlay only renders it and emits the chosen navigation intent.

signal primary_pressed
signal menu_pressed

const BattleLog = preload("res://scripts/ui/battle/battle_log.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")

var won := false
var is_campaign := false
var primary_button: Button = null
var menu_button: Button = null
var panel: PanelContainer = null


func _init() -> void:
	name = "ResultOverlay"
	color = Color(0.03, 0.06, 0.06, 0.74)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Hand cards carry small z_index values, so the overlay must sit above them.
	z_index = 100


func present(payload: Dictionary) -> void:
	won = bool(payload.get("won", false))
	is_campaign = bool(payload.get("is_campaign", false))
	var timeout := bool(payload.get("timeout", false))
	var player_left := int(payload.get("player_left", 0))
	var enemy_left := int(payload.get("enemy_left", 0))
	var accent := Layout.C_GOLD if won else Layout.C_RED
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(Color("#15211f"), accent, 18, 2, 38, 30)
	)
	panel.custom_minimum_size = Vector2(430, 0)
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	panel.add_child(stack)
	var kicker := UIFactory.quiet_label(
		str(payload.get("kicker", "SHADOW ROAD")), 16, Color("#d6cfb8"), true
	)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(kicker)
	var heading_text := "VICTORY" if won else "DEFEAT"
	var heading_size := 48
	if timeout:
		heading_text = "TIME LIMIT REACHED"
		heading_size = 34
	var heading := UIFactory.quiet_label(heading_text, heading_size, accent, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(heading)
	var line_text := "The enemy deck is wiped out." if won else "Your forces were wiped out."
	if timeout:
		line_text = str(BattleLog.timeout_outcome(won, player_left, enemy_left).get("log", line_text))
	var line := UIFactory.quiet_label(line_text, 17, Layout.C_TEXT)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(line)
	var stat_panel := PanelContainer.new()
	stat_panel.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(Color("#0f1817"), Color("#33433e"), 12, 1, 18, 12)
	)
	stack.add_child(stat_panel)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stat_panel.add_child(stats)
	stats.add_child(_stat_row("Rounds survived", str(int(payload.get("rounds", 0)))))
	stats.add_child(_stat_row("Your creatures left", "%d" % player_left))
	stats.add_child(_stat_row("Enemy creatures left", "%d" % enemy_left))
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	stack.add_child(buttons)
	var primary_text := "Rematch"
	if timeout and not won:
		primary_text = "Retry encounter"
	elif is_campaign:
		primary_text = "Continue campaign" if won else "Continue"
	primary_button = UIFactory.action_button(primary_text, accent)
	primary_button.custom_minimum_size = Vector2(260, 48)
	var primary_dark := not is_campaign or won
	var primary_color := Color("#1a1d24") if primary_dark else Layout.C_TEXT
	primary_button.add_theme_color_override("font_color", primary_color)
	primary_button.add_theme_color_override("font_hover_color", primary_color)
	primary_button.pressed.connect(func(): primary_pressed.emit())
	buttons.add_child(primary_button)
	menu_button = UIFactory.action_button("Main menu", Layout.C_PANEL_ALT)
	menu_button.custom_minimum_size = Vector2(260, 42)
	menu_button.pressed.connect(func(): menu_pressed.emit())
	buttons.add_child(menu_button)
	panel.scale = Vector2(0.92, 0.92)
	panel.modulate.a = 0.0
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(panel):
		return
	panel.pivot_offset = panel.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _stat_row(caption: String, value: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var left := UIFactory.quiet_label(caption, 16, Color("#c9c6b4"))
	left.autowrap_mode = TextServer.AUTOWRAP_OFF
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right := UIFactory.quiet_label(value, 16, Layout.C_TEXT, true)
	right.autowrap_mode = TextServer.AUTOWRAP_OFF
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(right)
	return row
