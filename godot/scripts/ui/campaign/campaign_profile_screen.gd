extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the Profile screen into the campaign menu body. It shows lifetime
## totals and the newest-first run history rows from the persistent profile.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")

# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color("#101c1c", 0.86), 8)
	var history: Array = CampaignSession.run_history()
	body.add_child(CampaignWidgets.center_label("PROFILE  /  RUN HISTORY", 16, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.center_label("Warband Record", 38, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.center_label(
		"CLEARS  %d   ·   DEFEATS  %d   ·   ROUNDS  %d   ·   CARDS DISCOVERED  %d" % [
			CampaignSession.profile_clears(), CampaignSession.profile_defeats(),
			CampaignSession.total_run_rounds(), CampaignSession.discovered_card_count()],
		16, CampaignWidgets.GOLD))
	body.add_child(CampaignWidgets.center_label(
		"Clears are full campaign wins. Every finished battle adds its rounds to the total.",
		16, CampaignWidgets.MUTED))
	if CampaignSession.profile_clears() > 0:
		body.add_child(CampaignWidgets.center_label(
			"POST-GAME  ·  " + CampaignSession.hydra_status_text().to_upper(),
			16, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.center_label(
		"WARBAND TITLE  ·  " + CampaignSession.profile_title().to_upper(),
		16, CampaignWidgets.GOLD, true))
	_add_goals(body)
	body.add_child(CampaignWidgets.center_label(
		"RECENT RUNS  ·  NEWEST FIRST  ·  LAST %d KEPT" % CampaignSession.MAX_RUN_HISTORY,
		15, CampaignWidgets.GOLD, true))
	if history.is_empty():
		body.add_child(CampaignWidgets.center_label(
			"No finished runs yet. Finish or lose a battle to record it here.",
			18, CampaignWidgets.TEXT))
	else:
		_add_history_scroll(body, history)
	var back := CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(back)


func _add_goals(body: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for raw_goal in CampaignSession.permanent_goals():
		var goal: Dictionary = raw_goal
		var done := bool(goal.get("done", false))
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(360, 48)
		panel.tooltip_text = str(goal.get("desc", ""))
		panel.add_theme_stylebox_override("panel", UIFactory.flat_style(
			Color("#1b3028") if done else Color("#142220"),
			CampaignWidgets.GOLD if done else Color("#3b4c46"), 8, 1, 10, 5))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		panel.add_child(box)
		box.add_child(CampaignWidgets.label(
			str(goal.get("name", "")), 15, CampaignWidgets.GOLD if done else CampaignWidgets.TEXT, true))
		var progress := int(goal.get("progress", 0))
		var target := maxi(1, int(goal.get("target", 1)))
		var status := "DONE  ·  " + str(goal.get("title", "")) if done else "%d / %d" % [progress, target]
		box.add_child(CampaignWidgets.label(status, 13, CampaignWidgets.MUTED))
		grid.add_child(panel)


func _add_history_scroll(body: VBoxContainer, history: Array) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1180, minf(230.0, float(history.size()) * 66.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for raw_entry in history:
		if raw_entry is Dictionary:
			list.add_child(_history_row(raw_entry))


func _history_row(entry: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(Color("#162522"), Color("#3b4c46"), 10, 1, 14, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var won := str(entry.get("result", "")) == CampaignSession.RUN_RESULT_WON
	var columns := [
		{"caption": "RESULT", "value": "WON" if won else "FAILED", "width": 84.0,
			"color": Color("#8fd18f") if won else Color("#e37d62")},
		{"caption": "WARBAND", "value": _warband_text(entry), "width": 190.0},
		{"caption": "OPENING", "value": "Pack draft" if str(entry.get("opening", "")) == CampaignSession.OPENING_PACK else "Starter deck", "width": 116.0},
		{"caption": "TIER", "value": CampaignSession.tier_title(int(entry.get("tier", 0))), "width": 206.0},
		{"caption": "LAST NODE", "value": str(entry.get("last_node_name", entry.get("last_node", ""))), "width": 210.0},
		{"caption": "NODES", "value": "%d / %d" % [int(entry.get("cleared_nodes", 0)), int(entry.get("total_nodes", 0))], "width": 86.0},
		{"caption": "ROUNDS", "value": str(maxi(0, int(entry.get("rounds", 0)))), "width": 70.0},
	]
	for column in columns:
		var value_color: Color = column.get("color", CampaignWidgets.TEXT)
		row.add_child(_cell(str(column["caption"]), str(column["value"]), float(column["width"]), value_color))
	return panel


func _cell(caption: String, value: String, width: float, color: Color) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(width, 0)
	box.add_theme_constant_override("separation", 2)
	var caption_label := CampaignWidgets.label(caption, 14, CampaignWidgets.MUTED, true)
	caption_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(caption_label)
	var value_label := CampaignWidgets.label(value, 16, color, true)
	value_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	value_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value_label.tooltip_text = value
	box.add_child(value_label)
	return box


func _warband_text(entry: Dictionary) -> String:
	var primary := _faction_name(str(entry.get("faction", "")))
	var partner := str(entry.get("secondary_faction", ""))
	if partner.is_empty():
		return primary
	return "%s + %s" % [primary, _faction_name(partner)]


func _faction_name(faction_id: String) -> String:
	var info: Dictionary = CampaignSession.faction_info(faction_id)
	return str(info.get("name", faction_id.capitalize()))
