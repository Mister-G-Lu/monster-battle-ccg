extends RefCounted

## Shared presentation primitives. Keep one place for common label and panel
## styling; individual widgets remain free to compose their own layout.

const THEME_TEXT := Color("#f1ecd9")
const THEME_GOLD := Color("#e5bd75")
const THEME_PANEL := Color("#172323")
const THEME_PANEL_ALT := Color("#253833")
const THEME_BORDER := Color("#718475")

static var _dark_theme: Theme = null


static func label(
	text_value: String,
	font_size: int,
	color: Color,
	bold := false,
	alignment: int = HORIZONTAL_ALIGNMENT_LEFT,
	mouse_filter: int = Control.MOUSE_FILTER_IGNORE
) -> Label:
	var result := Label.new()
	result.text = text_value
	result.horizontal_alignment = alignment
	result.mouse_filter = mouse_filter
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	if bold:
		result.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.28))
		result.add_theme_constant_override("shadow_offset_x", 0)
		result.add_theme_constant_override("shadow_offset_y", 1)
	return result


static func flat_style(
	background: Color,
	border: Color,
	radius: int = 12,
	border_width: int = 1,
	padding_x: int = 10,
	padding_y: int = 8
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding_x
	style.content_margin_right = padding_x
	style.content_margin_top = padding_y
	style.content_margin_bottom = padding_y
	return style


## Gold focus ring drawn just outside a button's face while keyboard-focused,
## so it stays visible even when the normal border is already gold.
static func focus_style(radius: int = 8, border_width: int = 2, accent: Color = THEME_GOLD) -> StyleBoxFlat:
	var style := flat_style(Color(0, 0, 0, 0), accent.lightened(0.12), radius, border_width, 0, 0)
	style.draw_center = false
	style.expand_margin_left = 2
	style.expand_margin_right = 2
	style.expand_margin_top = 2
	style.expand_margin_bottom = 2
	style.set_corner_radius_all(radius + 2)
	return style


## Keyboard actions shared by menu screens and the battle result overlay.
enum NavCommand { NONE, PREVIOUS, NEXT, ACCEPT }


## Translate Tab, arrow and Enter keys into a navigation command.
static func nav_command(event: InputEvent) -> int:
	if not (event is InputEventKey):
		return NavCommand.NONE
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return NavCommand.NONE
	match key.keycode:
		KEY_TAB:
			return NavCommand.PREVIOUS if key.shift_pressed else NavCommand.NEXT
		KEY_DOWN, KEY_RIGHT:
			return NavCommand.NEXT
		KEY_UP, KEY_LEFT:
			return NavCommand.PREVIOUS
		KEY_ENTER, KEY_KP_ENTER:
			return NavCommand.ACCEPT
	return NavCommand.NONE


## Move keyboard focus to the next enabled button in a screen's action list.
static func cycle_focus(host: Control, buttons: Array, delta: int) -> bool:
	if host == null or buttons.is_empty():
		return false
	var current := host.get_viewport().gui_get_focus_owner()
	var index := buttons.find(current)
	var next := 0 if delta >= 0 else buttons.size() - 1
	if index >= 0:
		next = posmod(index + delta, buttons.size())
	var target := buttons[next] as BaseButton
	if target == null:
		return false
	target.grab_focus()
	return true


## Show a popup centered at a fixed size. Godot 4.7 shrinks popups to their
## content when popup_centered(size) runs, so apply the size after showing.
static func popup_centered_sized(popup: Window, popup_size: Vector2i) -> void:
	var parent := popup.get_parent()
	var anchor: Viewport = parent.get_viewport() if parent != null else null
	var requested := popup_size
	if anchor != null:
		# Keep popups inside the logical viewport when UI scale grows.
		var area := anchor.get_visible_rect().size
		requested = Vector2i(
			mini(popup_size.x, maxi(320, int(area.x) - 32)),
			mini(popup_size.y, maxi(240, int(area.y) - 32))
		)
	popup.popup_centered(requested)
	popup.size = requested
	if anchor == null:
		return
	# Wrapping dialogs may clamp to their content minimum; recenter it now.
	var area := anchor.get_visible_rect().size
	popup.position = Vector2i((area - Vector2(popup.size)) * 0.5)


## Centered Close button shared by card and equipment popups.
static func popup_close_button(on_pressed: Callable) -> Button:
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_ALL
	close.add_theme_stylebox_override("focus", focus_style(8, 2))
	close.custom_minimum_size = Vector2(140, 42)
	close.add_theme_font_size_override("font_size", 16)
	close.pressed.connect(on_pressed)
	return close


## Dark forest-styled theme for stock popups (dialogs, menus, tooltips) so
## they match the hand-built battle and menu surfaces instead of OS defaults.
static func dark_theme() -> Theme:
	if _dark_theme != null:
		return _dark_theme
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", THEME_TEXT)
	theme.set_stylebox("normal", "Button", flat_style(THEME_PANEL_ALT, THEME_BORDER, 8, 2, 14, 6))
	theme.set_stylebox("hover", "Button", flat_style(Color("#395047"), THEME_GOLD, 8, 2, 14, 6))
	theme.set_stylebox("pressed", "Button", flat_style(Color("#1b2c27"), THEME_GOLD, 8, 2, 14, 6))
	theme.set_stylebox("disabled", "Button", flat_style(Color("#24332e"), Color("#617367"), 8, 2, 14, 6))
	theme.set_stylebox("focus", "Button", focus_style(8, 2))
	theme.set_color("font_color", "Button", THEME_TEXT)
	theme.set_color("font_hover_color", "Button", Color("#fff3d6"))
	theme.set_color("font_pressed_color", "Button", THEME_TEXT)
	theme.set_color("font_focus_color", "Button", THEME_TEXT)
	theme.set_color("font_disabled_color", "Button", Color("#d3dacb"))
	theme.set_stylebox("panel", "AcceptDialog", flat_style(Color("#162422"), THEME_GOLD, 12, 2, 22, 18))
	theme.set_stylebox("panel", "PopupPanel", flat_style(Color("#162422"), THEME_BORDER, 12, 2, 12, 12))
	theme.set_stylebox("panel", "PanelContainer", flat_style(THEME_PANEL, THEME_BORDER, 10, 1, 10, 8))
	theme.set_stylebox("panel", "PopupMenu", flat_style(Color("#162422"), THEME_BORDER, 8, 1, 8, 8))
	theme.set_stylebox("hover", "PopupMenu", flat_style(Color("#395047"), THEME_GOLD, 6, 1, 6, 4))
	theme.set_color("font_color", "PopupMenu", THEME_TEXT)
	theme.set_color("font_hover_color", "PopupMenu", Color("#fff3d6"))
	theme.set_stylebox("panel", "TooltipPanel", flat_style(Color("#101b19"), THEME_BORDER, 6, 1, 8, 5))
	theme.set_color("font_color", "TooltipLabel", THEME_TEXT)
	theme.set_color("font_color", "CheckButton", THEME_TEXT)
	theme.set_color("font_hover_color", "CheckButton", Color("#fff3d6"))
	theme.set_color("font_pressed_color", "CheckButton", THEME_TEXT)
	theme.set_color("font_hover_pressed_color", "CheckButton", Color("#fff3d6"))
	theme.set_color("font_focus_color", "CheckButton", THEME_TEXT)
	theme.set_stylebox("focus", "CheckButton", StyleBoxEmpty.new())
	_dark_theme = theme
	return theme


## Label with the subtle drop shadow used on battle and result screens.
static func quiet_label(
	text_value: String,
	font_size: int,
	color: Color,
	bold := false,
	alignment: int = HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var result := label(text_value, font_size, color, bold, alignment)
	result.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.03, 0.88))
	result.add_theme_constant_override("shadow_offset_x", 1)
	result.add_theme_constant_override("shadow_offset_y", 2)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Flat action button used by battle controls, menus and result overlays.
