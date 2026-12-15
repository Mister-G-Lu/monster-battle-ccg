extends PanelContainer

const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const PANEL := Color("#151d30")
const BORDER := Color("#2b3a56")
const TEXT := Color("#edf3ff")
const BLUE := Color("#76bbff")
const RED := Color("#ff7a83")


func configure(title: String, hp: int, max_hp: int, is_player: bool) -> void:
	var accent := BLUE if is_player else RED
	add_theme_stylebox_override("panel", UIFactory.flat_style(PANEL, accent, 9, 2, 0, 0))
	add_theme_constant_override("margin_left", 14)
	add_theme_constant_override("margin_right", 14)
	add_theme_constant_override("margin_top", 11)
	add_theme_constant_override("margin_bottom", 11)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var name_label := UIFactory.label(title, 13, TEXT, true)
	name_label.custom_minimum_size = Vector2(165, 26)
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 22)
	bar.max_value = max_hp
	bar.value = hp
	bar.show_percentage = false
	bar.add_theme_stylebox_override(
		"background", UIFactory.flat_style(Color("#293449"), BORDER, 9, 1, 0, 0)
	)
	bar.add_theme_stylebox_override("fill", UIFactory.flat_style(accent, accent, 9, 1, 0, 0))
	row.add_child(bar)
	var value := UIFactory.label(
		"%d / %d" % [hp, max_hp], 16, TEXT, true, HORIZONTAL_ALIGNMENT_RIGHT
	)
	value.custom_minimum_size = Vector2(82, 24)
	row.add_child(value)
	add_child(row)
