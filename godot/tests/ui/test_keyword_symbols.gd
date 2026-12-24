extends GutTest

## Keyword symbols: every keyword in the card data has a symbol and a full
## explanation; card faces and unit panels show symbols; clicking the card or
## the unit "?" button opens the full explanation popup.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const KeywordSymbols = preload("res://scripts/ui/cards/keyword_symbols.gd")
const KeywordIconDrawer = preload("res://scripts/ui/cards/keyword_icon_drawer.gd")
const KeywordIcon = preload("res://scripts/ui/cards/keyword_icon.gd")
const KeywordStrip = preload("res://scripts/ui/cards/keyword_strip.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const CardDetailPopup = preload("res://scripts/ui/cards/card_detail_popup.gd")
const UnitView = preload("res://scripts/ui/battle/unit_view.gd")
const BattleModel = preload("res://scripts/core/battle_model.gd")
const DrawProbe = preload("res://tests/support/support_draw_probe.gd")
const UiFixture = preload("res://tests/support/ui_support.gd")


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
		"description": "Melee 2 · Trample 1",
		"power_list": [
			{"name": "melee", "value": 2},
			{"name": "trample", "value": 1},
		],
	}


func _assert_min_fonts(node: Node, minimum: int, context: String) -> void:
	if node is Label:
		assert_gte((node as Label).get_theme_font_size("font_size"), minimum, "%s label text stays readable" % context)
	elif node is Button and not (node as Button).text.is_empty():
		assert_gte((node as Button).get_theme_font_size("font_size"), minimum, "%s button text stays readable" % context)
	for child in node.get_children():
		_assert_min_fonts(child, minimum, context)


func _label_texts(node: Node) -> Array:
	var texts: Array = []
	for child in node.get_children():
		if child is Label:
			texts.append((child as Label).text)
	return texts


func _load_power_names(path: String) -> Array:
	var names: Array = []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		for card in parsed.get("cards", []):
			if not card is Dictionary:
				continue
			for power in card.get("power_list", []):
				if power is Dictionary:
					var pname := str(power.get("name", ""))
					if not pname.is_empty() and pname not in names:
						names.append(pname)
	return names


func test_every_card_keyword_and_status_has_symbol_and_explanation() -> void:
	var names: Array = []
	for pname in _load_power_names("res://data/cards.json"):
		if pname not in names:
			names.append(pname)
	assert_gt(names.size(), 30, "card data should contain the full keyword set")
	for pname in names:
		assert_true(KeywordSymbols.has_keyword(pname), "missing keyword metadata: %s" % pname)
		assert_false(KeywordSymbols.display_name(pname).is_empty(), "missing name: %s" % pname)
		assert_false(KeywordSymbols.explanation(pname).is_empty(), "missing explanation: %s" % pname)
		assert_ne(KeywordSymbols.explanation(pname), "No description available.", "missing explanation: %s" % pname)
	for status in [
		BattleModel.ST_SILENCED,
		BattleModel.ST_DISEASED,
		BattleModel.ST_DEMORALIZED,
		BattleModel.ST_ANTIMAGICD,
		BattleModel.ST_RALLIED,
		BattleModel.ST_CHARGED,
		BattleModel.ST_CAUTIOUS,
	]:
		assert_true(KeywordSymbols.has_keyword(status), "missing status metadata: %s" % status)
		assert_ne(KeywordSymbols.explanation(status), "No description available.")