static func action_button(
	text_value: String,
	background: Color,
	border: Color = Color("#46574d"),
	accent: Color = Color("#81c7bd"),
	text_color: Color = Color("#f1ecd9")
) -> Button:
	var button := Button.new()
	button.text = text_value
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_focus_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_color_override("font_hover_pressed_color", text_color)
	button.add_theme_color_override("font_disabled_color", Color("#d5dccd"))
	button.add_theme_stylebox_override("normal", flat_style(background, border, 10, 1))
	button.add_theme_stylebox_override("hover", flat_style(background.lightened(0.12), accent, 10, 1))
	button.add_theme_stylebox_override("pressed", flat_style(background.darkened(0.1), accent, 10, 1))
	button.add_theme_stylebox_override("focus", focus_style(10, 2, accent))
	button.add_theme_stylebox_override(
		"disabled", flat_style(Color("#263431"), Color("#607267"), 10, 1)
	)
	return button


## Faction presentation shared by hand cards, unit panels and equipment.
## The data's kind_list and tint carry the faction colour (war red, nature
## green, balance purple, chaos gold, fortune blue, neutral silver).
const FACTION_COLORS := {
	"war": Color("#e06c60"),
	"nature": Color("#58c78a"),
	"balance": Color("#b48ae0"),
	"chaos": Color("#e0a458"),
	"fortune": Color("#5aa7e8"),
	"white": Color("#f2eee2"),
	"all": Color("#9aa7bd"),
}
const FACTION_NAMES := {
	"war": "War",
	"nature": "Nature",
	"balance": "Balance",
	"chaos": "Chaos",
	"fortune": "Fortune",
	"white": "White",
	"all": "Neutral",
}


