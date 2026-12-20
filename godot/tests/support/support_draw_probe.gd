extends Control

## Test helper: draws every requested keyword symbol inside a real _draw call
## so GUTCheck can measure the code-drawn icon paths.

const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")

var keys: Array = []
var radius := 12.0
var draw_count := 0


func _draw() -> void:
	draw_count += 1
	for key in keys:
		KeywordSymbols.draw_icon(self, str(key), Vector2(20, 20), radius, Color.WHITE)