func test_explanations_and_values_match_card_type() -> void:
	# dup-ok: uniform keyword explanation assertions share one table shape
	assert_true(KeywordSymbols.explanation("crystal", "consume", false, true).contains("Sacrificing"))
	assert_true(KeywordSymbols.explanation("crystal", "armor").contains("sacrificed from hand"))
	assert_true(KeywordSymbols.explanation("crystal", "unit").contains("No effect while equipped"))
	assert_true(KeywordSymbols.explanation("heal", "armor").contains("Not active"))
	assert_true(KeywordSymbols.explanation("heal", "consume").contains("Heals"))
	assert_true(KeywordSymbols.explanation("heal", "consume").contains("Disease"))
	assert_true(KeywordSymbols.explanation("demoralize", "monster").contains("Disease"))
	assert_true(KeywordSymbols.explanation("diseased", "unit").contains("Heal"))
	var disease_consume: String = KeywordSymbols.explanation("disease", "consume")
	assert_true(disease_consume.contains("Applies Diseased"))
	assert_true(disease_consume.contains("Heal or Heal All"))
	assert_false(disease_consume.contains("Melee and ranged hits"))
	assert_true(KeywordSymbols.explanation("disease", "monster").contains("Melee and ranged hits"))
	assert_true(KeywordSymbols.explanation("disease_all", "consume").contains("Diseased"))
	assert_true(KeywordSymbols.explanation("disease_all", "monster").contains("Not active"))
	assert_true(KeywordSymbols.explanation("boost", "monster").contains("equipped"))
	assert_true(KeywordSymbols.explanation("boost", "unit", true).contains("equipped unit"))
	assert_false(KeywordSymbols.uses_value("counter", "monster"))
	assert_false(KeywordSymbols.uses_value("disease", "monster"))
	assert_false(KeywordSymbols.uses_value("heal", "armor"))
	assert_true(KeywordSymbols.uses_value("melee", "monster"))
	assert_true(KeywordSymbols.uses_value("crystal", "consume"))
	assert_true(KeywordSymbols.uses_value("heal", "consume"))
	assert_false(KeywordSymbols.uses_value("boost", "unit", false))
	assert_true(KeywordSymbols.uses_value("boost", "unit", true))
	assert_false(KeywordSymbols.uses_value("crystal", "unit"))
	assert_false(KeywordSymbols.uses_value("hexed", "monster"))
	assert_false(KeywordSymbols.uses_value("unhealable", "monster"))
	assert_true(KeywordSymbols.is_active("hexed", "unit"))
	assert_true(KeywordSymbols.is_active("unhealable", "unit"))
	assert_true(KeywordSymbols.explanation("hexed", "monster").contains("double damage"))
	assert_true(KeywordSymbols.explanation("unhealable", "monster").contains("cannot be healed"))
	assert_true(KeywordSymbols.is_active("decay", "armor"))
	assert_true(KeywordSymbols.is_active("decay", "equip"))
	assert_false(KeywordSymbols.is_active("decay", "monster"))
	assert_false(KeywordSymbols.is_active("decay", "consume"))
	assert_false(KeywordSymbols.is_active("decay", "unit", false))
	assert_true(KeywordSymbols.is_active("decay", "unit", true))
	assert_true(KeywordSymbols.uses_value("decay", "armor"))
	assert_true(KeywordSymbols.uses_value("decay", "equip"))
	assert_true(KeywordSymbols.uses_value("decay", "unit", true))
	assert_false(KeywordSymbols.uses_value("decay", "monster"))
	assert_true(KeywordSymbols.explanation("decay", "armor").contains("Destroyed after X turns"))
	assert_true(KeywordSymbols.explanation("decay", "monster").contains("Not active"))
	assert_eq(KeywordSymbols.icon_key("decay"), "decay")
	# A strip with consume-only/non-scaling keywords shows symbols but no numbers.
	var strip = KeywordStrip.new()
	add_child(strip)
	strip.set_keywords(
		[
			{"name": "destroy", "value": 1},
			{"name": "heal", "value": 2},
			{"name": "counter", "value": 3},
		],
		Color.WHITE,
		"",
		16.0,
		11,
		"armor"
	)
	var labels: Array = []
	for child in strip.get_children():
		if child is Label:
			labels.append((child as Label).text)
	assert_eq(labels.size(), 0)
	remove_child(strip)
	strip.free()
	# The popup uses the same context-aware text and hides ignored values.
	var popup = CardDetailPopup.new()
	add_child(popup)
	popup.build_details(
		{
			"name": "Thief Cloak",
			"type": "armor",
			"cost": 1,
			"hp": 2,
			"tint": "#9aa7bd",
			"kind_list": ["all"],
			"power_list": [
				{"name": "destroy", "value": 1},
				{"name": "heal", "value": 2},
				{"name": "counter", "value": 3},
			],
		}
	)
	assert_eq(popup._keyword_rows.size(), 3)
	assert_eq(popup._keyword_rows[0].name, "Destroy")
	assert_true(popup._keyword_rows[0].desc.contains("Not active"))
	assert_eq(popup._keyword_rows[1].name, "Heal")
	assert_true(popup._keyword_rows[1].desc.contains("Not active"))
	assert_eq(popup._keyword_rows[2].name, "Counter")
	assert_false(popup._keyword_rows[2].desc.contains("Not active"))
	remove_child(popup)
	popup.free()
	var decay_popup = CardDetailPopup.new()
	add_child(decay_popup)
	decay_popup.build_details(
		{
			"name": "Shield",
			"type": "armor",
			"cost": 2,
			"tint": "#5aa7e8",
			"kind_list": ["fortune"],
			"power_list": [
				{"name": "shield", "value": 2},
				{"name": "mshield", "value": 1},
				{"name": "decay", "value": 1},
			],
		}
	)
	assert_eq(decay_popup._keyword_rows.size(), 3)
	assert_eq(decay_popup._keyword_rows[2].name, "Decay 1")
	assert_true(decay_popup._keyword_rows[2].desc.contains("Destroyed after X turns"))
	remove_child(decay_popup)
	decay_popup.free()


