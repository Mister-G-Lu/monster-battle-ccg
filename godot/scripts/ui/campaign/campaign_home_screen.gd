extends "res://scripts/ui/campaign/campaign_screen.gd"

## Builds the home/title screen and the run-end screen into the campaign menu
## body. Menu callbacks stay on CampaignMenu; this helper only lays out widgets.

const CampaignWidgets = preload("res://scripts/ui/campaign/campaign_widgets.gd")

const COLUMN_GAP := 24.0
const MENU_MIN_WIDTH := 820.0
const MENU_MAX_WIDTH := 1040.0


# dup-ok: campaign screen build interface shared by sibling screens
func build(body: VBoxContainer) -> void:
	menu._begin_screen(Color(0.02, 0.05, 0.05, 0.08))
	var menu_width := clampf(CampaignWidgets.page_span_width(menu), MENU_MIN_WIDTH, MENU_MAX_WIDTH)
	var column_width := floorf((menu_width - COLUMN_GAP) * 0.5)
	var home := VBoxContainer.new()
	home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	home.custom_minimum_size = Vector2(menu_width, 0)
	home.add_theme_constant_override("separation", 18)
	body.add_child(home)
	var intro := VBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.add_theme_constant_override("separation", 12)
	home.add_child(intro)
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
	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", int(COLUMN_GAP))
	home.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	columns.add_child(right)
	var has_run: bool = menu._has_active_run()
	if has_run:
		left.add_child(_home_action("Continue campaign", menu._show_route, true, column_width))
	left.add_child(_home_action("New campaign", menu._new_campaign, not has_run, column_width))
	left.add_child(_home_action("Training battle", menu._training, false, column_width))
	left.add_child(_home_action("Profile", menu._open_profile, false, column_width))
	right.add_child(_home_action("Card Explorer", menu._open_card_explorer, false, column_width))
	right.add_child(_home_action("Boss Dossier", menu._open_boss_dossier, false, column_width))
	right.add_child(_home_action("Settings", menu._open_settings, false, column_width))
	if not CampaignSession.save_error.is_empty():
		home.add_child(CampaignWidgets.label(CampaignSession.save_error, 16, Color("#e37d62")))


func _home_action(caption: String, action: Callable, primary: bool, column_width: float) -> Button:
	var button := CampaignWidgets.title_action(menu, caption, action, primary)
	button.custom_minimum_size = Vector2(column_width, 64)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func build_run_end(body: VBoxContainer, phase: String) -> void:
	menu._begin_screen(Color("#101c1c", 0.70))
	body.add_child(CampaignWidgets.label("RUN COMPLETE" if phase == "complete" else "RUN ENDED", 18, CampaignWidgets.GOLD, true))
	body.add_child(CampaignWidgets.label("The Shadow Road" if phase == "complete" else "The road claims your warband", 52, CampaignWidgets.TEXT, true))
	body.add_child(CampaignWidgets.label(
		"Every encounter is cleared." if phase == "complete" else "Try the encounter again, or return to the main menu.",
		20, CampaignWidgets.MUTED))
	if phase == "complete":
		body.add_child(CampaignWidgets.label(CampaignSession.profile_progress_text(), 17, CampaignWidgets.GOLD))
		_add_hydra_status(body)
	var end_actions := HBoxContainer.new()
	end_actions.add_theme_constant_override("separation", 16)
	body.add_child(end_actions)
	if phase == "failed":
		end_actions.add_child(CampaignWidgets.title_action(menu, "Retry encounter", menu._retry, true))
		end_actions.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false))
	elif phase == "complete" and CampaignSession.hydra_available():
		var challenge := CampaignWidgets.title_action(menu, "Challenge Chromatic Hydra", menu._challenge_hydra, true)
		challenge.custom_minimum_size = Vector2(440, 64)
		end_actions.add_child(challenge)
		end_actions.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, false))
	else:
		end_actions.add_child(CampaignWidgets.title_action(menu, "Main menu", menu._show_home, true))


func _add_hydra_status(body: VBoxContainer) -> void:
	if CampaignSession.profile_clears() <= 0:
		return
	body.add_child(CampaignWidgets.label(
		"POST-GAME BOSS  ·  " + CampaignSession.hydra_status_text().to_upper(),
		17, CampaignWidgets.GOLD, true))
	if CampaignSession.hydra_hp() <= 0:
		return
	if bool(CampaignSession.run.get("hydra_attempted", false)):
		body.add_child(CampaignWidgets.label(
			"The Hydra keeps its wounds. Clear another campaign to challenge it again.",
			16, CampaignWidgets.MUTED))
	else:
		body.add_child(CampaignWidgets.label(
			"Melee 5 · Rally 2 · Immunity  ·  Summons a head each enemy turn from round 2 (max 2)  ·  Damage persists across runs",
			16, CampaignWidgets.MUTED))
