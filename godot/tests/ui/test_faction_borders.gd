extends GutTest

## Faction readability: every border (hand card, unit panel, equipment tab)
## carries the full faction colour, and the card/unit labels name the faction.
## Also checks the illustrated forest backdrop used by the battle screen.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const UiFixture = preload("res://tests/support/ui_support.gd")
const BattleTable = preload("res://scripts/ui/common/battle_table.gd")


func _war_card() -> Dictionary:
	return {
		"uid": "c1",
		"id": "1",
		"name": "Ash Guard",
		"type": "monster",
		"cost": 2,
		"hp": 4,
		"tint": "#e06c60",
		"kind_list": ["war"],
		"quality": "normal",
		"power_list": [{"name": "melee", "value": 2}],
	}


func _dual_card() -> Dictionary:
	return {
		"uid": "d1",
		"id": "190101",
		"name": "Briar Oathkeeper",
		"type": "monster",
		"cost": 5,
		"hp": 7,
		"tint": "#e06c60",
		"kind_list": ["war", "nature"],
		"quality": "epic",
		"lore": "A shared oath binds two banners.",
		"power_list": [{"name": "melee", "value": 2}, {"name": "reach", "value": 1}],
	}


func _equip_card() -> Dictionary:
	return {
		"uid": "i1",
		"id": "2",
		"name": "Moss Cloak",
		"type": "armor",
		"cost": 1,
		"hp": 2,
		"tint": "#58c78a",
		"kind_list": ["nature"],
		"quality": "rare",
		"power_list": [{"name": "thorns", "value": 1}],
	}


func test_faction_helpers_cover_every_faction() -> void:
	var expected := {
		"war": "#e06c60",
		"nature": "#58c78a",
		"balance": "#b48ae0",
		"chaos": "#e0a458",
		"fortune": "#5aa7e8",
		"all": "#9aa7bd",
	}
	for faction in expected:
		var card := {"kind_list": [faction], "tint": expected[faction]}
		assert_eq(UIFactory.faction_id(card), faction)
		assert_eq(UIFactory.faction_color(card), Color(expected[faction]))
		assert_ne(UIFactory.faction_name(card), "")
	assert_eq(UIFactory.faction_name({"kind_list": ["all"]}), "Neutral")
	assert_eq(UIFactory.faction_name(_war_card()), "War")
	# Missing tint/kind data falls back to the faction table, never crashes.
	assert_eq(UIFactory.faction_color({"kind_list": ["nature"]}), Color("#58c78a"))
	assert_eq(UIFactory.faction_color({}), Color("#9aa7bd"))
	assert_eq(UIFactory.faction_name({}), "Neutral")


func test_card_view_fits_long_titles_without_clipping() -> void:
	var card = CardView.new()
	card.size = Vector2(250, 350)
	add_child(card)
	card.configure(
		{
			"uid": "long_title",
			"id": "long_title",
			"name": "Triglodite Marauders",
			"type": "monster",
			"cost": 2,
			"hp": 4,
			"tint": "#e06c60",
			"kind_list": ["war"],
			"power_list": [],
		},
		0,
		false,
		true
	)
	assert_eq(card._title_label.text, "Triglodite Marauders")
	assert_false(card._title_label.clip_text)
	assert_ne(card._title_label.text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS)
	assert_eq(card._gem.size_flags_vertical, Control.SIZE_SHRINK_CENTER)
	for card_size in [Vector2(282, 306), Vector2(262, 367), Vector2(250, 350), Vector2(208, 232)]:
		card.custom_minimum_size = card_size
		card.size = card_size
		await get_tree().process_frame
		await get_tree().process_frame
		assert_gte(card._title_label.get_theme_font_size("font_size"), CardView.MIN_FONT_SIZE, "title keeps at least 16px at %s" % card_size)
		assert_lte(card._title_label.get_line_count(), 2, "long name wraps at most two lines at %s" % card_size)
		assert_lte(card._margin.get_combined_minimum_size().y, card_size.y + 0.5, "card face fits its height at %s" % card_size)
		assert_lte(
			card._footer_label.get_global_rect().end.y,
			card._surface.get_global_rect().end.y + 0.5,
			"long title must not push the footer out of %s" % card_size
		)
	remove_child(card)
	card.free()


func test_card_view_border_uses_full_faction_color() -> void:
	var card = CardView.new()
	add_child(card)
	card.configure(_war_card(), 0, false, true)
	var style := card._surface.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(style.border_color, Color("#e06c60"))
	assert_eq(style.border_width_left, 4)
	assert_eq(style.border_width_right, 4)
	assert_eq(style.border_width_top, 4)
	assert_eq(style.border_width_bottom, 4)
	assert_true(card._type_label.text.contains("CREATURE"))
	assert_true(card._type_label.text.contains("WAR"))
	assert_true(card.tooltip_text.contains("War"))
	assert_eq(card._type_label.get_theme_color("font_color"), Color("#e06c60").darkened(0.52))
	var gem := card._gem.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(gem.border_color, Color("#e06c60").lightened(0.2))
	# Selected cards thicken and brighten the same faction border.
	card.configure(_war_card(), 0, true, true)
	var selected := card._surface.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(selected.border_color, Color("#e06c60").lightened(0.14))
	assert_eq(selected.border_width_left, 6)
	assert_eq(selected.border_width_bottom, 6)
	# A different faction gets its own colour and label.
	card.configure(_equip_card(), 1, false, true)
	var nature := card._surface.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(nature.border_color, Color("#58c78a"))
	assert_true(card._type_label.text.contains("ARMOR"))
	assert_true(card._type_label.text.contains("NATURE"))
	# Empty slots reset to the neutral parchment frame.
	card.configure({}, -1, false, false)
	var empty := card._surface.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(empty.border_color, Color("#806c4a"))
	assert_eq(empty.border_width_left, 2)
	remove_child(card)
	card.free()


