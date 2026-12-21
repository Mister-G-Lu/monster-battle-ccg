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
	"hunger": "Hunger damages your creatures from turn 4 onward.",
	"flamewave": "Flame Wave burns your creatures every third turn; the boss enrages below half strength.",
	"warding": "Warding reduces enemy damage taken from strong attacks.",
	"toll": "Umbral Toll drains your front creature from turn 3 and summons Wraithguard below half strength."
}

# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color("#101c1c", 0.70), 12)
	var act: Dictionary = CampaignSession.current_act()
	var current: Dictionary = CampaignSession.current_node()
	var all_nodes := CampaignSession.nodes()
	var deck_sizes: Dictionary = CampaignSession.deck_pile_sizes()
	var node_index := CampaignSession.node_index()
	body.add_child(CampaignWidgets.label("CAMPAIGN  /  ROUTE  /  STEP %d OF %d" % [node_index + 1, all_nodes.size()], 18, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.label(str(act.get("name", "The Shadow Road")), 48, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.label(str(act.get("sub", "")), 22, CampaignWidgets.MUTED))
	var columns := HBoxContainer.new()
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_theme_constant_override("separation", 22)
	body.add_child(columns)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	columns.add_child(info)
	var cleared: Array = []
	for i in range(mini(node_index, all_nodes.size())):
		cleared.append(str(all_nodes[i].get("id", "")))
	var map := RouteMap.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.configure(act.get("nodes", []), str(current.get("id", "")), cleared)
	map.enter_requested.connect(menu._launch)
	info.add_child(map)
	info.add_child(CampaignWidgets.label("%s  ·  %s" % [str(current.get("type", "skirmish")).to_upper(), str(current.get("name", ""))], 18, CampaignWidgets.GOLD))
	var node_desc := CampaignWidgets.label(str(current.get("desc", "")), 20, CampaignWidgets.TEXT)
	node_desc.custom_minimum_size.x = 760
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
		power_note.custom_minimum_size.x = 760
		power_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(power_note)
	_add_enemy_scout(columns)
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
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	body.add_child(actions)
	var view_deck := CampaignWidgets.title_action(menu, "View deck", menu._show_deck_popup, false)
	view_deck.custom_minimum_size = Vector2(240, 64)
	actions.add_child(view_deck)
	if CampaignSession.can_edit_deck():
		var edit_deck := CampaignWidgets.title_action(menu, "Edit deck", menu._open_deck_editor, false)
		edit_deck.custom_minimum_size = Vector2(280, 64)
		actions.add_child(edit_deck)
	actions.add_child(CampaignWidgets.title_action(menu, "Enter encounter", menu._launch, true))
	actions.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false))


func _add_enemy_scout(columns: HBoxContainer) -> void:
	var panel := CampaignWidgets.scout_panel(14, "Click a card to inspect its keywords.", 13, menu._show_card_detail)
	if panel == null:
		return
	panel.custom_minimum_size = Vector2(560, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	columns.add_child(panel)
