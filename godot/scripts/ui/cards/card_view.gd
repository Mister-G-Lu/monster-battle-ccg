extends Button

## Warm, illustrated hand card designed to fan like a tabletop deck.
signal card_selected(hand_index: int)
signal card_drag_started(hand_index: int)
signal inspect_requested(card: Dictionary)

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const CardIllustration = preload("res://scripts/ui/cards/card_illustration.gd")
const CardArtLibrary = preload("res://scripts/ui/cards/card_art_library.gd")
const KeywordStrip = preload("res://scripts/ui/cards/keyword_strip.gd")
const TiltShader = preload("res://scripts/ui/cards/card_tilt.gdshader")

## Every readable line on a card face uses at least this font size.
const MIN_FONT_SIZE := 16
## Render the face above screen size so the 1.4x hover preview stays sharp.
const FACE_RENDER_SCALE := 1.5
const TITLE_FONT := 24
const TITLE_COMPACT_FONT := 20

var _hand_index := -1
var _card_uid := ""
var _data: Dictionary = {}
var _face: VBoxContainer
var _margin: MarginContainer
var _content: VBoxContainer
var _top: HBoxContainer
var _cost_label: Label
var _type_label: Label
var _title_label: Label
var _description_label: Label
var _keyword_strip: Control
var _footer_label: Label
var _art: CardIllustration
var _art_texture: TextureRect
var _gem: PanelContainer
var _dual_frame: Control
var _dual_colors: Array = []
var _frame_colors: Array = []
var _accent := Color("#8f6047")
var _selected := false
var _affordable := true
var _configured := false
var _compact := false
var dimmed := false
var _viewport: SubViewport
var _surface: Panel
var _material: ShaderMaterial
var _tilt := Vector2.ZERO
var _focus_ring: Panel
var _keyboard_focusable := false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL if _keyboard_focusable else Control.FOCUS_NONE
	flat = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = false
	_make_face()
	_make_focus_ring()
	focus_entered.connect(_on_focus_changed)
	focus_exited.connect(_on_focus_changed)
	if _configured:
		_render_face()
	pressed.connect(_on_pressed)
	resized.connect(_resize_surface)
	_resize_surface()


