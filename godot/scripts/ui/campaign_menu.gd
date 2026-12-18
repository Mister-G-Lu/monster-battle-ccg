extends Control

const BattleTable = preload("res://scripts/ui/battle_table.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const ContentLoader = preload("res://scripts/core/content_loader.gd")
const TitleBackdrop = preload("res://scripts/ui/title_backdrop.gd")
const TitleAction = preload("res://scripts/ui/title_action.gd")
const RouteMap = preload("res://scripts/ui/route_map.gd")
const PlaybackSettings = preload("res://scripts/ui/playback_settings.gd")
const Sfx = preload("res://scripts/ui/sfx.gd")
const GOLD := Color("#e5bd75")
const TEXT := Color("#f1ecd9")
const MUTED := Color("#b5baa8")
const POWER_NOTES := {
	"muster": "Muster summons a Beast Whelp on turns 3 and 4.",
	"plunder": "Plunder steals one crystal from turn 2 onward.",
	"bloodlust": "Bloodlust raises enemy attack on turn 4.",
	"overgrowth": "Overgrowth summons Saplings while the enemy has cards left.",
	"hunger": "Hunger damages your creatures from turn 4 onward.",
	"flamewave": "Flame Wave damages your creatures every third turn.",
	"warding": "Warding reduces enemy damage taken from strong attacks.",
	"toll": "The final boss's special hero health rules are planned."
}

var body: VBoxContainer
var veil: ColorRect
var title_backdrop: Control


func _ready() -> void:
	theme = UIFactory.dark_theme()
	var background := BattleTable.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	title_backdrop = TitleBackdrop.new()
	title_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_backdrop)
	veil = ColorRect.new()
	veil.color = Color("#101c1c", 0.42)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + edge, 100)
	for edge in ["top", "bottom"]:
		margins.add_theme_constant_override("margin_" + edge, 68)
	add_child(margins)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	margins.add_child(body)
	if CampaignSession.return_to_route:
		CampaignSession.return_to_route = false
		_show_route()
	else:
		_show_home()


func _clear() -> void:
	if title_backdrop != null:
		title_backdrop.hide()
		veil.color = Color("#101c1c", 0.42)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()


func _label(value: String, font_size: int, color: Color, bold := false) -> Label:
	return UIFactory.label(value, font_size, color, bold)


