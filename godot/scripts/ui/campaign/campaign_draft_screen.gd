extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the victory/camp recruit draft screen into the campaign menu body.

const CardView = preload("res://scripts/ui/cards/card_view.gd")
const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color("#101c1c", 0.84), 3)
	var from_camp := CampaignSession.draft_source() == "camp"
	body.add_child(CampaignWidgets.center_label("CAMP  /  BONUS RECRUIT" if from_camp else "VICTORY  /  RECRUIT", 18, CampaignWidgets.GOLD, true))
	var next_node: Dictionary = CampaignSession.current_node()
	var act: Dictionary = CampaignSession.current_act()
	var header_row: HBoxContainer = null
	if not next_node.is_empty():
		header_row = HBoxContainer.new()
		header_row.alignment = BoxContainer.ALIGNMENT_CENTER
		header_row.add_theme_constant_override("separation", 10)
		body.add_child(header_row)
		var header_label := CampaignWidgets.label(_header_text(next_node, act), 16, CampaignWidgets.GOLD, true)
		header_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		header_row.add_child(header_label)
		if not (CampaignSession.enemy_preview().get("cards", []) as Array).is_empty():
			header_row.add_child(CampaignWidgets.scout_header_button(menu._show_enemy_scout_popup))
	var selected := CampaignSession.draft_faction()
	var info: Dictionary = CampaignSession.faction_info(selected)
	if info.is_empty():
		body.add_child(CampaignWidgets.center_label("Choose a faction to recruit from", 40, CampaignWidgets.TEXT, true))
		body.add_child(CampaignWidgets.center_label("Each faction offers its own three cards. Every fifth draft, neutral gear takes the third slot.", 18, CampaignWidgets.MUTED))
	else:
		var color := Color(UIFactory.FACTION_COLORS.get(selected, "#9aa7bd"))
		body.add_child(CampaignWidgets.center_label("%s  ·  %s" % [str(info.get("name", "")).to_upper(), str(info.get("tagline", ""))], 36, color.lightened(0.22), true))
		body.add_child(CampaignWidgets.center_label(str(info.get("identity", "")), 16, CampaignWidgets.MUTED))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	body.add_child(tabs)
	for faction_info in CampaignSession.factions:
		CampaignWidgets.faction_tab(tabs, faction_info, selected, menu._choose_draft_faction)
	if not CampaignSession.faction_id().is_empty():
		var cross_hint := CampaignWidgets.center_label(_second_faction_hint(), 14, CampaignWidgets.GOLD)
		cross_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
		cross_hint.set_meta("second_faction_hint", true)
		body.add_child(cross_hint)
		var mixed_label := CampaignWidgets.center_label(_mixed_bonus_text(), 14, CampaignWidgets.GOLD)
		mixed_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		mixed_label.set_meta("mixed_deck_bonus", true)
		body.add_child(mixed_label)
	if info.is_empty():
		body.add_child(CampaignWidgets.center_label("Pick a faction crest above to see its 3 cards.", 17, CampaignWidgets.GOLD))
	else:
		var offers: Array = CampaignSession.current_draft_offers()
		var valid_offers: Array = []
		for raw_id in offers:
			var card_id := str(raw_id)
			if CampaignSession.cards.has(card_id):
				valid_offers.append(card_id)
		if valid_offers.is_empty():
			body.add_child(CampaignWidgets.center_label("No cards left to offer from this faction. Use the skip button to move on.", 18, CampaignWidgets.GOLD))
		else:
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 20)
			body.add_child(row)
			for raw_id in valid_offers:
				var card_id := str(raw_id)
				var card: Dictionary = CampaignSession.card_for_display(card_id)
				_add_offer_card(row, card, menu._recruit.bind(card_id), row.get_child_count(), true)
			var deck_sizes: Dictionary = CampaignSession.deck_pile_sizes()
			var reserve_sizes: Dictionary = CampaignSession.reserve_pile_sizes()
			var cap_monsters := CampaignSession.starter_deck_limit("monsters")
			var cap_items := CampaignSession.starter_deck_limit("items")
			if CampaignSession.opening_mode() == CampaignSession.OPENING_PACK:
				cap_monsters = CampaignSession.deck_editor_limit("monsters")
				cap_items = CampaignSession.deck_editor_limit("items")
			body.add_child(CampaignWidgets.center_label(
				"DECK  %d/%d creatures  ·  %d/%d items   |   RESERVE  %d creatures  ·  %d items   ·   Extra recruits go to your reserve; swap them in from the deck editor." % [
					int(deck_sizes.get("monsters", 0)), cap_monsters,
					int(deck_sizes.get("items", 0)), cap_items,
					int(reserve_sizes.get("monsters", 0)), int(reserve_sizes.get("items", 0)),
				], 15, CampaignWidgets.GOLD))
			if _offers_have_neutral(valid_offers):
				var neutral_label := CampaignWidgets.center_label("NEUTRAL GEAR AVAILABLE", 15, CampaignWidgets.GOLD, true)
				neutral_label.autowrap_mode = TextServer.AUTOWRAP_OFF
				if header_row != null:
					header_row.add_child(neutral_label)
				else:
					body.add_child(neutral_label)
			body.add_child(CampaignWidgets.center_label("Right-click a card to see keyword details and lore", 15, CampaignWidgets.MUTED))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	body.add_child(actions)
	var view_deck := CampaignWidgets.title_action(menu, "View deck", menu._show_deck_popup, false)
	view_deck.custom_minimum_size = Vector2(260, 64)
	actions.add_child(view_deck)
	var skip := CampaignWidgets.title_action(menu, "Back to camp" if from_camp else "Skip recruit", menu._skip_recruit, false)
	skip.custom_minimum_size = Vector2(340, 64)
	actions.add_child(skip)


