extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the home/title screen and the run-end screen into the campaign menu
## body. Menu callbacks stay on CampaignMenu; this helper only lays out widgets.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color(0.02, 0.05, 0.05, 0.08))
	var intro := VBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_theme_constant_override("separation", 12)
	body.add_child(intro)
	intro.add_child(CampaignWidgets.label("◆   MONSTER BATTLE CCG", 19, CampaignWidgets.GOLD, true))
	var title := CampaignWidgets.label("THE SHADOW\nROAD", 94, Color("#f0d79c"), true)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	var display_font := SystemFont.new()
	display_font.font_names = PackedStringArray(["Georgia", "Cambria", "Liberation Serif"])
	display_font.font_weight = 700
	title.add_theme_font_override("font", display_font)
	title.add_theme_constant_override("line_spacing", -15)
	title.add_theme_color_override("font_shadow_color", Color(0.02, 0.06, 0.06, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 5)
	intro.add_child(title)
	var subtitle := CampaignWidgets.label("A monster card campaign through the wilds", 24, CampaignWidgets.MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
	intro.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size.y = 16
	intro.add_child(gap)
	var first: Button
	if menu._has_active_run():
		first = CampaignWidgets.title_action(menu, "Continue campaign", menu._show_route, true)
		intro.add_child(first)
	var new_button := CampaignWidgets.title_action(menu, "New campaign", menu._new_campaign, first == null)
	intro.add_child(new_button)
	intro.add_child(CampaignWidgets.title_action(menu, "Training battle", menu._training, false))
	var secondary := HBoxContainer.new()
	secondary.add_theme_constant_override("separation", 12)
	secondary.add_child(CampaignWidgets.title_action(menu, "Card Explorer", menu._open_card_explorer, false))
	secondary.add_child(CampaignWidgets.title_action(menu, "Boss Dossier", menu._open_boss_dossier, false))
	intro.add_child(secondary)
	intro.add_child(CampaignWidgets.title_action(menu, "Profile", menu._open_profile, false))
	intro.add_child(CampaignWidgets.title_action(menu, "Settings", menu._open_settings, false))
	if first == null:
		first = new_button
	menu._focus_if_inside_tree.call_deferred(first)
	if not CampaignSession.save_error.is_empty():
		body.add_child(CampaignWidgets.label(CampaignSession.save_error, 16, Color("#e37d62")))


func build_run_end(body: VBoxContainer, phase: String) -> void:
	menu._begin_screen(Color("#101c1c", 0.70))
	body.add_child(CampaignWidgets.label("RUN COMPLETE" if phase == "complete" else "RUN ENDED", 18, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.label("The Shadow Road" if phase == "complete" else "The road claims your warband", 52, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.label(
		"Every encounter is cleared." if phase == "complete" else "Try the encounter again, or return to the main menu.",
		20, CampaignWidgets.MUTED))
	if phase == "complete":
		body.add_child(CampaignWidgets.label(CampaignSession.profile_progress_text(), 17, CampaignWidgets.GOLD))
	var end_actions := HBoxContainer.new()
	end_actions.add_theme_constant_override("separation", 16)
	body.add_child(end_actions)
	if phase == "failed":
		end_actions.add_child(CampaignWidgets.title_action(menu, "Retry encounter", menu._retry, true))
		end_actions.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false))
	else:
		end_actions.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, true))
