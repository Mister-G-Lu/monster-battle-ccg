extends Control

## One code-drawn keyword symbol. Used by card faces, unit panels and the
## keyword detail popup.

const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")

var keyword := ""
var color := Color.WHITE
var icon_size := 18.0


func _init(new_keyword: String = "", tint: Color = Color.WHITE, px: float = 18.0) -> void:
	keyword = new_keyword
	color = tint
	icon_size = px
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var side := minf(size.x, size.y)
	if side <= 0.0:
		side = icon_size
	KeywordSymbols.draw_icon(self, keyword, size * 0.5, side * 0.5, color)
