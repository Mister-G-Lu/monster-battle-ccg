extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the Card Explorer screen into the campaign menu body. Discovered
## player cards render at full colour; undiscovered cards stay greyed out but
## remain clickable for inspection.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")
const CardExplorer = preload("res://scripts/core/card_explorer.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")

## One visible grid row (5 columns of 350px cards in the 356px scroll).
const PAGE_SIZE := 5


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer, explorer: CardExplorer, ids: Array) -> void:
	menu._begin_screen(Color("#101c1c", 0.86), 8)
	var pages := CardExplorer.page_count(ids.size(), PAGE_SIZE)
	var page := clampi(int(menu.explorer_page), 0, pages - 1)
	var all_ids: Array = explorer.all_ids()
	var discovered_total := 0
	for raw_id in all_ids:
		if CampaignSession.is_card_discovered(str(raw_id)):
			discovered_total += 1
	body.add_child(CampaignWidgets.center_label("COLLECTION  /  CARD EXPLORER", 15, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.center_label("Card Explorer", 38, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.center_label(
		"DISCOVERED  %d / %d   ·   SHOWING  %d CARDS" % [discovered_total, all_ids.size(), ids.size()],
		15, CampaignWidgets.GOLD))
	body.add_child(CampaignWidgets.center_label(
		"Cards you own in a campaign or training battle light up. Undiscovered cards stay grey.",
		14, CampaignWidgets.MUTED))
	var filter_row := CampaignWidgets.tab_row(body, 6)
	var filter_label := CampaignWidgets.label("FILTER", 13, CampaignWidgets.GOLD, true)
	filter_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	filter_row.add_child(filter_label)
	for raw_key in explorer.filter_options():
		var key := str(raw_key)
		CampaignWidgets.pill_tab(
			filter_row, _filter_caption(key), str(menu.explorer_filter) == key,
			"explorer_filter", key, menu._set_explorer_filter.bind(key), Vector2(88, 30))
	var sort_row := CampaignWidgets.tab_row(body, 8)
	var sort_label := CampaignWidgets.label("SORT", 13, CampaignWidgets.GOLD, true)
	sort_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	sort_row.add_child(sort_label)
	CampaignWidgets.pill_tab(
		sort_row, "Faction", str(menu.explorer_sort) == CardExplorer.SORT_FACTION,
		"explorer_sort", CardExplorer.SORT_FACTION,
		menu._set_explorer_sort.bind(CardExplorer.SORT_FACTION), Vector2(120, 30))
	CampaignWidgets.pill_tab(
		sort_row, "Crystal", str(menu.explorer_sort) == CardExplorer.SORT_CRYSTAL,
		"explorer_sort", CardExplorer.SORT_CRYSTAL,
		menu._set_explorer_sort.bind(CardExplorer.SORT_CRYSTAL), Vector2(120, 30))
	var page_ids: Array = CardExplorer.page_ids(ids, page, PAGE_SIZE)
	var dimmed: Array = []
	for raw_id in page_ids:
		if not CampaignSession.is_card_discovered(str(raw_id)):
			dimmed.append(str(raw_id))
	CampaignWidgets.card_scroll_grid(
		body, page_ids, CampaignSession.cards, "explorer_%d" % page, 356.0,
		menu._inspect_explorer_card, menu._show_card_detail, dimmed)
	_add_pager(body, page, pages)
	var back := CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(back)


func _add_pager(body: VBoxContainer, page: int, pages: int) -> void:
	var pager := HBoxContainer.new()
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	pager.add_theme_constant_override("separation", 14)
	body.add_child(pager)
	var prev := CampaignWidgets.pill_tab(
		pager, "◀ Prev", page > 0, "explorer_page", "prev",
		menu._step_explorer_page.bind(-1), Vector2(120, 32))
	prev.disabled = page <= 0
	var page_label := CampaignWidgets.center_label("Page %d / %d" % [page + 1, pages], 15, CampaignWidgets.MUTED)
	page_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	pager.add_child(page_label)
	var next := CampaignWidgets.pill_tab(
		pager, "Next ▶", page < pages - 1, "explorer_page", "next",
		menu._step_explorer_page.bind(1), Vector2(120, 32))
	next.disabled = page >= pages - 1


func _filter_caption(key: String) -> String:
	match key:
		CardExplorer.FILTER_ALL:
			return "All"
		CardExplorer.FILTER_NEUTRAL:
			return "Neutral"
		CardExplorer.FILTER_DUAL:
			return "Dual"
		_:
			return str(UIFactory.FACTION_NAMES.get(key, key.capitalize()))
