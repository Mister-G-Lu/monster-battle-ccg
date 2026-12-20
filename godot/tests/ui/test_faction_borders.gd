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
	for card_size in [Vector2(250, 350), Vector2(249, 283), Vector2(208, 237)]:
		card.custom_minimum_size = card_size
		card.size = card_size
		await get_tree().process_frame
		await get_tree().process_frame
		assert_eq(card._title_label.get_line_count(), 1, "name stays on one line at %s" % card_size)
		assert_lte(
			card._footer_label.get_global_rect().end.y,
			card_size.y,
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