func _process(delta: float) -> void:
	var target := Vector2.ZERO
	if is_hovered() and not _card_uid.is_empty():
		var pointer := (get_local_mouse_position() / size - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
		target = Vector2(-pointer.y, pointer.x) * 0.8
	_tilt = _tilt.lerp(target, 1.0 - exp(-delta * 14.0))
	if _material != null:
		_material.set_shader_parameter("tilt", _tilt)


func _resize_surface() -> void:
	if _viewport == null or size.x < 2 or size.y < 2:
		return
	_viewport.size = Vector2i(ceili(size.x * FACE_RENDER_SCALE), ceili(size.y * FACE_RENDER_SCALE))
	_surface.size = size
	_surface.scale = Vector2(FACE_RENDER_SCALE, FACE_RENDER_SCALE)
	_material.set_shader_parameter("dimensions", size)
	_apply_metrics()
	if _configured:
		_render_face()
	else:
		_fit_title_label()


func configure(card: Dictionary, hand_index: int, selected: bool, playable: bool, affordable := true) -> void:
	_hand_index = hand_index
	_data = card.duplicate(true) if card is Dictionary else {}
	_card_uid = str(_data.get("uid", ""))
	_selected = selected
	_affordable = affordable
	_configured = true
	dimmed = false
	disabled = not playable or _card_uid.is_empty()
	_update_focus_ring()
	if _face == null:
		return
	_render_face()


## Fill the built card face from the stored configuration. Runs on configure
## and again from _ready when configure was called before the view entered the
## tree, so callers can build card rows before mounting them.
func _render_face() -> void:
	if _face == null:
		return
	if _card_uid.is_empty():
		_accent = Color("#8f6047")
		_cost_label.text = "—"
		_type_label.text = "EMPTY"
		_type_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		_title_label.text = "No card"
		_description_label.text = "Your deck is exhausted."
		_description_label.visible = true
		_keyword_strip.visible = false
		_footer_label.text = ""
		_art.card_type = "empty"
		_art.card_name = _title_label.text
		_art.tint = _accent
		_dual_colors = []
		if _dual_frame != null:
			_dual_frame.visible = false
		CardArtLibrary.show_art(_art_texture, "")
		tooltip_text = "Empty hand slot"
	else:
		var card_type := str(_data.get("type", "monster"))
		_accent = UIFactory.faction_color(_data)
		_dual_colors = UIFactory.faction_colors(_data)
		_cost_label.text = str(int(_data.get("cost", 0)))
		_type_label.text = "%s  ·  %s" % [UIFactory.card_type_name(card_type).to_upper(), UIFactory.faction_name(_data).to_upper()]
		_type_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		_title_label.text = str(_data.get("name", "")).strip_edges()
		if _title_label.text.is_empty():
			_title_label.text = "Card %s" % str(_data.get("id", "?"))
		var powers: Array = _data.get("power_list", [])
		if powers.is_empty():
			_description_label.text = str(_data.get("description", ""))
			if _description_label.text.is_empty():
				_description_label.text = "A curious little relic."
			_description_label.visible = true
			_keyword_strip.visible = false
		else:
			_description_label.visible = false
			_keyword_strip.visible = true
			_keyword_strip.set_keywords(
				powers, _keyword_ink(), "", 20.0 if _compact else 24.0, MIN_FONT_SIZE, card_type
			)
		_footer_label.text = _footer_text(_data)
		_art.card_type = card_type
		_art.card_name = _title_label.text
		CardArtLibrary.show_art(_art_texture, str(_data.get("art_key", "")))
		var details_hint := "Right-click for keyword details"
		if not str(_data.get("lore", "")).strip_edges().is_empty():
			details_hint = "Right-click for lore and keyword details"
		if disabled or not _affordable:
			details_hint += " · Not playable now"
		tooltip_text = "%s · %s · %s\n%s" % [
			_title_label.text,
			UIFactory.faction_name(_data),
			str(_data.get("quality", "normal")).capitalize(),
			details_hint,
		]
	_apply_palette()
	_fit_title_label()
	_art.queue_redraw()
	queue_redraw()


## Grey a card the player has not discovered. Clicks and inspection stay on,
## and the ink stays dark so the name and rules remain readable.
func set_dimmed(value: bool) -> void:
	if dimmed == value:
		return
	dimmed = value
	if _face != null and _configured:
		_render_face()
	else:
		_apply_modulate()


func _keyword_ink() -> Color:
	if dimmed:
		return Color("#383d36")
	if disabled or not _affordable:
		return _accent.darkened(0.58)
	return _accent.darkened(0.52)


## Keep full opacity in every state. Disabled and undiscovered cards change
## paper, frame and ink colours instead of fading their text.
func _apply_modulate() -> void:
	modulate = Color.WHITE


func _apply_metrics() -> void:
	_compact = size.y > 1.0 and (size.y < 292.0 or size.x < 212.0)
	var margin_x := 8 if _compact else 11
	var margin_y := 6 if _compact else 9
	if _margin != null:
		_margin.add_theme_constant_override("margin_left", margin_x)
		_margin.add_theme_constant_override("margin_right", margin_x)
		_margin.add_theme_constant_override("margin_top", margin_y)
		_margin.add_theme_constant_override("margin_bottom", margin_y)
	if _content != null:
		_content.add_theme_constant_override("separation", 3 if _compact else 5)
	if _top != null:
		_top.add_theme_constant_override("separation", 5 if _compact else 7)
	var gem_px := 30.0 if _compact else 34.0
	if _gem != null:
		_gem.custom_minimum_size = Vector2(gem_px, gem_px)
	if _cost_label != null:
		_cost_label.add_theme_font_size_override("font_size", 16 if _compact else 18)
	if _art != null:
		_art.custom_minimum_size = Vector2(0, 34 if _compact else 56)
	if _type_label != null:
		_type_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _description_label != null:
		_description_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _footer_label != null:
		_footer_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _keyword_strip != null:
		_keyword_strip.add_theme_constant_override("separation", 3 if _compact else 4)


func _apply_palette() -> void:
	var empty := _card_uid.is_empty()
	var paper := Color("#ead9b5")
	var border := _accent
	var title_color := Color("#382b22")
	var desc_color := Color("#55493c")
	var type_color := _accent.darkened(0.52)
	var footer_color := _accent.darkened(0.52)
	var gem_fill := _accent.darkened(0.55)
	var gem_border := _accent.lightened(0.2)
	var cost_color := Color("#fff4d4")
	var frame_colors: Array = _dual_colors
	var gem_radius := 18
	var border_width := 4
	if empty:
		paper = Color("#d0c6af")
		border = Color("#806c4a")
		title_color = Color("#2e251e")
		desc_color = Color("#463b31")
		type_color = Color("#5a4530")
		footer_color = Color("#5a4530")
		gem_fill = Color("#3a4340")
		gem_border = Color("#806c4a")
		border_width = 2
	elif dimmed:
		paper = Color("#c4c3b7")
		border = Color("#6d756c")
		title_color = Color("#272b26")
		desc_color = Color("#3a3f38")
		type_color = Color("#3e443d")
		footer_color = Color("#3e443d")
		gem_fill = Color("#3d4843")
		gem_border = Color("#8b948a")
		cost_color = Color("#fff8e6")
		gem_radius = 16
		if frame_colors.size() >= 2:
			frame_colors = [border, border]
	elif disabled or not _affordable:
		paper = Color("#d0c3a4")
		border = _accent.darkened(0.16)
		title_color = Color("#2b221b")
		desc_color = Color("#42372d")
		type_color = _accent.darkened(0.58)
		footer_color = _accent.darkened(0.58)
		gem_fill = _accent.darkened(0.66)
		gem_border = _accent.darkened(0.18)
		gem_radius = 15
	_frame_colors = frame_colors
	var strong_selected := _selected and not empty and not dimmed
	var edge := border.lightened(0.14) if strong_selected else border
	if strong_selected and border_width > 2:
		border_width = 6
	_surface.add_theme_stylebox_override("panel", UIFactory.flat_style(paper, edge, 13, border_width, 0, 0))
	_gem.add_theme_stylebox_override(
		"panel", UIFactory.flat_style(gem_fill, gem_border, gem_radius, 2 if empty or dimmed else 3, 0, 0)
	)
	_title_label.add_theme_color_override("font_color", title_color)
	_description_label.add_theme_color_override("font_color", desc_color)
	_type_label.add_theme_color_override("font_color", type_color)
	_footer_label.add_theme_color_override("font_color", footer_color)
	_cost_label.add_theme_color_override("font_color", cost_color)
	if _art != null:
		_art.tint = Color("#7d867e") if dimmed else _accent
	if _dual_frame != null:
		_dual_frame.visible = (not empty) and _frame_colors.size() >= 2
		_dual_frame.queue_redraw()
	_apply_modulate()


func _make_face() -> void:
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_surface = Panel.new()
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_theme_stylebox_override("panel", UIFactory.flat_style(Color("#ead9b5"), Color("#806c4a"), 13, 2, 0, 0))
	_viewport.add_child(_surface)
	_dual_frame = Control.new()
	_dual_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(_dual_frame)
	_dual_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dual_frame.visible = false
	_dual_frame.draw.connect(_draw_dual_frame)
	_material = ShaderMaterial.new()
	_material.shader = TiltShader
	var display := TextureRect.new()
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.texture = _viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.material = _material
	add_child(display)
	_face = VBoxContainer.new()
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_theme_constant_override("separation", 5)
	_surface.add_child(_face)
	_margin = MarginContainer.new()
	_margin.add_theme_constant_override("margin_left", 11)
	_margin.add_theme_constant_override("margin_right", 11)
	_margin.add_theme_constant_override("margin_top", 9)
	_margin.add_theme_constant_override("margin_bottom", 9)
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_child(_margin)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 5)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(_content)
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", 7)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_top)
	_gem = PanelContainer.new()
	_gem.custom_minimum_size = Vector2(34, 34)
	_gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gem.add_theme_stylebox_override("panel", UIFactory.flat_style(Color("#285b60"), Color("#d3b16f"), 18, 2, 0, 0))
	_cost_label = UIFactory.label("0", 18, Color("#fff4d4"), true, HORIZONTAL_ALIGNMENT_CENTER, Control.MOUSE_FILTER_IGNORE)
	_cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gem.add_child(_cost_label)
	_top.add_child(_gem)
	_title_label = UIFactory.label("Creature", TITLE_FONT, Color("#382b22"), true, HORIZONTAL_ALIGNMENT_LEFT, Control.MOUSE_FILTER_IGNORE)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_top.add_child(_title_label)
	_art = CardIllustration.new()
	_art.custom_minimum_size = Vector2(0, 56)
	_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_art)
	_art_texture = CardArtLibrary.mount(_art)
	_type_label = UIFactory.label("MONSTER", MIN_FONT_SIZE, Color("#78583a"), true, HORIZONTAL_ALIGNMENT_CENTER, Control.MOUSE_FILTER_IGNORE)
	_type_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_type_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(_type_label)
	var rule := ColorRect.new()
	rule.color = Color("#96774d", 0.54)
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(rule)
	_description_label = UIFactory.label("", MIN_FONT_SIZE, Color("#55493c"), false, HORIZONTAL_ALIGNMENT_CENTER, Control.MOUSE_FILTER_IGNORE)
	_description_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_description_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_description_label)
	_keyword_strip = KeywordStrip.new()
	_keyword_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_keyword_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keyword_strip.visible = false
	_content.add_child(_keyword_strip)
	_footer_label = UIFactory.label("", MIN_FONT_SIZE, Color("#78583a"), true, HORIZONTAL_ALIGNMENT_CENTER, Control.MOUSE_FILTER_IGNORE)
	_content.add_child(_footer_label)


