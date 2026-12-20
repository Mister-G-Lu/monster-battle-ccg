extends RefCounted

## Full-screen startup error shown when content fails to load or validate.

const Layout = preload("res://scripts/ui/battle/battle_layout.gd")
const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")


static func show_error(message: String) -> Control:
	var root := Control.new()
	root.name = "ErrorScreen"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Layout.C_BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(background)
	var label := UIFactory.label(
		"Could not start battle\n\n%s" % message,
		18, Layout.C_RED, true, HORIZONTAL_ALIGNMENT_CENTER
	)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.custom_minimum_size = Vector2(680, 200)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(label)
	return root
