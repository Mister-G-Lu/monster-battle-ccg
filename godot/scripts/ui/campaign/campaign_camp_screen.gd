extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the inter-act camp screen into the campaign menu body.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color("#101c1c", 0.84), 12)
	body.add_child(CampaignWidgets.center_label("INTERLUDE  /  CAMP", 18, CampaignWidgets.GOLD, true))
	var act: Dictionary = CampaignSession.current_act()
	var act_name := str(act.get("name", "the road ahead"))
	body.add_child(CampaignWidgets.center_label("Make camp before %s" % act_name, 42, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.center_label("Choose one camp reward. It lasts for the rest of this run.", 18, CampaignWidgets.MUTED))
	var crystals := CampaignSession.starting_crystals()
	body.add_child(CampaignWidgets.center_label(
		"STARTING CRYSTALS  ·  %d each battle" % crystals,
		16, CampaignWidgets.GOLD))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	var rest_count := CampaignSession.camp_rest_removals()
	var rest_desc := "Remove up to %s from your warband." % ("one card" if rest_count == 1 else "%d cards" % rest_count)
	var rest_caption := "Rest & remove %d card%s" % [rest_count, "" if rest_count == 1 else "s"]
	grid.add_child(CampaignWidgets.camp_choice(menu, "Rest", rest_desc, rest_caption, "rest", menu._choose_camp))
	grid.add_child(CampaignWidgets.camp_choice(menu, "Recruit", "Take one extra recruit from any faction.", "Recruit a bonus card", "recruit", menu._choose_camp))
	grid.add_child(CampaignWidgets.camp_choice(menu, "Crystal", "Start every later battle with +%d crystals." % CampaignSession.CAMP_CRYSTAL_GAIN, "Take crystal boon", "crystal", menu._choose_camp))
	grid.add_child(CampaignWidgets.camp_choice(menu, "Forge", "One owned card: all copies gain +%d HP and cost %d less." % [CampaignSession.FORGED_HP_BONUS, CampaignSession.FORGED_COST_DISCOUNT], "Forge a card", "forge", menu._choose_camp))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	body.add_child(actions)
	var view_deck := CampaignWidgets.title_action(menu, "View deck", menu._show_deck_popup, false)
	view_deck.custom_minimum_size = Vector2(260, 64)
	actions.add_child(view_deck)
	var back := CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false)
	back.custom_minimum_size = Vector2(300, 64)
	actions.add_child(back)
