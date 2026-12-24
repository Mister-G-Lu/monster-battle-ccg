extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the route-map screen (act/node info, visual enemy scout, actions)
## into the campaign menu body.

const RouteMap = preload("res://scripts/ui/campaign/route_map.gd")
const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")
const CampaignEncounterBuilder = preload("res://scripts/core/campaign_encounter_builder.gd")

const POWER_NOTES := {
	"muster": "Muster calls a Beast Whelp (2/2, Reach) on turns 3 and 4. Reach lets it attack from any lane. If all lanes are full, all enemy creatures gain +1 attack.",
	"plunder": "Plunder steals one crystal from turn 2 onward.",
	"bloodlust": "Bloodlust raises enemy attack on turn 4.",
	"overgrowth": "Overgrowth grows up to two Saplings while the enemy has cards left.",
	"flamewave": "Flame Wave deals 1 to your creatures every third turn (armor takes the hit first); the boss enrages below half strength.",
	"warding": "Warding reduces enemy damage taken from strong attacks."
}

# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	var options: Array = CampaignSession.node_options()
	menu._begin_screen(Color("#101c1c", 0.70), 6 if options.size() > 1 else 12)
	var act: Dictionary = CampaignSession.current_act()
	var current: Dictionary = CampaignSession.current_node()
	var all_nodes := CampaignSession.nodes()
	var deck_sizes: Dictionary = CampaignSession.deck_pile_sizes()
	var node_index := CampaignSession.node_index()
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	body.add_child(header_row)
	var header_label := CampaignWidgets.label("CAMPAIGN  /  ROUTE  /  STEP %d OF %d" % [node_index + 1, all_nodes.size()], 18, CampaignWidgets.GOLD, true)
	header_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	header_row.add_child(header_label)
	var header_gap := Control.new()
	header_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header_gap)
	if options.size() > 1:
		header_row.add_child(CampaignWidgets.label("PATH FORK", 13, CampaignWidgets.MUTED, true))
		var chosen_id := str(current.get("id", ""))
		for raw_option in options:
			if not (raw_option is Dictionary):
				continue
			var option: Dictionary = raw_option
			var option_id := str(option.get("id", ""))
			var fork_button := CampaignWidgets.pill_tab(
				header_row, str(option.get("name", option_id)), option_id == chosen_id,
				"route_option", option_id, menu._choose_route.bind(option_id), Vector2(168, 28))
			fork_button.add_theme_font_size_override("font_size", 14)
			fork_button.tooltip_text = "Fight %s: %s" % [str(option.get("enemyName", "")), str(option.get("desc", ""))]
	CampaignWidgets.pill_tab(
		header_row, "BOSS DOSSIER", false, "boss_dossier", "open",
		menu._open_boss_dossier_from_route, Vector2(190, 28))
	body.add_child(CampaignWidgets.label(str(act.get("name", "The Shadow Road")), 48, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.label(str(act.get("sub", "")), 22, CampaignWidgets.MUTED))
	var narrow := CampaignWidgets.viewport_logical_width(menu) < 1320.0
	var columns: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_theme_constant_override("separation", 12 if narrow else 22)
	body.add_child(columns)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	columns.add_child(info)
	var map_nodes: Array = []
	var cleared: Array = []
	for raw_node in act.get("nodes", []):
		if not (raw_node is Dictionary):
			continue
		var act_node: Dictionary = raw_node
		var step_index := -1
		for i in range(all_nodes.size()):
			if str((all_nodes[i] as Dictionary).get("id", "")) == str(act_node.get("id", "")):
				step_index = i
				break
		var display_node: Dictionary = act_node
		if step_index >= 0 and step_index < node_index:
			var chosen := CampaignSession.chosen_route_node_id(step_index)
			if not chosen.is_empty():
				for raw_alt in act_node.get("branch", []):
					if raw_alt is Dictionary and str((raw_alt as Dictionary).get("id", "")) == chosen:
						display_node = raw_alt
						break
			cleared.append(str(display_node.get("id", "")))
		map_nodes.append(display_node)
	var main_node: Dictionary = all_nodes[node_index] if node_index >= 0 and node_index < all_nodes.size() else {}
	var main_id := str(main_node.get("id", ""))
	if str(current.get("id", "")) != main_id:
		for i in range(map_nodes.size()):
			if str((map_nodes[i] as Dictionary).get("id", "")) == main_id:
				map_nodes[i] = current.duplicate(true)
				break
	var map := RouteMap.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.configure(map_nodes, str(current.get("id", "")), cleared)
	map.enter_requested.connect(menu._launch)
	info.add_child(map)
	info.add_child(CampaignWidgets.label("%s  ·  %s" % [str(current.get("type", "skirmish")).to_upper(), str(current.get("name", ""))], 18, CampaignWidgets.GOLD))
	var node_desc := CampaignWidgets.label(str(current.get("desc", "")), 20, CampaignWidgets.TEXT)
	node_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(node_desc)
	var power: Dictionary = current.get("power", {})
	if not power.is_empty():
		var power_text := str(POWER_NOTES.get(str(power.get("id", "")), ""))
		var shift_note := CampaignEncounterBuilder.power_shift_note(
			str(power.get("id", "")),
			int(CampaignSession.tier_modifiers().get("power_shift", 0)),
			CampaignSession.selected_tier())
		if not shift_note.is_empty():
			power_text += " " + shift_note
		var power_note := CampaignWidgets.label(power_text, 18, CampaignWidgets.GOLD)
		power_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		power_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(power_note)
	_add_enemy_scout(columns, narrow)
	var warband := CampaignSession.warband_name()
	var roster_text := "%s  ·  %d creatures  ·  %d items  ·  %s" % [
		warband, int(deck_sizes.get("monsters", 0)), int(deck_sizes.get("items", 0)),
		CampaignSession.setup_summary(),
	]
	var reserve_sizes: Dictionary = CampaignSession.reserve_pile_sizes()
	var reserve_count := int(reserve_sizes.get("monsters", 0)) + int(reserve_sizes.get("items", 0))
	if reserve_count > 0:
		roster_text += "  ·  %d in reserve" % reserve_count
	var roster := CampaignWidgets.label(roster_text, 16, CampaignWidgets.MUTED)
	# Keep the long label out of the button row: autowrap would squeeze it to one letter per line.
	roster.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.add_child(roster)
	# Four fixed-width actions do not fit on one line at larger UI scales;
	# split them into two centered rows when the page span is too narrow.
	var logical_width := CampaignWidgets.viewport_logical_width(menu)
	var available_body := logical_width - 2.0 * float(CampaignWidgets.page_side_margin(logical_width))
	var stack_actions := available_body < 1330.0
	var actions: BoxContainer = VBoxContainer.new() if stack_actions else HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10 if stack_actions else 16)
	body.add_child(actions)
	var top_row: BoxContainer = actions
	var bottom_row: BoxContainer = actions
	if stack_actions:
		top_row = HBoxContainer.new()
		top_row.alignment = BoxContainer.ALIGNMENT_CENTER
		top_row.add_theme_constant_override("separation", 16)
		actions.add_child(top_row)
		bottom_row = HBoxContainer.new()
		bottom_row.alignment = BoxContainer.ALIGNMENT_CENTER
		bottom_row.add_theme_constant_override("separation", 16)
		actions.add_child(bottom_row)
	var view_deck := CampaignWidgets.title_action(menu, "View deck", menu._show_deck_popup, false)
	view_deck.custom_minimum_size = Vector2(240, 64)
	top_row.add_child(view_deck)
	if CampaignSession.can_edit_deck():
		var edit_deck := CampaignWidgets.title_action(menu, "Edit deck", menu._open_deck_editor, false)
		edit_deck.custom_minimum_size = Vector2(280, 64)
		top_row.add_child(edit_deck)
	bottom_row.add_child(CampaignWidgets.title_action(menu, "Enter encounter", menu._launch, true))
	bottom_row.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false))


func _add_enemy_scout(columns: Container, narrow: bool = false) -> void:
	var panel := CampaignWidgets.scout_panel(16, "Click a card to inspect its keywords.", 16, menu._show_card_detail)
	if panel == null:
		return
	panel.custom_minimum_size = Vector2(560, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if narrow else Control.SIZE_SHRINK_END
	columns.add_child(panel)