func test_metadata_helpers_cover_fallbacks_and_contexts() -> void:
	assert_eq(KeywordSymbols.display_name("some_thing"), "Some Thing")
	assert_false(KeywordSymbols.is_active("crystal", "unit"))
	assert_false(KeywordSymbols.is_active("heal", "unit"))
	assert_true(KeywordSymbols.is_active("crystal", "armor"))
	assert_false(KeywordSymbols.is_active("boost", "consume"))
	assert_true(KeywordSymbols.is_active("unknown_kw", "monster"))
	assert_true(KeywordSymbols.uses_value("rallied"))
	assert_false(KeywordSymbols.uses_value("silenced"))
	assert_true(KeywordSymbols.uses_value("unknown_kw"))
	assert_eq(KeywordSymbols.explanation("unknown_kw"), "No description available.")
	assert_true(KeywordSymbols.explanation("crystal", "consume", false, false).contains("when cast"))
	assert_true(KeywordSymbols.explanation("boost", "consume").contains("Not active"))
	assert_true(KeywordSymbols.explanation("disarm", "consume").contains("Destroys"))
	var merged := KeywordSymbols.merge_powers(
		{},
		{
			"power_list": [
				"bad",
				{"name": ""},
				{"name": "melee", "value": 2},
				{"name": "melee", "value": 1},
			]
		}
	)
	assert_eq(merged.size(), 1)
	assert_eq(merged[0].name, "melee")
	assert_eq(merged[0].value, 3)
	var statuses := KeywordSymbols.status_items(
		{"rallied": {"value": 2}, "silenced": {"round": 1, "value": 3}, "bad": 5}
	)
	assert_eq(statuses.size(), 3)
	assert_eq(statuses[0], {"name": "rallied", "value": 2})
	assert_eq(statuses[1], {"name": "silenced", "value": 0})
	assert_eq(statuses[2], {"name": "bad", "value": 0})


func test_popup_replace_frees_previous_popup() -> void:
	var host := Control.new()
	add_child(host)
	var first = CardDetailPopup.open(host, _war_card())
	var second = CardDetailPopup.replace(first, host, _war_card())
	assert_ne(second, first)
	await get_tree().process_frame
	assert_false(is_instance_valid(first), "replace frees the old popup")
	var third = CardDetailPopup.replace(second, host, _war_card())
	assert_ne(third, second)
	assert_true(third.visible)
	# Closing a popup frees it; reopening from the old handle must not error.
	third.hide()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(third), "hiding a detail popup frees it")
	var reopened = CardDetailPopup.replace(third, host, _war_card())
	assert_not_null(reopened, "replace tolerates a freed previous popup")
	assert_true(reopened.visible, "reopened popup shows")
	reopened.hide()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(reopened), "hiding the reopened popup frees it")
	assert_null(CardDetailPopup.replace(third, host, {}), "empty card ignores a freed handle")
	for popup in [first, second, third, reopened]:
		if is_instance_valid(popup):
			popup.queue_free()
	await get_tree().process_frame
	remove_child(host)
	host.free()


func test_draw_icon_covers_every_keyword_and_status() -> void:
	var probe = DrawProbe.new()
	add_child(probe)
	probe.size = Vector2(40, 40)
	probe.keys = KeywordSymbols.KEYWORDS.keys() + KeywordSymbols.STATUS_INFO.keys() + ["unknown_keyword"]
	probe.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_gte(probe.draw_count, 1, "draw probe should execute _draw")
	var first_draws: int = probe.draw_count
	# Zero radius returns before drawing anything.
	probe.keys = ["melee"]
	probe.radius = 0.0
	probe.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_gt(probe.draw_count, first_draws, "redraw should execute _draw again")
	assert_eq(KeywordSymbols.icon_key("silenced"), "silence")
	assert_eq(KeywordSymbols.icon_key("melee"), "melee")
	remove_child(probe)
	probe.free()