static func faction_id(card: Dictionary) -> String:
	return str(faction_ids(card)[0])


static func faction_name(card: Dictionary) -> String:
	var ids := faction_ids(card)
	if ids.size() <= 1:
		return str(FACTION_NAMES.get(str(ids[0]), "Neutral"))
	var names: PackedStringArray = []
	for fid in ids:
		names.append(str(FACTION_NAMES.get(str(fid), "Neutral")))
	return " / ".join(names)


## Every named faction on the card, in kind_list order. Dual-faction cards
## return both parents; neutral gear returns ["all"].
static func faction_ids(card: Dictionary) -> Array:
	var out: Array = []
	var kinds = card.get("kind_list", [])
	if kinds is Array:
		for raw in kinds:
			var fid := str(raw)
			if FACTION_NAMES.has(fid) and not (fid in out):
				out.append(fid)
	if out.is_empty():
		out.append("all")
	return out


static func faction_color(card: Dictionary) -> Color:
	var raw := str(card.get("tint", ""))
	if not raw.is_empty():
		return Color(raw)
	return Color(FACTION_COLORS.get(faction_id(card), Color("#9aa7bd")))


## One colour per named faction. Single-faction cards keep their tint override;
## dual cards use both faction table colours so each half of the frame reads.
static func faction_colors(card: Dictionary) -> Array:
	var ids := faction_ids(card)
	if ids.size() <= 1:
		return [faction_color(card)]
	var colors: Array = []
	for fid in ids:
		colors.append(Color(FACTION_COLORS.get(str(fid), Color("#9aa7bd"))))
	return colors


## Draw a rounded frame split down the middle: first colour on the left half,
## second colour on the right half. Shared by card faces and unit panels.
static func draw_dual_frame(canvas: CanvasItem, frame_size: Vector2, colors: Array, radius: float, width: float, lift := 0.0) -> void:
	if canvas == null or colors.size() < 2 or frame_size.x <= width * 2.0 or frame_size.y <= width * 2.0:
		return
	var first: Color = colors[0]
	var second: Color = colors[1]
	if lift > 0.0:
		first = first.lightened(lift)
		second = second.lightened(lift)
	var inset := width * 0.5
	var left := inset
	var top := inset
	var right := frame_size.x - inset
	var bottom := frame_size.y - inset
	var r := maxf(0.0, radius - inset)
	var mid := frame_size.x * 0.5
	var x_left := left + r
	var x_right := right - r
	var y_top := top + r
	var y_bottom := bottom - r
	canvas.draw_arc(Vector2(x_left, y_top), r, PI, PI * 1.5, 10, first, width, true)
	canvas.draw_arc(Vector2(x_left, y_bottom), r, PI * 0.5, PI, 10, first, width, true)
	canvas.draw_line(Vector2(left, y_top), Vector2(left, y_bottom), first, width, true)
	canvas.draw_line(Vector2(x_left, top), Vector2(mid, top), first, width, true)
	canvas.draw_line(Vector2(x_left, bottom), Vector2(mid, bottom), first, width, true)
	canvas.draw_arc(Vector2(x_right, y_top), r, PI * 1.5, TAU, 10, second, width, true)
	canvas.draw_arc(Vector2(x_right, y_bottom), r, 0.0, PI * 0.5, 10, second, width, true)
	canvas.draw_line(Vector2(right, y_top), Vector2(right, y_bottom), second, width, true)
	canvas.draw_line(Vector2(mid, top), Vector2(x_right, top), second, width, true)
	canvas.draw_line(Vector2(mid, bottom), Vector2(x_right, bottom), second, width, true)


## Display name for a card type shared by card faces and the detail popup.
static func card_type_name(card_type: String) -> String:
	match card_type:
		"monster": return "Creature"
		"equip": return "Weapon"
		"armor": return "Armor"
		"consume": return "Spell"
	return card_type.capitalize()
