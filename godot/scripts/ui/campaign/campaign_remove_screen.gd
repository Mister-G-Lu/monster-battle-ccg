extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the deck-thinning/remove screen into the campaign menu body.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	var from_camp := CampaignSession.remove_source() == "camp"
	var rest_left := CampaignSession.camp_rest_remaining() if from_camp else 0
	var rest_touched := from_camp and CampaignSession.camp_rest_touched()
	menu._begin_screen(Color("#101c1c", 0.84), 12)
	body.add_child(CampaignWidgets.center_label("CAMP  /  REST" if from_camp else "SKIPPED RECRUIT  /  DECK THINNING", 18, CampaignWidgets.GOLD, true))
	if from_camp:
		var rest_heading := "Remove one card from your warband" if rest_left <= 1 else "Remove %d cards from your warband" % rest_left
		body.add_child(CampaignWidgets.center_label(rest_heading, 38, CampaignWidgets.TEXT, true))
	else:
		body.add_child(CampaignWidgets.center_label("Remove one card from your warband", 38, CampaignWidgets.TEXT, true))
	var blurb := "Skipping the recruit lets you cut one card from your deck."
	if from_camp:
		blurb = "Rest by the fire: cut %s from your deck." % ("one more card" if rest_left <= 1 else "%d cards" % rest_left)
	body.add_child(CampaignWidgets.center_label(blurb, 17, CampaignWidgets.MUTED))
	var ids: Array = CampaignSession.deck_card_ids()
	if CampaignSession.opening_mode() == CampaignSession.OPENING_PACK:
		ids = CampaignSession.collection_card_ids()
	var grid := CampaignWidgets.card_scroll_grid(
		body, ids, CampaignSession.cards, "remove", 356.0, menu._remove_card, menu._show_card_detail)
	if grid.get_child_count() == 0:
		CampaignWidgets.hide_empty_card_grid(grid)
		body.add_child(CampaignWidgets.center_label("No cards left to remove.", 18, CampaignWidgets.GOLD))
	else:
		body.add_child(CampaignWidgets.center_label("Click a card to remove it  ·  Right-click to inspect keywords", 15, CampaignWidgets.MUTED))
	var keep_caption := "Back to camp"
	if rest_touched:
		keep_caption = "Finish rest"
	elif not from_camp:
		keep_caption = "Keep warband"
	var keep := CampaignWidgets.title_action(menu, keep_caption, menu._cancel_remove, false)
	keep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(keep)