func test_icon_zero_size_uses_icon_size() -> void:
	var icon = KeywordIcon.new("melee", Color.WHITE, 0.0)
	icon.size = Vector2.ZERO
	icon._draw()
	assert_eq(icon.icon_size, 0.0)
	icon.free()


func test_keyword_strip_builds_symbols_and_values() -> void:
	var strip = KeywordStrip.new()
	add_child(strip)
	strip.set_keywords(
		[{"name": "melee", "value": 2}, {"name": "trample", "value": 1}],
		Color.WHITE,
		"WAR",
		16.0,
		11
	)
	assert_eq(strip.text, "WAR")
	var icons: Array = []
	var labels: Array = []
	for child in strip.get_children():
		if child.get_script() == KeywordIcon:
			icons.append(child)
		elif child is Label:
			labels.append((child as Label).text)
	assert_eq(icons.size(), 2)
	assert_true("WAR" in labels)
	assert_true("2" in labels)
	assert_true("1" in labels)
	strip.set_statuses({"silenced": {"round": 1, "value": 1}}, Color.WHITE)
	assert_eq(strip.text, "")
	var status_icons := 0
	for child in strip.get_children():
		if child.get_script() == KeywordIcon:
			status_icons += 1
	assert_eq(status_icons, 1)
	remove_child(strip)
	strip.free()


func test_card_face_uses_symbols_and_keeps_full_text_for_inspect() -> void:
	var card = CardView.new()
	add_child(card)
	card.configure(_war_card(), 0, false, true)
	assert_true(card._keyword_strip.visible)
	assert_false(card._description_label.visible)
	assert_eq(card._footer_label.text, "♥  4")
	assert_false(card._footer_label.text.contains("MELEE"))
	assert_false(card._footer_label.text.contains("TRAMPLE"))
	assert_true(card.tooltip_text.contains("Right-click"))
	var inspected: Array = []
	card.inspect_requested.connect(func(data: Dictionary): inspected.append(data))
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	card._gui_input(event)
	assert_eq(inspected.size(), 1)
	assert_eq(str(inspected[0].get("name", "")), "Ash Guard")
	# A card without keywords keeps its short flavor line and hides the strip.
	card.configure(
		{
			"uid": "plain",
			"id": "9",
			"name": "Plain Clothes",
			"type": "armor",
			"cost": 0,
			"hp": 2,
			"tint": "#9aa7bd",
			"kind_list": ["all"],
			"power_list": [],
		},
		1,
		false,
		true
	)
	assert_true(card._description_label.visible)
	assert_false(card._keyword_strip.visible)
	assert_eq(card._description_label.text, "A curious little relic.")
	assert_eq(card._footer_label.text, "♥  2")
	# An item without hp has no durability footer; its Decay value stays visible.
	card.configure(
		{
			"uid": "decay_armor",
			"id": "220172",
			"name": "Shield",
			"type": "armor",
			"cost": 2,
			"tint": "#5aa7e8",
			"kind_list": ["fortune"],
			"power_list": [
				{"name": "shield", "value": 2},
				{"name": "mshield", "value": 1},
				{"name": "decay", "value": 1},
			],
		},
		2,
		false,
		true
	)
	assert_true(card._keyword_strip.visible)
	assert_eq(card._footer_label.text, "", "an item without hp shows no durability")
	remove_child(card)
	card.free()


func test_detail_popup_lists_full_keyword_names_and_explanations() -> void:
	var popup = CardDetailPopup.new()
	add_child(popup)
	popup.build_details(_war_card())
	assert_not_null(popup._preview, "detail popup includes the large card preview")
	assert_eq(popup._preview.custom_minimum_size, CardDetailPopup.PREVIEW_SIZE)
	_assert_min_fonts(popup._content, CardDetailPopup.MIN_FONT_SIZE, "detail popup")
	assert_eq(popup._keyword_rows.size(), 2)
	assert_eq(popup._keyword_rows[0].name, "Melee 2")
	assert_eq(popup._keyword_rows[0].desc, KeywordSymbols.explanation("melee"))
	assert_eq(popup._keyword_rows[1].name, "Trample 1")
	assert_eq(popup._keyword_rows[1].desc, KeywordSymbols.explanation("trample"))
	# Unit details merge monster + item powers and list statuses too.
	var item := {
		"name": "Moss Cloak",
		"type": "armor",
		"hp": 2,
		"tint": "#58c78a",
		"kind_list": ["nature"],
		"power_list": [
			{"name": "melee", "value": 1},
			{"name": "thorns", "value": 1},
		],
	}
	popup.build_details(_war_card(), item, {"silenced": {"round": 1, "value": 1}})
	assert_eq(popup._keyword_rows.size(), 3)
	assert_eq(popup._keyword_rows[0].name, "Melee 3")
	assert_eq(popup._keyword_rows[1].name, "Trample 1")
	assert_eq(popup._keyword_rows[2].name, "Thorns 1")
	assert_eq(popup._status_rows.size(), 1)
	assert_eq(popup._status_rows[0].name, "Silenced")
	assert_eq(popup._status_rows[0].desc, KeywordSymbols.explanation("silenced"))
	remove_child(popup)
	popup.free()