func _draw() -> void:
	if size.x <= 1 or size.y <= 1:
		return
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0.02, 0.025, 0.02, 0.55)
	shadow.set_corner_radius_all(14)
	shadow.shadow_size = 12
	shadow.shadow_offset = Vector2(3, 7)
	draw_style_box(shadow, Rect2(Vector2(2, 3), size - Vector2(4, 6)))


func _draw_dual_frame() -> void:
	UIFactory.draw_dual_frame(
		_dual_frame, _dual_frame.size, _frame_colors, 13.0,
		6.0 if _selected else 4.0, 0.14 if _selected else 0.0
	)


## Let a campaign card tile take keyboard focus and show a bright focus ring.
## Battle hand cards stay mouse-only so Space keeps its end-turn meaning.
func enable_keyboard_focus(focus_key: String = "") -> void:
	_keyboard_focusable = true
	focus_mode = Control.FOCUS_ALL
	if not focus_key.is_empty():
		set_meta("focus_key", focus_key)
	_update_focus_ring()


func _make_focus_ring() -> void:
	_focus_ring = Panel.new()
	_focus_ring.name = "FocusRing"
	_focus_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_focus_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_ring.add_theme_stylebox_override("panel", UIFactory.focus_style(15, 3, Color("#ffe9b8")))
	_focus_ring.visible = false
	add_child(_focus_ring)
	_update_focus_ring()


