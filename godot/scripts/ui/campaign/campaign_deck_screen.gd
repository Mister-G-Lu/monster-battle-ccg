extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the pack-opening deck build screen and the between-battle deck editor
## into the campaign menu body. Cards move between the deck and reserve piles.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color("#101c1c", 0.84), 10)
	var building := CampaignSession.phase() == "build"
	body.add_child(CampaignWidgets.center_label(
		"PACK DRAFT  /  BUILD YOUR DECK" if building else "WARBAND  /  DECK EDITOR",
		18, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.center_label(
		"Build your starting deck" if building else "Edit your deck",
		36, CampaignWidgets.TEXT, true))
	var deck_sizes: Dictionary = CampaignSession.deck_pile_sizes()
	var reserve_sizes: Dictionary = CampaignSession.reserve_pile_sizes()
	var deck_monsters := int(deck_sizes.get("monsters", 0))
	var deck_items := int(deck_sizes.get("items", 0))
	var reserve_monsters := int(reserve_sizes.get("monsters", 0))
	var reserve_items := int(reserve_sizes.get("items", 0))
	var editor_monster_cap: int = CampaignSession.deck_editor_limit("monsters")
	var editor_item_cap: int = CampaignSession.deck_editor_limit("items")
	var hint := "Click a card to move it between your deck and reserve. The deck holds up to %d creatures and %d items. Right-click to inspect keywords." % [
		editor_monster_cap, editor_item_cap,
	]
	if building:
		hint = "Pick %d creatures and %d items from the packs. Extra cards stay in the reserve." % [
			CampaignSession.BUILD_DECK_MONSTERS, CampaignSession.BUILD_DECK_ITEMS,
		]
	body.add_child(CampaignWidgets.center_label(hint, 16, CampaignWidgets.MUTED))
	var cap_monsters := CampaignSession.BUILD_DECK_MONSTERS if building else editor_monster_cap
	var cap_items := CampaignSession.BUILD_DECK_ITEMS if building else editor_item_cap
	body.add_child(CampaignWidgets.center_label(
		"DECK  %d/%d creatures  ·  %d/%d items   |   RESERVE  %d creatures  ·  %d items" % [
			deck_monsters, cap_monsters, deck_items, cap_items,
			reserve_monsters, reserve_items,
		], 16, CampaignWidgets.GOLD))
	var tab := str(menu.deck_tab)
	if tab not in ["deck", "reserve"]:
		tab = "reserve"
	var tabs := CampaignWidgets.tab_row(body)
	CampaignWidgets.pill_tab(
		tabs, "Deck", tab == "deck", "deck_tab", "deck", menu._set_deck_tab.bind("deck"), Vector2(170, 36))
	CampaignWidgets.pill_tab(
		tabs, "Reserve", tab == "reserve", "deck_tab", "reserve", menu._set_deck_tab.bind("reserve"), Vector2(170, 36))
	var ids: Array = CampaignSession.deck_card_ids() if tab == "deck" else CampaignSession.reserve_card_ids()
	var grid := CampaignWidgets.card_scroll_grid(
		body, ids, CampaignSession.cards, "deck_%s" % tab, menu._move_deck_card, menu._show_card_detail, [], CampaignSession.upgraded_card_ids())
	if grid.get_child_count() == 0:
		CampaignWidgets.hide_empty_card_grid(grid)
		var empty_text := "Your deck is empty. Add cards from the reserve."
		if tab == "reserve":
			empty_text = "The reserve is empty. Every owned card is in your deck."
		body.add_child(CampaignWidgets.center_label(empty_text, 18, CampaignWidgets.GOLD))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	body.add_child(actions)
	if building:
		var auto_button := CampaignWidgets.title_action(menu, "Auto-build", menu._auto_build, false)
		auto_button.custom_minimum_size = Vector2(320, 64)
		actions.add_child(auto_button)
		var start_button := CampaignWidgets.title_action(menu, "Start run", menu._finish_build, true)
		start_button.custom_minimum_size = Vector2(320, 64)
		start_button.disabled = deck_monsters != CampaignSession.BUILD_DECK_MONSTERS or deck_items != CampaignSession.BUILD_DECK_ITEMS
		actions.add_child(start_button)
		actions.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false))
	else:
		var auto_button := CampaignWidgets.title_action(menu, "Auto-build", menu._auto_build, false)
		auto_button.custom_minimum_size = Vector2(260, 64)
		auto_button.tooltip_text = "Fill the deck with the highest-score cards up to the deck cap."
		actions.add_child(auto_button)
		actions.add_child(CampaignWidgets.title_action(menu, "Done", menu._close_deck_editor, true))