func test_detail_popup_shows_dual_card_lore() -> void:
	var popup = CardDetailPopup.new()
	add_child(popup)
	var card := _war_card()
	card["kind_list"] = ["war", "nature"]
	card["lore"] = "A shared oath binds two banners. Five crystals buys both roles in one body."
	popup.build_details(card)
	assert_true(popup._has_lore)
	assert_eq(popup._detail_height(0), 630)
	assert_eq(popup._detail_height(2), 672)
	assert_eq(popup._detail_height(10), 820)
	assert_not_null(popup._preview, "detail popup shows a large card preview")
	assert_eq(popup._preview.custom_minimum_size, CardDetailPopup.PREVIEW_SIZE)
	assert_eq(popup._preview._title_label.text, str(card.get("name", "")).strip_edges())
	var texts := _label_texts(popup._content)
	assert_true("LORE" in texts)
	assert_true(str(card["lore"]) in texts)
	assert_true(" | ".join(PackedStringArray(texts)).contains("War / Nature"))
	popup.show_details(card)
	assert_true(popup._has_lore, "show_details keeps the lore block")
	popup.build_details(_war_card())
	assert_false(popup._has_lore)
	assert_eq(popup._detail_height(0), 520)
	assert_eq(popup._detail_height(2), 562)
	assert_false("LORE" in _label_texts(popup._content))
	remove_child(popup)
	popup.free()


func test_detail_popup_scrolls_and_fits_scaled_viewport_at_130() -> void:
	var previous_factor := get_window().content_scale_factor
	get_window().content_scale_factor = 1.3
	await get_tree().process_frame
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	await get_tree().process_frame
	var power_names := _load_power_names("res://data/cards.json")
	var powers: Array = []
	for index in range(mini(8, power_names.size())):
		powers.append({"name": str(power_names[index]), "value": 1})
	var card := _war_card()
	card["power_list"] = powers
	card["lore"] = "A shared oath binds two banners. Five crystals buys both roles in one body."
	var popup = CardDetailPopup.open(
		host, card, {}, {"silenced": {"round": 1, "value": 1}, "rallied": {"value": 2}}
	)
	for _i in range(3):
		await get_tree().process_frame
	var area: Vector2 = get_window().get_visible_rect().size
	assert_not_null(popup)
	if popup != null:
		assert_lte(popup.size.x, int(area.x) - 32, "detail popup fits the scaled viewport width")
		assert_lte(popup.size.y, int(area.y) - 32, "detail popup fits the scaled viewport height")
		assert_gte(popup.position.x, 0, "detail popup stays inside the scaled viewport")
		assert_gte(popup.position.y, 0, "detail popup stays inside the scaled viewport")
		assert_eq(popup._preview.size, CardDetailPopup.PREVIEW_SIZE, "preview keeps its large size at 130%")
		assert_gt(popup._scroll.size.y, 0.0, "detail text column stays visible at 130%")
		assert_gt(popup._content.get_combined_minimum_size().y, popup._scroll.size.y, "long details scroll inside the popup")
		popup.hide()
	for _i in range(2):
		await get_tree().process_frame
	remove_child(host)
	host.free()
	get_window().content_scale_factor = previous_factor
	await get_tree().process_frame