func _add_offer_card(
	row: HBoxContainer, card: Dictionary, action: Callable, index: int, playable: bool = true
) -> CardView:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(280, 382)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holder)
	var view := CardView.new()
	view.size = Vector2(250, 350)
	view.position = Vector2(15, 16)
	view.pivot_offset = view.size * 0.5
	var angle := deg_to_rad(float(index - 1) * 4.0)
	view.rotation = angle
	holder.add_child(view)
	var data := card.duplicate(true)
	data["uid"] = str(card.get("id", "card"))
	view.configure(data, -1, false, playable)
	view.enable_keyboard_focus()
	if playable and not _offer_row_has_default(row):
		view.set_meta("nav_default", true)
	view.pressed.connect(func():
		Sfx.play(menu, "select", -4.0)
		action.call())
	view.inspect_requested.connect(menu._show_card_detail)
	view.mouse_entered.connect(CampaignWidgets.draft_hover.bind(view, angle, true))
	view.mouse_exited.connect(CampaignWidgets.draft_hover.bind(view, angle, false))
	return view


func _offer_row_has_default(row: HBoxContainer) -> bool:
	for holder in row.get_children():
		for child in holder.get_children():
			if child is CardView and bool(child.get_meta("nav_default", false)):
				return true
	return false


func _header_text(next_node: Dictionary, act: Dictionary) -> String:
	var header := "NEXT ENCOUNTER  ·  %s" % str(next_node.get("name", ""))
	var act_name := str(act.get("name", ""))
	if not act_name.is_empty():
		header += "  ·  %s" % act_name
	return header


func _offers_have_neutral(offers: Array) -> bool:
	for raw_id in offers:
		var card: Dictionary = CampaignSession.cards.get(str(raw_id), {})
		if "all" in card.get("kind_list", []):
			return true
	return false

const FACTION_TOOL_SUMMARIES := {
	"war": "War adds Reach and Rally",
	"fortune": "Fortune adds crystals",
	"balance": "Balance adds Reflect",
	"nature": "Nature adds Regeneration",
	"chaos": "Chaos adds disruption",
}


## Gold line under the faction hint: progress toward or state of the mixed deck bonus.
func _mixed_bonus_text() -> String:
	if CampaignSession.has_mixed_deck_bonus():
		return "MIXED DECK BONUS  ·  +%d starting crystal each battle" % CampaignSession.MIXED_DECK_CRYSTAL_BONUS
	return "MIXED DECK BONUS  ·  Deck: %d/%d cards from another faction for +%d starting crystal each battle" % [
		CampaignSession.mixed_deck_card_count(),
		CampaignSession.MIXED_DECK_MIN_CARDS,
		CampaignSession.MIXED_DECK_CRYSTAL_BONUS,
	]


func _second_faction_hint() -> String:
	var primary := CampaignSession.faction_id()
	var other_count := CampaignSession.cards_outside_primary(CampaignSession.collection_card_ids(), primary)
	var tool_notes: Array = []
	for info in CampaignSession.factions:
		var fid := str(info.get("id", ""))
		if fid == primary:
			continue
		if FACTION_TOOL_SUMMARIES.has(fid):
			tool_notes.append(str(FACTION_TOOL_SUMMARIES[fid]))
	if tool_notes.is_empty():
		return ""
	var primary_name := str(CampaignSession.faction_info(primary).get("name", primary))
	var partner := CampaignSession.secondary_faction_id()
	var lead := "No second faction yet. Try another tab to cover %s's gaps: " % primary_name
	if not partner.is_empty():
		var partner_name := str(CampaignSession.faction_info(partner).get("name", partner))
		lead = "Duo %s + %s: %d card%s with another faction. All five tabs stay open for rewards; check them for gaps: " % [
			primary_name, partner_name, other_count, "" if other_count == 1 else "s",
		]
	elif other_count > 0:
		lead = "Mixed deck: %d card%s with another faction beside %s. Check the other tabs for gaps: " % [
			other_count, "" if other_count == 1 else "s", primary_name,
		]
	return lead + " · ".join(PackedStringArray(tool_notes)) + "."
