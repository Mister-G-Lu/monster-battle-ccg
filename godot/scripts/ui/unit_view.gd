extends PanelContainer

## Overlay node for one deployed unit. Lives on the presenter's board layer
## above the slot frames so it can tween freely (deploys, lane shifts,
## attack lunges) without disturbing the layout.

const UIFactory = preload("res://scripts/ui/ui_factory.gd")

const TEXT := Color("#edf3ff")
const MUTED := Color("#9aabc6")
const HP_OK := Color("#64daa2")
const HP_LOW := Color("#ff7a83")
const ARMOR_BLUE := Color("#6fb7ff")

var uid := ""
var side := "player"
var pos := 0
var hp := 0
var max_hp := 1
var armor := 0
var card: Dictionary = {}
var item: Dictionary = {}
var statuses: Dictionary = {}

var _name_label: Label
var _stats_label: Label
var _powers_label: Label
var _status_label: Label


func configure(
	new_card: Dictionary, new_side: String, new_pos: int, new_hp: int, new_armor: int
) -> void:
	card = new_card
	uid = str(new_card.get("uid", ""))
	side = new_side
	pos = new_pos
	hp = new_hp
	max_hp = maxi(1, int(new_card.get("hp", 1)))
	armor = new_armor
	item = {}
	statuses = {}
	custom_minimum_size = Vector2(0, 118)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := Color(str(new_card.get("tint", "#75839a")))
	add_theme_stylebox_override(
		"panel", UIFactory.flat_style(Color("#101828"), tint, 10, 2, 8, 5)
	)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 2)
	_name_label = UIFactory.label(
		str(new_card.get("name", "Unit")), 14, TEXT, true, HORIZONTAL_ALIGNMENT_CENTER
	)
	_stats_label = UIFactory.label("", 13, TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_powers_label = UIFactory.label("", 10, tint, false, HORIZONTAL_ALIGNMENT_CENTER)
	_status_label = UIFactory.label("", 10, MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
	stack.add_child(_name_label)
	stack.add_child(_stats_label)
	stack.add_child(_powers_label)
	stack.add_child(_status_label)
	add_child(stack)
	_refresh_labels()


## Equip an item: merged power line + armor from the item's durability.
func attach_item(item_card: Dictionary) -> void:
	item = item_card
	_refresh_labels()


func detach_item() -> void:
	item = {}
	_refresh_labels()


func set_hp(value: int) -> void:
	hp = maxi(0, value)
	_refresh_labels()


func set_armor(value: int) -> void:
	armor = maxi(0, value)
	_refresh_labels()


func set_statuses(new_statuses: Dictionary) -> void:
	statuses = new_statuses.duplicate()
	_refresh_labels()


func _refresh_labels() -> void:
	var hp_color := HP_OK if hp > maxi(1, int(max_hp * 0.34)) else HP_LOW
	var line := "HP %d / %d" % [hp, max_hp]
	if armor > 0:
		line += "   ·   ARMOR %d" % armor
	_stats_label.text = line
	_stats_label.add_theme_color_override("font_color", hp_color)
	_powers_label.text = _merged_power_summary()
	var status_parts: Array[String] = []
	for name in statuses:
		status_parts.append(str(name).to_upper())
	_status_label.text = "  ".join(status_parts)


func _merged_power_summary() -> String:
	var sources: Array = [card]
	if not item.is_empty():
		sources.append(item)
	var parts: Array[String] = []
	for source in sources:
		for power in source.get("power_list", []):
			if power is not Dictionary:
				continue
			var pname := str(power.get("name", ""))
			var value := int(power.get("value", 0))
			if pname.is_empty():
				continue
			var label := pname.replace("_", " ").to_upper()
			parts.append("%s %d" % [label, value] if value > 0 else label)
			if parts.size() >= 5:
				break
	if parts.is_empty():
		return "NO POWERS"
	return " · ".join(parts)
