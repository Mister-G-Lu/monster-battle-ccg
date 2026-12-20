extends PanelContainer

## Wipeout meter for one side: remaining monsters anywhere (hand + draw
## pile + board) against the size the side started with. The bar hits zero
## the moment the deck is wiped out.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")

const TEXT := Color("#f1ecd9")
const BORDER := Color("#46574d")
const PANEL := Color("#172323")
const BLUE := Color("#81c7bd")
const RED := Color("#e37d62")
const GOLD := Color("#d8aa5c")


func configure(title: String, value: int, max_value: int, is_player: bool) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var accent := BLUE if is_player else RED
	add_theme_stylebox_override("panel", UIFactory.flat_style(PANEL, accent, 9, 2, 0, 0))
	add_theme_constant_override("margin_left", 14)
	add_theme_constant_override("margin_right", 14)
	add_theme_constant_override("margin_top", 8)
	add_theme_constant_override("margin_bottom", 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var name_label := UIFactory.label(title, 13, TEXT, true)
	name_label.custom_minimum_size = Vector2(180, 24)
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 20)
	bar.max_value = maxf(1.0, float(max_value))
	bar.value = float(value)
	bar.show_percentage = false
	bar.add_theme_stylebox_override(
		"background", UIFactory.flat_style(Color("#293449"), BORDER, 9, 1, 0, 0)
	)
	bar.add_theme_stylebox_override(
		"fill", UIFactory.flat_style(GOLD if value <= 3 else accent, accent, 9, 1, 0, 0)
	)
	row.add_child(bar)
	var caption := UIFactory.label(
		"%d / %d LEFT" % [value, max_value], 14, TEXT, true, HORIZONTAL_ALIGNMENT_RIGHT
	)
	caption.custom_minimum_size = Vector2(120, 22)
	row.add_child(caption)
	add_child(row)
