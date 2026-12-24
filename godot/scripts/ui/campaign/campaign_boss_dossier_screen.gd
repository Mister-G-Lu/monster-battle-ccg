extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the Region Boss Dossier screen into the campaign menu body. The
## left column lists every elite and boss variant in the selected region; the
## right column shows the selected variant's power, hint, deck shape and
## clickable key cards.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")

const CONTENT_WIDTH := 1140.0
const CONTENT_HEIGHT := 500.0
const LIST_WIDTH := 330.0


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color("#101c1c", 0.86), 8)
	body.add_child(CampaignWidgets.center_label("CAMPAIGN  /  REGION BOSS DOSSIER", 15, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.center_label("Boss Dossier", 32, CampaignWidgets.TEXT, true))
	var dossier: Array = CampaignSession.boss_dossier()
	var selected_region := _selected_region(dossier)
	if selected_region.is_empty():
		body.add_child(CampaignWidgets.center_label("No boss data is loaded.", 18, CampaignWidgets.TEXT))
		body.add_child(_back_button())
		return
	var tabs := CampaignWidgets.tab_row(body, 8)
	for raw_region in dossier:
		if not (raw_region is Dictionary):
			continue
		var region: Dictionary = raw_region
		var region_id := str(region.get("id", ""))
		CampaignWidgets.pill_tab(
			tabs, _tab_caption(region), region_id == str(selected_region.get("id", "")),
			"dossier_region", region_id, menu._select_dossier_region.bind(region_id), Vector2(190, 32))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(CONTENT_WIDTH, CONTENT_HEIGHT)
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body.add_child(scroll)
	var columns := HBoxContainer.new()
	columns.custom_minimum_size.x = CONTENT_WIDTH - 20.0
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	scroll.add_child(columns)
	_add_roster_column(columns, selected_region)
	var selection := _selection(selected_region)
	_add_detail_column(columns, selected_region, selection.get("boss", {}), selection.get("option", {}), int(selection.get("option_index", 0)))
	body.add_child(_back_button())


func _add_roster_column(columns: HBoxContainer, region: Dictionary) -> void:
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LIST_WIDTH
	left.add_theme_constant_override("separation", 6)
	columns.add_child(left)
	left.add_child(CampaignWidgets.label(str(region.get("name", "")), 18, CampaignWidgets.GOLD, true))
	var sub := CampaignWidgets.label(str(region.get("sub", "")), 13, CampaignWidgets.MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(sub)
	var bosses: Array = region.get("bosses", [])
	var option_count := 0
	for raw_boss in bosses:
		if raw_boss is Dictionary:
			option_count += _options(raw_boss).size()
	left.add_child(CampaignWidgets.label("ENEMY ROSTER  ·  %d OPTIONS" % option_count, 13, CampaignWidgets.GOLD, true))
	for tier_info in [["elite", "ELITE"], ["boss", "BOSS"]]:
		var tier := str(tier_info[0])
		var tier_count := _tier_option_count(bosses, tier)
		if tier_count == 0:
			continue
		left.add_child(CampaignWidgets.label("%s  ·  %s" % [str(tier_info[1]), _options_label(tier_count)], 12, CampaignWidgets.GOLD, true))
		for raw_boss in bosses:
			if not (raw_boss is Dictionary):
				continue
			var boss: Dictionary = raw_boss
			if str(boss.get("tier", "")) != tier:
				continue
			var options := _options(boss)
			for index in range(options.size()):
				var option: Dictionary = options[index]
				var key := "%s:%d" % [str(boss.get("node_id", "")), index]
				var selected := key == "%s:%d" % [str(menu.dossier_node_id), int(menu.dossier_choice_index)]
				_add_entry(left, "%s  ·  %s" % [str(option.get("entry_label", boss.get("type_label", "BOSS"))), str(option.get("enemy_name", ""))], key, selected)


func _add_detail_column(
	columns: HBoxContainer, region: Dictionary, boss: Dictionary, option: Dictionary, option_index: int
) -> void:
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	columns.add_child(right)
	right.add_child(CampaignWidgets.label(str(option.get("boss_title", "")), 14, CampaignWidgets.GOLD, true))
	right.add_child(CampaignWidgets.label(str(option.get("enemy_name", "")), 30, CampaignWidgets.TEXT, true))
	var meta := "%s  ·  %s" % [str(option.get("type_label", "BOSS")), str(boss.get("node_name", ""))]
	if bool(option.get("is_random", false)):
		meta += "  ·  RANDOM VARIANT %d OF %d" % [option_index + 1, int(option.get("option_total", 1))]
	var meta_label := CampaignWidgets.label(meta, 14, CampaignWidgets.MUTED, true)
	meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(meta_label)
	var desc := CampaignWidgets.label(str(option.get("desc", "")), 15, CampaignWidgets.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(desc)
	var power_value = option.get("power", {})
	var power: Dictionary = power_value if power_value is Dictionary else {}
	if power.is_empty():
		right.add_child(CampaignWidgets.label("NO SCRIPTED POWER", 15, CampaignWidgets.GOLD, true))
	else:
		right.add_child(CampaignWidgets.label("POWER  ·  %s" % str(power.get("name", "")), 15, CampaignWidgets.GOLD, true))
		var power_desc := CampaignWidgets.label(str(power.get("desc", "")), 14, CampaignWidgets.TEXT)
		power_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(power_desc)
	var tip := CampaignWidgets.label("TIP  ·  %s" % str(option.get("tip", "")), 14, CampaignWidgets.MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(tip)
	var deck := CampaignWidgets.label("DECK  ·  %s" % str(option.get("deck_summary", "")), 13, CampaignWidgets.GOLD)
	deck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(deck)
	var cards := _signature_cards(option.get("signature_ids", []))
	if cards.is_empty():
		return
	right.add_child(CampaignWidgets.label("KEY CARDS  ·  CLICK A CARD FOR DETAILS", 13, CampaignWidgets.GOLD, true))
	right.add_child(CampaignWidgets.scout_row(cards, menu._show_card_detail))


func _add_entry(parent: VBoxContainer, caption: String, key: String, selected: bool) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var button := CampaignWidgets.pill_tab(
		row, caption, selected, "dossier_entry", key,
		menu._select_dossier_entry.bind(key), Vector2(LIST_WIDTH, 38))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _signature_cards(raw_ids: Array) -> Array:
	var result: Array = []
	for raw_id in raw_ids:
		var id := CampaignSession.card_id(raw_id)
		var card: Dictionary = CampaignSession.cards.get(id, {})
		if not card.is_empty():
			result.append(card)
	return result


func _selected_region(dossier: Array) -> Dictionary:
	for raw_region in dossier:
		if raw_region is Dictionary and str(raw_region.get("id", "")) == str(menu.dossier_region_id):
			return raw_region
	return dossier[0] if not dossier.is_empty() and dossier[0] is Dictionary else {}


func _selection(region: Dictionary) -> Dictionary:
	var bosses: Array = region.get("bosses", [])
	for raw_boss in bosses:
		if not (raw_boss is Dictionary):
			continue
		var boss: Dictionary = raw_boss
		if str(boss.get("node_id", "")) != str(menu.dossier_node_id):
			continue
		var options := _options(boss)
		var index := clampi(int(menu.dossier_choice_index), 0, maxi(0, options.size() - 1))
		if not options.is_empty():
			return {"boss": boss, "option": options[index], "option_index": index}
	for raw_boss in bosses:
		if raw_boss is Dictionary:
			var options := _options(raw_boss)
			if not options.is_empty():
				return {"boss": raw_boss, "option": options[0], "option_index": 0}
	return {"boss": {}, "option": {}, "option_index": 0}


func _options(boss: Dictionary) -> Array:
	var value = boss.get("options", [])
	return value if value is Array else []


func _tier_option_count(bosses: Array, tier: String) -> int:
	var count := 0
	for raw_boss in bosses:
		if raw_boss is Dictionary and str(raw_boss.get("tier", "")) == tier:
			count += _options(raw_boss).size()
	return count


func _options_label(count: int) -> String:
	return "1 OPTION" if count == 1 else "%d OPTIONS" % count


func _tab_caption(region: Dictionary) -> String:
	var name := str(region.get("name", ""))
	var parts := name.split(" — ", true, 1)
	if parts.size() == 2:
		return "%s  ·  %s" % [parts[0].to_upper(), parts[1].to_upper()]
	return name.to_upper()


func _back_button() -> Button:
	var caption := "Back to route" if str(menu.dossier_return) == "route" else "Main menu"
	var back := CampaignWidgets.title_action(menu, caption, menu._close_boss_dossier, false)
	back.custom_minimum_size = Vector2(380, 56)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return back