func test_popup_covers_empty_cards_armor_and_unknown_types() -> void:
	var popup = CardDetailPopup.new()
	add_child(popup)
	popup.build_details({"id": "42", "type": "relic", "description": "Old text"})
	assert_eq(popup._keyword_rows.size(), 0)
	var texts := _label_texts(popup._content)
	assert_true("Card 42" in texts)
	assert_true("Old text" in texts)
	assert_eq(UIFactory.card_type_name("relic"), "Relic")
	assert_eq(UIFactory.card_type_name("monster"), "Creature")
	assert_eq(UIFactory.card_type_name("equip"), "Weapon")
	assert_eq(UIFactory.card_type_name("armor"), "Armor")
	assert_eq(UIFactory.card_type_name("consume"), "Spell")
	popup.build_details(
		{"name": "Plain", "type": "monster", "power_list": []},
		{"name": "Rock", "type": "armor", "power_list": []}
	)
	assert_eq(popup._keyword_rows.size(), 0)
	assert_true("No keyword effects." in _label_texts(popup._content))
	popup.build_details(
		_war_card(),
		{},
		{"rallied": {"value": 2}},
		{"hp": 3, "max_hp": 4, "armor": 2}
	)
	assert_eq(popup._status_rows.size(), 1)
	assert_eq(popup._status_rows[0].name, "Rallied 2")
	assert_true("HP 3 / 4  ·  Armor 2" in _label_texts(popup._content))
	popup._add_keyword_row({"name": ""}, popup._keyword_rows)
	assert_eq(popup._keyword_rows.size(), 2)
	remove_child(popup)
	popup.free()


func test_card_view_and_strip_cover_edge_cases() -> void:
	var card = CardView.new()
	add_child(card)
	card.configure(
		{
			"uid": "nohp",
			"id": "7",
			"name": "No HP",
			"type": "monster",
			"cost": 1,
			"tint": "#9aa7bd",
			"kind_list": ["all"],
			"power_list": [],
		},
		0,
		false,
		true
	)
	assert_eq(card._footer_label.text, "")
	remove_child(card)
	card.free()
	var strip = KeywordStrip.new()
	add_child(strip)
	strip.set_keywords(
		["bad", {"name": ""}, {"name": "melee", "value": 2}],
		Color.WHITE,
		"",
		16.0,
		11,
		"monster"
	)
	var icons := 0
	for child in strip.get_children():
		if child.get_script() == KeywordIcon:
			icons += 1
	assert_eq(icons, 1)
	strip.set_statuses({"rallied": {"value": 2}, "silenced": {"round": 1}}, Color.WHITE)
	var labels: Array = []
	for child in strip.get_children():
		if child is Label:
			labels.append((child as Label).text)
	assert_true("2" in labels)
	remove_child(strip)
	strip.free()


func test_unit_view_edge_cases() -> void:
	var unit = UnitView.new()
	unit._place_info_button()
	unit.show_detail()
	unit._show_details({}, {}, {})
	add_child(unit)
	unit.configure(_war_card(), "player", 0, 4, 0)
	unit._show_details({}, {}, {})
	unit.show_detail()
	assert_not_null(unit._detail_popup)
	assert_true(unit._detail_popup.visible)
	remove_child(unit)
	unit.free()
	UIFactory._dark_theme = null


func test_unit_panel_uses_symbols_and_info_button_opens_detail() -> void:
	var unit = UiFixture.add_unit(self, _war_card())
	assert_true(unit._powers_label.text.contains("WAR"))
	var icons := 0
	for child in unit._powers_label.get_children():
		if child.get_script() == KeywordIcon:
			icons += 1
	assert_eq(icons, 2)
	assert_true(unit._info_button.visible)
	assert_gte(unit._stats_label.get_theme_font_size("font_size"), 16, "unit HP/armor text is readable")
	assert_gte(unit._info_button.get_theme_font_size("font_size"), 16, "unit info button is readable")
	assert_gte(unit._equipment_tab.get_theme_font_size("font_size"), 15, "unit item tab is readable")
	assert_eq(unit.find_children("*", "ProgressBar", true, false).size(), 0, "unit panel has no health bar")
	unit.attach_item(
		{
			"name": "Moss Cloak",
			"type": "armor",
			"hp": 2,
			"tint": "#58c78a",
			"kind_list": ["nature"],
			"power_list": [
				{"name": "melee", "value": 1},
				{"name": "thorns", "value": 1},
			],
		}
	)
	var merged: Array = unit._merged_powers()
	assert_eq(merged.size(), 3)
	assert_eq(merged[0].name, "melee")
	assert_eq(merged[0].value, 3)
	assert_eq(merged[2].name, "thorns")
	unit.set_statuses({"silenced": {"round": 1, "value": 1}})
	unit._info_button.pressed.emit()
	assert_not_null(unit._detail_popup)
	assert_true(unit._detail_popup.visible)
	assert_eq(unit._detail_popup._keyword_rows.size(), 3)
	assert_eq(unit._detail_popup._status_rows.size(), 1)
	# Clicking the card preview in the equipment popup opens the item's details.
	unit._show_equipment()
	assert_not_null(unit._equipment_popup)
	assert_true(unit._equipment_popup.visible)
	var preview: CardView = null
	for child in unit._equipment_popup.get_children():
		for nested in child.get_children():
			if nested is CardView:
				preview = nested
	assert_not_null(preview)
	preview.card_selected.emit(-1)
	assert_not_null(unit._detail_popup)
	assert_true(unit._detail_popup.visible)
	assert_eq(unit._detail_popup._keyword_rows.size(), 2)
	assert_eq(unit._detail_popup._keyword_rows[0].name, "Melee 1")
	assert_eq(unit._detail_popup._keyword_rows[1].name, "Thorns 1")
	remove_child(unit)
	unit.free()
	UIFactory._dark_theme = null


