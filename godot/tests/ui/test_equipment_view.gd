extends GutTest

const UnitView = preload("res://scripts/ui/battle/unit_view.gd")


func test_equipment_tab_opens_card_and_clears_on_detach() -> void:
	var unit = UnitView.new()
	add_child(unit)
	unit.size = Vector2(280, 106)
	unit.configure({"uid": "unit", "name": "Creature", "hp": 5}, "player", 0, 5, 0)
	assert_false(unit._equipment_tab.visible)
	var item := {"uid": "item", "name": "Coat", "type": "armor", "hp": 2}
	unit.attach_item(item)
	assert_true(unit._equipment_tab.visible)
	assert_true(unit._equipment_tab.text.contains("Coat"))
	assert_true(unit._equipment_tab.position.y < unit.size.y)
	unit._equipment_tab.pressed.emit()
	assert_not_null(unit._equipment_popup)
	assert_true(unit._equipment_popup.visible)
	unit.detach_item()
	assert_false(unit._equipment_tab.visible)
	assert_false(unit._equipment_popup.visible)
	unit.free()
