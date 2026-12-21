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


func test_stats_scale_keeps_equipment_button_inside_panel() -> void:
	var unit = UnitView.new()
	unit.stats_scale = 2
	add_child(unit)
	unit.size = UnitView.scaled_panel_size(Vector2(370, 122), 402.0, 2)
	unit.configure({"uid": "unit", "name": "Creature", "hp": 5}, "player", 0, 5, 0)
	unit.attach_item({"uid": "item", "name": "Coat", "type": "armor", "hp": 2})
	await get_tree().process_frame
	assert_true(unit._equipment_tab.show_behind_parent, "2× keeps the bottom equipment tab")
	assert_true(unit._equipment_tab.text.contains("Coat"))
	unit.set_stats_scale(3)
	await get_tree().process_frame
	assert_true(unit._equipment_tab.visible)
	assert_false(unit._equipment_tab.show_behind_parent, "3× gear button draws above the panel")
	var rect: Rect2 = unit._equipment_tab.get_rect()
	assert_lte(rect.end.y, unit.size.y, "3× gear button stays inside the panel")
	assert_lte(rect.end.x, 73.0, "3× gear button stays out of the stat column")
	assert_true(unit._equipment_tab.text.contains("ITEM"))
	assert_true(unit._equipment_tab.tooltip_text.contains("Coat"))
	unit._equipment_tab.pressed.emit()
	assert_not_null(unit._equipment_popup)
	assert_true(unit._equipment_popup.visible)
	unit.set_stats_scale(1)
	assert_true(unit._equipment_tab.show_behind_parent, "1× restores the bottom equipment tab")
	assert_true(unit._equipment_tab.text.contains("Coat"))
	assert_eq(unit._equipment_tab.tooltip_text, "")
	unit.detach_item()
	assert_false(unit._equipment_tab.visible)
	remove_child(unit)
	unit.free()
