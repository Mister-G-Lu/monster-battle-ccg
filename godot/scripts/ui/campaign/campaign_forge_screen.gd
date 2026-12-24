# dup-ok: campaign screen header and grid interface shared by sibling screens
extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the Forge camp screen into the campaign menu body. Pick one owned
## creature, equip or armor card; all copies gain +2 HP and cost 1 less for the rest of the run.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color("#101c1c", 0.84), 10)
	body.add_child(CampaignWidgets.center_label("INTERLUDE  /  FORGE", 18, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.center_label("Forge a card", 38, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.center_label(
		"Choose one owned card. All copies gain +%d HP and cost %d less for the rest of this run." % [CampaignSession.FORGED_HP_BONUS, CampaignSession.FORGED_COST_DISCOUNT],
		17, CampaignWidgets.MUTED))
	var upgrade_ids := CampaignSession.upgraded_card_ids()
	if not upgrade_ids.is_empty():
		var names: Array[String] = []
		for raw_id in upgrade_ids:
			var cid := str(raw_id)
			names.append("%s +%d HP / -%d cost" % [
				str(CampaignSession.cards.get(cid, {}).get("name", cid)),
				CampaignSession.FORGED_HP_BONUS, CampaignSession.FORGED_COST_DISCOUNT,
			])
		body.add_child(CampaignWidgets.center_label(
			"FORGED  ·  " + "  ·  ".join(names), 15, CampaignWidgets.GOLD))
	var ids: Array = CampaignSession.forge_card_ids()
	var on_inspect := func(card: Dictionary) -> void:
		menu._show_card_detail(card)
	var grid := CampaignWidgets.card_scroll_grid(
		body, ids, CampaignSession.cards, "forge", menu._forge_card, on_inspect, [], upgrade_ids)
	if grid.get_child_count() == 0:
		CampaignWidgets.hide_empty_card_grid(grid)
		body.add_child(CampaignWidgets.center_label(
			"No cards left to forge. Every eligible card already has its forge bonus.", 18, CampaignWidgets.GOLD))
	else:
		body.add_child(CampaignWidgets.center_label(
			"Click a card to forge it  ·  Right-click to inspect keywords", 15, CampaignWidgets.MUTED))
	var back := CampaignWidgets.title_action(menu, "Back to camp", menu._cancel_forge, false)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(back)
