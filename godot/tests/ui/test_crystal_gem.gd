extends GutTest

## The blue crystal hexagon that shows the player's crystals beside the hand.

const CrystalGem = preload("res://scripts/ui/battle/crystal_gem.gd")

var _gem: CrystalGem


func after_each() -> void:
	if _gem != null and is_instance_valid(_gem):
		_gem.free()
	_gem = null


func _make_gem() -> CrystalGem:
	_gem = CrystalGem.new()
	_gem.size = Vector2(184, 189)
	add_child(_gem)
	return _gem


func test_shows_value_and_clamps_negative_numbers() -> void:
	var gem := _make_gem()
	gem.set_value(6)
	assert_eq(gem.value, 6)
	assert_eq(gem._value_label.text, "6")
	assert_eq(gem._caption_label.text, "CRYSTALS")
	gem.set_value(-4)
	assert_eq(gem.value, 0)
	assert_eq(gem._value_label.text, "0")


func test_two_digit_values_use_a_smaller_font() -> void:
	var gem := _make_gem()
	gem.set_value(9)
	var single_digit: int = gem._value_label.get_theme_font_size("font_size")
	gem.set_value(12)
	var double_digit: int = gem._value_label.get_theme_font_size("font_size")
	assert_lt(double_digit, single_digit, "two-digit totals must still fit inside the gem")
	gem.set_value(120)
	assert_lt(gem._value_label.get_theme_font_size("font_size"), double_digit)


func test_gem_and_caption_fit_inside_the_widget() -> void:
	var gem := _make_gem()
	var center: Vector2 = gem._gem_center()
	var radius: float = gem._gem_radius()
	assert_gt(radius, 50.0, "the hexagon must be big and obvious")
	assert_gte(center.y - radius * 1.07, 0.0, "glow/rim stays inside the top edge")
	assert_lte(center.x + radius * 0.866 * 1.07, gem.size.x)
	assert_gte(center.x - radius * 0.866 * 1.07, 0.0)
	var caption_bottom: float = gem._caption_label.position.y + gem._caption_label.size.y
	assert_lte(caption_bottom, gem.size.y, "CRYSTALS caption stays inside the widget")
	assert_lte(center.y + radius * 1.07, gem._caption_label.position.y)
	assert_lt(gem.gem_top_center().y, center.y, "float anchor sits above the gem center")
