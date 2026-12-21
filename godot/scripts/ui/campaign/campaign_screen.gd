extends RefCounted

## Base for campaign screen builders. The menu host owns lifecycle, phase
## transitions and popups; builders only lay out widgets into its body.

var menu


func _init(menu_ref) -> void:
	menu = menu_ref