func test_unit_and_equipment_use_faction_borders() -> void:
	var unit = UiFixture.add_unit(self, _war_card())
	assert_eq(unit._style.border_color, Color("#e06c60"))
	assert_eq(unit._style.border_width_left, 3)
	assert_eq(unit._style.border_width_top, 3)
	assert_true(unit._powers_label.text.contains("WAR"))
	var tab_initial := unit._equipment_tab.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(tab_initial.border_color, Color("#e06c60").lightened(0.08))
	unit.attach_item(_equip_card())
	var tab := unit._equipment_tab.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(tab.border_color, Color("#58c78a").lightened(0.08))
	assert_true(unit._equipment_tab.text.contains("Moss Cloak"))
	assert_true(unit._equipment_tab.text.contains("NATURE"))
	unit.detach_item()
	var reset := unit._equipment_tab.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(reset.border_color, Color("#e06c60").lightened(0.08))
	remove_child(unit)
	unit.free()


func test_dual_faction_cards_use_split_frame_and_both_names() -> void:
	var dual := _dual_card()
	assert_eq(UIFactory.faction_ids(dual), ["war", "nature"])
	assert_eq(UIFactory.faction_name(dual), "War / Nature")
	assert_eq(UIFactory.faction_color(dual), Color("#e06c60"))
	assert_eq(UIFactory.faction_colors(dual), [Color("#e06c60"), Color("#58c78a")])
	assert_eq(UIFactory.faction_colors({"kind_list": ["fortune", "chaos"]}), [Color("#5aa7e8"), Color("#e0a458")])
	assert_eq(UIFactory.faction_colors(_war_card()), [Color("#e06c60")])
	assert_eq(UIFactory.faction_colors({"kind_list": ["all"]}), [Color("#9aa7bd")])
	assert_eq(UIFactory.faction_id(dual), "war")
	assert_eq(UIFactory.faction_id({"kind_list": ["bogus"]}), "all")
	assert_eq(UIFactory.faction_id({}), "all")
	assert_eq(UIFactory.faction_name({"kind_list": ["bogus"]}), "Neutral")
	# Guard branches return before drawing; no canvas draw call is made outside _draw.
	var probe_control := Control.new()
	add_child(probe_control)
	UIFactory.draw_dual_frame(null, Vector2(100, 100), [Color.RED, Color.BLUE], 10.0, 4.0)
	UIFactory.draw_dual_frame(probe_control, Vector2(100, 100), [Color.RED], 10.0, 4.0)
	UIFactory.draw_dual_frame(probe_control, Vector2(2, 2), [Color.RED, Color.BLUE], 10.0, 4.0)
	remove_child(probe_control)
	probe_control.free()
	var card = CardView.new()
	card.size = Vector2(208, 237)
	add_child(card)
	card.configure(dual, 0, false, true)
	assert_eq(card._dual_colors.size(), 2)
	assert_true(card._dual_frame.visible)
	assert_true(card._type_label.text.contains("WAR / NATURE"))
	assert_eq(card._type_label.get_theme_font_size("font_size"), CardView.MIN_FONT_SIZE)
	var type_font: Font = card._type_label.get_theme_font("font")
	var type_width := type_font.get_string_size(card._type_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, CardView.MIN_FONT_SIZE).x
	assert_lte(type_width, (card.size.x - 16.0) * 2.0, "dual type line fits on at most two lines")
	assert_true(card.tooltip_text.contains("War / Nature"))
	assert_true(card.tooltip_text.contains("lore and keyword details"))
	card.configure(dual, 0, true, true)
	assert_true(card._dual_frame.visible, "selected dual card keeps the split frame")
	await get_tree().process_frame
	await get_tree().process_frame
	card.configure(_war_card(), 0, false, true)
	assert_false(card._dual_frame.visible)
	assert_eq(card._dual_colors.size(), 1)
	assert_eq(card._type_label.get_theme_font_size("font_size"), CardView.MIN_FONT_SIZE)
	card.configure({}, -1, false, false)
	assert_false(card._dual_frame.visible)
	assert_eq(card._dual_colors.size(), 0)
	remove_child(card)
	card.free()
	var unit = UiFixture.add_unit(self, dual)
	assert_eq(unit._faction_colors.size(), 2)
	assert_true(unit._powers_label.text.contains("WAR / NATURE"))
	await get_tree().process_frame
	await get_tree().process_frame
	remove_child(unit)
	unit.free()


func test_battle_table_loads_illustrated_arena() -> void:
	assert_true(FileAccess.file_exists(BattleTable.ART_PATH))
	var table = BattleTable.new()
	add_child(table)
	table.size = Vector2(800, 450)
	assert_not_null(table._art)
	assert_not_null(table._art.texture)
	assert_eq(table._art.texture, BattleTable._art_texture(), "texture is cached")
	assert_eq(table._art.texture.get_size(), Vector2(1600, 900))
	assert_true(table._art.show_behind_parent)
	assert_eq(table._art.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	assert_eq(table._art.expand_mode, TextureRect.EXPAND_IGNORE_SIZE)
	assert_eq(table._art.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	# A frame tick exercises the animated overlay without errors.
	table._process(0.016)
	remove_child(table)
	table.free()