func _on_focus_changed() -> void:
	_update_focus_ring()


func _update_focus_ring() -> void:
	if _focus_ring != null:
		_focus_ring.visible = _keyboard_focusable and has_focus() and not disabled


func build_drag_payload() -> Dictionary:
	if disabled or _hand_index < 0 or _card_uid.is_empty():
		return {}
	return {"kind": "battle_card", "hand_index": _hand_index, "card_uid": _card_uid}


func _get_drag_data(at_position: Vector2) -> Variant:
	var payload := build_drag_payload()
	if payload.is_empty():
		return null
	card_drag_started.emit(_hand_index)
	set_drag_preview(_make_drag_preview(at_position))
	return payload


## Shrink long names down to the 16px minimum, then wrap inside the title
## column so every card keeps its full readable name.
func _fit_title_label() -> void:
	if _title_label == null or size.x < 2.0:
		return
	var margin_x := 8.0 if _compact else 11.0
	var gem_px := 30.0 if _compact else 34.0
	var top_sep := 5.0 if _compact else 7.0
	var available := maxf(40.0, size.x - margin_x * 2.0 - gem_px - top_sep)
	var title_font: Font = _title_label.get_theme_font("font")
	var font_size := TITLE_COMPACT_FONT if _compact else TITLE_FONT
	var text_value := _title_label.text
	if title_font != null:
		while font_size > MIN_FONT_SIZE and title_font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
			font_size -= 1
	_title_label.add_theme_font_size_override("font_size", font_size)
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.clip_text = false
	_title_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING


func _make_drag_preview(at_position: Vector2) -> Control:
	# Godot positions the preview root at the pointer. Keep the original
	# rendered face at its full size and preserve the point where it was grabbed.
	var preview := Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.size = size
	var face := TextureRect.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_SCALE
	face.texture = _viewport.get_texture()
	face.material = _material.duplicate() as ShaderMaterial
	face.size = size
	face.scale = scale
	face.rotation = rotation
	var grab := at_position.clamp(Vector2.ZERO, size)
	face.position = -(grab * face.scale).rotated(face.rotation)
	preview.add_child(face)
	return preview


func _on_pressed() -> void:
	card_selected.emit(_hand_index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if not _card_uid.is_empty():
			inspect_requested.emit(_data)
			accept_event()


func _footer_text(card: Dictionary) -> String:
	if card.has("hp"):
		return "♥  %d" % int(card.hp)
	return ""
