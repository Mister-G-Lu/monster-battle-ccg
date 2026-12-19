extends RefCounted

## Shared UI setup helpers for GUT suites.

const UnitView = preload("res://scripts/ui/unit_view.gd")


## Add a player War unit panel with the standard test size and configure it.
static func add_unit(parent: Node, card: Dictionary) -> UnitView:
	var unit := UnitView.new()
	parent.add_child(unit)
	unit.size = Vector2(280, 106)
	unit.configure(card, "player", 0, 4, 0)
	return unit