func test_monster_stats_scale_sizes_and_fits_board_panels() -> void:
	assert_eq(UnitView.stats_font_size(0), UnitView.STATS_BASE_FONT, "scale clamps low")
	assert_eq(UnitView.stats_font_size(2), UnitView.STATS_SCALE_2_FONT)
	assert_eq(UnitView.stats_font_size(9), UnitView.STATS_SCALE_3_FONT, "scale clamps high")
	var frame_w := (1600.0 * 0.79 - 28.0 * 2.0) / 3.0
	var frame_h := 900.0 * 0.20
	var base := Vector2(maxf(120.0, frame_w * 0.78), maxf(100.0, frame_h * 0.68))
	for scale in [1, 2, 3]:
		var unit := UnitView.new()
		unit.stats_scale = scale
		add_child(unit)
		unit.size = UnitView.scaled_panel_size(base, frame_w, scale)
		unit.configure(_war_card(), "player", 0, 4, 2)
		await get_tree().process_frame
		assert_eq(unit._stats_label.get_theme_font_size("font_size"), UnitView.stats_font_size(scale), "stat font uses the %d× size" % scale)
		assert_true(unit._stats_label.text.contains("♥ 4/4"), "stat line shows HP at %d×" % scale)
		assert_true(unit._stats_label.text.contains("ARMOR 2"), "stat line shows armor at %d×" % scale)
		assert_eq(unit.find_children("*", "ProgressBar", true, false).size(), 0, "no health bar at %d×" % scale)
		_assert_min_fonts(unit._stack, 14, "unit panel at %d×" % scale)
		var lines := unit._stats_label.text.split("\n")
		assert_eq(lines.size(), 2 if scale == 3 else 1, "armor moves to line two at 3× only")
		var font: Font = unit._stats_label.get_theme_font("font")
		var max_line := 0.0
		for line in lines:
			max_line = maxf(max_line, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UnitView.stats_font_size(scale)).x)
		assert_lte(max_line, unit._stats_label.size.x + 0.5, "stat line fits the panel at %d×" % scale)
		var stack: Control = unit._stack
		assert_lte(
			stack.position.y + stack.get_combined_minimum_size().y, unit.size.y - 7.5,
			"panel height leaves room for the stack at %d×" % scale
		)
		assert_lte(unit.size.y, 190.0, "panel stays inside the board row gap at %d×" % scale)
		if scale > 1:
			unit.set_armor(0)
			assert_eq(unit._stats_label.text, "♥ 4/4", "no armor keeps one stat line at %d×" % scale)
			assert_false(unit._stats_label.text.contains("ARMOR"), "no armor label at %d×" % scale)
		remove_child(unit)
		unit.free()
	# Live scale changes restyle the same unit.
	var live := UnitView.new()
	live.stats_scale = 1
	add_child(live)
	live.size = Vector2(314, 122)
	live.configure(_war_card(), "player", 0, 4, 2)
	assert_eq(live._stats_label.text, "♥ 4/4 · ARMOR 2")
	live.set_stats_scale(2)
	assert_eq(live._stats_label.text, "♥ 4/4 · ARMOR 2", "2× keeps armor on the same line")
	live.set_stats_scale(3)
	assert_eq(live._stats_label.get_theme_font_size("font_size"), 36)
	assert_true(live._stats_label.text.contains("\nARMOR 2"))
	live.set_stats_scale(1)
	assert_eq(live._stats_label.text, "♥ 4/4 · ARMOR 2")
	live.set_stats_scale(9)
	assert_eq(live.stats_scale, 3, "stat size clamps to the 3× maximum")
	remove_child(live)
	live.free()
	UIFactory._dark_theme = null