func _center_label(value: String, font_size: int, color: Color, bold := false) -> Label:
	var label := _label(value, font_size, color, bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _button(value: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(290, 54)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_stylebox_override("normal", UIFactory.flat_style(Color("#d8aa5c") if primary else Color("#253833"), GOLD if primary else Color("#718475"), 8, 2, 12, 6))
	button.add_theme_stylebox_override("hover", UIFactory.flat_style(Color("#eed095") if primary else Color("#395047"), GOLD, 8, 2, 12, 6))
	button.add_theme_color_override("font_color", Color("#18221c") if primary else TEXT)
	button.add_theme_color_override("font_hover_color", Color("#18221c") if primary else TEXT)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.pressed.connect(action)
	return button


func _show_home() -> void:
	_clear()
	title_backdrop.show()
	veil.color = Color(0.02, 0.05, 0.05, 0.08)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	var intro := VBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_theme_constant_override("separation", 12)
	body.add_child(intro)
	intro.add_child(_label("◆   MONSTER BATTLE CCG", 19, GOLD, true))
	var title := _label("THE SHADOW\nROAD", 94, Color("#f0d79c"), true)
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
	var subtitle := _label("A monster card campaign through the wilds", 24, MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
	intro.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size.y = 16
	intro.add_child(gap)
	var first: Button
	if not CampaignSession.run.is_empty() and CampaignSession.run.get("phase") in ["opening", "route", "draft", "failed"]:
		first = _title_action("Continue campaign", _show_route, true)
		intro.add_child(first)
	var new_button := _title_action("New campaign", _new_campaign, first == null)
	intro.add_child(new_button)
	intro.add_child(_title_action("Training battle", _training, false))
	intro.add_child(_title_action("Settings", _open_settings, false))
	if first == null:
		first = new_button
	first.grab_focus.call_deferred()
	if not CampaignSession.save_error.is_empty():
		body.add_child(_label(CampaignSession.save_error, 16, Color("#e37d62")))


func _title_action(caption: String, action: Callable, primary: bool) -> Button:
	var button := TitleAction.new()
	button.caption = caption
	button.primary = primary
	button.custom_minimum_size = Vector2(380, 64)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(func():
		Sfx.play(self, "select", -4.0)
		action.call())
	return button


func _new_campaign() -> void:
	if not CampaignSession.run.is_empty() and CampaignSession.run.get("phase") in ["opening", "route", "draft"]:
		var confirm := ConfirmationDialog.new()
		confirm.theme = UIFactory.dark_theme()
		confirm.title = "Start a new campaign?"
		confirm.dialog_text = "This replaces your saved run."
		confirm.confirmed.connect(_start_run)
		confirm.visibility_changed.connect(func():
			if not confirm.visible:
				confirm.queue_free())
		add_child(confirm)
		confirm.popup_centered()
	else:
		_start_run()


func _start_run() -> void:
	var loaded := ContentLoader.read_json("res://data/battle_setup.json")
	if not loaded.ok:
		return
	CampaignSession.new_run(loaded.data.player_deck)
	_show_route()


func _training() -> void:
	CampaignSession.battle_active = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _open_settings() -> void:
	var dialog := PlaybackSettings.new()
	dialog.rate_changed.connect(func(_rate: float): pass)
	add_child(dialog)
	dialog.popup_centered(Vector2i(460, 260))


func _show_route() -> void:
	var phase := str(CampaignSession.run.get("phase", "route"))
	if phase == "opening":
		_show_opening()
		return
	if phase == "draft":
		_show_draft()
		return
	_clear()
	title_backdrop.show()
	veil.color = Color("#101c1c", 0.70)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	if phase in ["failed", "complete"]:
		body.add_child(_label("RUN COMPLETE" if phase == "complete" else "RUN ENDED", 18, GOLD, true))
		body.add_child(_label("The Shadow Road" if phase == "complete" else "The road claims your warband", 52, TEXT, true))
		body.add_child(_label(
			"Every encounter is cleared." if phase == "complete" else "Try the encounter again, or return to the main menu.",
			20, MUTED))
		var end_actions := HBoxContainer.new()
		end_actions.add_theme_constant_override("separation", 16)
		body.add_child(end_actions)
		if phase == "failed":
			end_actions.add_child(_title_action("Retry encounter", _retry, true))
			end_actions.add_child(_title_action("Main menu", _show_home, false))
		else:
			end_actions.add_child(_title_action("Main menu", _show_home, true))
		return
	var act: Dictionary = CampaignSession.current_act()
	var current: Dictionary = CampaignSession.current_node()
	var all_nodes := CampaignSession.nodes()
	var deck: Dictionary = CampaignSession.run.get("deck", {})
	body.add_child(_label("CAMPAIGN  /  ROUTE  /  STEP %d OF %d" % [int(CampaignSession.run.get("node", 0)) + 1, all_nodes.size()], 18, GOLD, true))
	body.add_child(_label(str(act.get("name", "The Shadow Road")), 48, TEXT, true))
	body.add_child(_label(str(act.get("sub", "")), 22, MUTED))
	var cleared: Array = []
	for i in range(mini(int(CampaignSession.run.get("node", 0)), all_nodes.size())):
		cleared.append(str(all_nodes[i].get("id", "")))
	var map := RouteMap.new()
	map.configure(act.get("nodes", []), str(current.get("id", "")), cleared)
	map.enter_requested.connect(_launch)
	body.add_child(map)
	body.add_child(_label("%s  ·  %s" % [str(current.get("type", "skirmish")).to_upper(), str(current.get("enemyName", ""))], 18, GOLD))
	body.add_child(_label(str(current.get("desc", "")), 20, TEXT))
	var power: Dictionary = current.get("power", {})
	if not power.is_empty():
		body.add_child(_label(str(POWER_NOTES.get(str(power.get("id", "")), "")), 18, GOLD))
	var roster_text := "Warband  ·  %d creatures  ·  %d items" % [deck.get("monsters", []).size(), deck.get("items", []).size()]
	var roster := _label(roster_text, 16, MUTED)
	# Keep the long label out of the button row: autowrap would squeeze it to one letter per line.
	roster.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.add_child(roster)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	body.add_child(actions)
	actions.add_child(_title_action("Enter encounter", _launch, true))
	actions.add_child(_title_action("Main menu", _show_home, false))


func _retry() -> void:
	CampaignSession.retry_current()
	_show_route()


func _launch() -> void:
	CampaignSession.battle_active = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _show_opening() -> void:
	_clear()
	title_backdrop.show()
	veil.color = Color("#101c1c", 0.77)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	var step := CampaignSession.opening_step()
	var total := CampaignSession.OPENING_MONSTERS + CampaignSession.OPENING_ITEMS
	var category := "creature" if step < CampaignSession.OPENING_MONSTERS else "item"
	body.add_child(_center_label("OPENING DRAFT   /   %d OF %d" % [step + 1, total], 18, GOLD, true))
	body.add_child(_center_label("Choose a starting %s" % category, 44, TEXT, true))
	body.add_child(_center_label("These four picks form your first battle hand.", 20, MUTED))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	body.add_child(row)
	for id in CampaignSession.run.get("opening_offers", []):
		var card: Dictionary = CampaignSession.cards.get(str(id), {})
		if card.is_empty():
			continue
		_add_draft_card(row, card, _pick_opening.bind(str(id)), row.get_child_count())
	var hand: Dictionary = CampaignSession.run.get("opening_hand", {})
	var picked: Array[String] = []
	for id in hand.get("monsters", []) + hand.get("items", []):
		picked.append(str(CampaignSession.cards.get(str(id), {}).get("name", id)))
	body.add_child(_center_label("Selected   ·   " + (" / ".join(picked) if not picked.is_empty() else "None yet"), 18, GOLD))
	var back := _title_action("Main menu", _show_home, false)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(back)


func _add_draft_card(row: HBoxContainer, card: Dictionary, action: Callable, index: int) -> void:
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
	view.configure(data, -1, false, true)
	view.pressed.connect(func():
		Sfx.play(self, "select", -4.0)
		action.call())
	view.mouse_entered.connect(_draft_hover.bind(view, angle, true))
	view.mouse_exited.connect(_draft_hover.bind(view, angle, false))


func _draft_hover(view: Control, angle: float, entering: bool) -> void:
	var tween := view.create_tween().set_parallel(true)
	tween.tween_property(view, "rotation", 0.0 if entering else angle, 0.15)
	tween.tween_property(view, "scale", Vector2.ONE * (1.06 if entering else 1.0), 0.15)


func _pick_opening(id: String) -> void:
	CampaignSession.choose_opening(id)
	_show_route()


func _show_draft() -> void:
	_clear()
	title_backdrop.show()
	veil.color = Color("#101c1c", 0.77)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_center_label("VICTORY  /  RECRUIT", 18, GOLD, true))
	body.add_child(_center_label("Choose a card for your warband", 44, TEXT, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	body.add_child(row)
	for id in CampaignSession.run.get("draft", []):
		var card: Dictionary = CampaignSession.cards.get(str(id), {})
		if card.is_empty():
			continue
		_add_draft_card(row, card, _recruit.bind(str(id)), row.get_child_count())
	var skip := _title_action("Skip recruit", _recruit.bind(""), false)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(skip)


func _recruit(id: String) -> void:
	CampaignSession.choose_recruit(id)
	_show_route()