func test_crowded_unit_keywords_fit_panel_width() -> void:
	var card := _war_card().duplicate(true)
	card["power_list"] = [
		{"name": "melee", "value": 2}, {"name": "reach", "value": 1},
		{"name": "thorns", "value": 2}, {"name": "regenerate", "value": 1},
	]
	var item := {
		"uid": "item_big", "name": "Big Item", "type": "armor", "hp": 2,
		"tint": "#58c78a", "kind_list": ["nature", "war"],
		"power_list": [
			{"name": "shield", "value": 2}, {"name": "breaker", "value": 1},
			{"name": "drain_crystal", "value": 1},
		],
	}
	for panel_size in [Vector2(314, 122), Vector2(238, 100)]:
		var unit := UnitView.new()
		add_child(unit)
		unit.size = panel_size
		unit.configure(card, "player", 0, 4, 2)
		unit.attach_item(item)
		await get_tree().process_frame
		await get_tree().process_frame
		var strip: Control = unit._powers_label
		assert_true(strip.text.contains("WAR"), "faction tag stays available in text")
		assert_gt(strip.get_child_count(), 0)
		for child in strip.get_children():
			var child_control := child as Control
			assert_lte(
				child_control.position.x + child_control.size.x, strip.size.x + 0.5,
				"keyword child stays inside strip at %s" % panel_size
			)
			if child is Label:
				assert_gte((child as Label).get_theme_font_size("font_size"), KeywordStrip.MIN_FONT_SIZE)
		remove_child(unit)
		unit.free()
	UIFactory._dark_theme = null


func test_card_face_uses_16px_minimum_at_compact_size() -> void:
	var card = CardView.new()
	card.size = Vector2(208, 232)
	add_child(card)
	card.configure(
		{
			"uid": "compact", "id": "compact", "name": "Blightroot Behemoth",
			"type": "monster", "cost": 5, "hp": 7,
			"tint": "#e06c60", "kind_list": ["war", "nature"],
			"description": "Ranged 2",
			"power_list": [
				{"name": "melee", "value": 2}, {"name": "trample", "value": 1},
				{"name": "thorns", "value": 2}, {"name": "reach", "value": 1},
			],
		},
		0, false, true
	)
	await get_tree().process_frame
	await get_tree().process_frame
	for label in [card._title_label, card._type_label, card._footer_label, card._description_label]:
		assert_gte(label.get_theme_font_size("font_size"), CardView.MIN_FONT_SIZE)
	for child in card._keyword_strip.get_children():
		if child is Label:
			assert_gte((child as Label).get_theme_font_size("font_size"), CardView.MIN_FONT_SIZE)
	assert_lte(card._margin.get_combined_minimum_size().y, card.size.y + 0.5, "compact card face fits")
	assert_lte(
		card._footer_label.get_global_rect().end.y,
		card._surface.get_global_rect().end.y + 0.5,
		"compact card footer stays inside the face"
	)
	remove_child(card)
	card.free()


func test_retired_powers_and_statuses_are_absent_from_all_metadata() -> void:
	for retired in ["cleave", "flying", "draft", "chance", "entangle", "swap"]:
		assert_false(KeywordSymbols.KEYWORDS.has(retired), "%s keyword metadata removed" % retired)
		assert_false(KeywordSymbols.has_keyword(retired), "%s is not a keyword" % retired)
	for status in ["entangled", "painted"]:
		assert_false(KeywordSymbols.STATUS_INFO.has(status), "%s status metadata removed" % status)
		assert_false(KeywordSymbols.has_keyword(status), "%s is not a status keyword" % status)
		assert_false(KeywordIconDrawer.STATUS_ICONS.has(status), "%s status icon removed" % status)
	for retired in ["entangle", "swap", "chance", "draft"]:
		assert_false(retired in KeywordSymbols.CONSUME_ONLY, "%s removed from consume-only list" % retired)
	for retired in ["cleave", "flying", "entangle", "swap"]:
		assert_false(retired in KeywordSymbols.NON_SCALING, "%s removed from non-scaling list" % retired)
	assert_false("INACTIVE" in KeywordSymbols, "inactive keyword list is gone")


func test_keyword_icon_drawer_matches_symbols_facade() -> void:
	assert_eq(KeywordIconDrawer.icon_key("silenced"), KeywordSymbols.icon_key("silenced"))
	assert_eq(KeywordIconDrawer.icon_key("melee"), KeywordSymbols.icon_key("melee"))
	assert_eq(str(KeywordIconDrawer.icon_key("unknown")), "unknown")
	assert_true(KeywordIconDrawer.STATUS_ICONS.has("silenced"))
	assert_false(KeywordIconDrawer.STATUS_ICONS.has("painted"))
