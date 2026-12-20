extends RefCounted

## Reusable battle feedback: screen shake, particles, flashes, floating
## numbers, action cues, projectiles and the turn banner. The presenter owns
## one instance and calls it directly; speed is an explicit scale so the host
## only has to provide a tree for tweens.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")

const FX_BLUE := Color("#76bbff")
const FX_RED := Color("#ff7a83")
const FX_GOLD := Color("#f1c66d")
const FX_GREEN := Color("#64daa2")
const FX_PURPLE := Color("#c79bff")

var host = null
var board_layer: Control = null
var banner_host: Control = null
var speed := 1.0
var _banner_tween: Tween = null
var _shake_tween: Tween = null


func reset() -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_banner_tween = null
	_shake_tween = null
	if banner_host != null:
		var panel = banner_host.get_node_or_null("Panel")
		if panel != null:
			panel.visible = false
	if board_layer != null:
		board_layer.position = Vector2.ZERO


func _dur(base: float) -> float:
	return base * speed


func _tween() -> Tween:
	return host.create_tween()


## Small rotational wobble on a unit that just took a hit.
func nudge(unit: Control) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var original: float = unit.rotation
	var tw := _tween()
	tw.tween_property(unit, "rotation", original + 0.06, _dur(0.03))
	tw.tween_property(unit, "rotation", original - 0.035, _dur(0.05))
	tw.tween_property(unit, "rotation", original, _dur(0.06))


## Brief screen shake on heavy hits and kills. Only the board layer moves, so
## the hand and lane pads stay steady.
func shake(amount: float) -> void:
	if board_layer == null or host == null:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = _tween()
	_shake_tween.tween_property(board_layer, "position", Vector2(amount * 0.6, -amount * 0.35), _dur(0.03))
	_shake_tween.tween_property(board_layer, "position", Vector2(-amount * 0.5, amount * 0.3), _dur(0.04))
	_shake_tween.tween_property(board_layer, "position", Vector2(amount * 0.25, 0), _dur(0.04))
	_shake_tween.tween_property(board_layer, "position", Vector2.ZERO, _dur(0.05))


## Small outward particle burst for deploys, spells and kills.
func burst(at: Vector2, color: Color, count: int = 7, spread: float = 54.0) -> void:
	if board_layer == null or host == null:
		return
	for _i in range(count):
		var shard := ColorRect.new()
		shard.color = color
		shard.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shard.size = Vector2(randf_range(4.0, 7.0), randf_range(4.0, 7.0))
		shard.position = at - shard.size * 0.5
		shard.rotation = randf() * TAU
		board_layer.add_child(shard)
		var angle := randf() * TAU
		var distance := spread * randf_range(0.45, 1.0)
		var tw := _tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "position", shard.position + Vector2(cos(angle), sin(angle)) * distance - Vector2(0, 12), _dur(0.30)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "modulate:a", 0.0, _dur(0.30)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(shard, "rotation", shard.rotation + randf_range(-3.0, 3.0), _dur(0.30))
		tw.tween_property(shard, "scale", Vector2(0.3, 0.3), _dur(0.30))
		tw.chain().tween_callback(shard.queue_free)


func pulse(unit: Control, color: Color, base: float) -> void:
	if unit == null or host == null:
		return
	var original := unit.modulate
	var flash := original.lerp(color, 0.55)
	var tw := _tween()
	tw.tween_property(unit, "modulate", flash, _dur(base * 0.4))
	tw.tween_property(unit, "modulate", original, _dur(base * 0.6))
	await tw.finished


func flash(unit: Control, color: Color, base: float) -> void:
	if unit == null or host == null:
		return
	var original := unit.modulate
	unit.modulate = original.lerp(color, 0.5)
	var tw := _tween()
	tw.tween_property(unit, "modulate", original, _dur(base))


func action_cue(at: Vector2, power: String, value: int) -> void:
	if board_layer == null or host == null:
		return
	var label := UIFactory.label("%s  %d" % [power.replace("_", " ").to_upper(), value], 18, FX_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_color_override("font_outline_color", Color("#17201e"))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_layer.add_child(label)
	label.size = Vector2(180, 28)
	label.position = at - Vector2(90, 80)
	var tw := _tween()
	tw.tween_interval(_dur(0.3))
	tw.tween_property(label, "modulate:a", 0.0, _dur(0.2))
	tw.tween_callback(label.queue_free)


## Spawn a floating combat number (fire and forget — overlaps the action).
func spawn_number(at: Vector2, text_value: String, color: Color, big: bool = false) -> void:
	if board_layer == null or host == null:
		return
	var jittered := at + Vector2(randf_range(-14.0, 14.0), randf_range(-6.0, 2.0))
	var label := UIFactory.label(text_value, 30 if big else 22, color, true, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_color_override("font_outline_color", Color("#17201e"))
	label.add_theme_constant_override("outline_size", 5 if big else 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_layer.add_child(label)
	label.size = Vector2(150, 32)
	label.position = jittered - Vector2(75, 16)
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(0.55, 0.55)
	var tw := _tween()
	tw.tween_property(label, "scale", Vector2.ONE, _dur(0.07)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "position", label.position + Vector2(0, -34), _dur(0.50)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, _dur(0.15))
	tw.tween_callback(label.queue_free)


func make_ghost(card: Dictionary, at: Vector2) -> Control:
	var ghost := PanelContainer.new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.add_theme_stylebox_override(
		"panel",
		UIFactory.flat_style(Color("#101828"), Color(str(card.get("tint", "#76bbff"))), 10, 2, 6, 4)
	)
	var label := UIFactory.label(str(card.get("name", "Card")), 12, Color("#edf3ff"), true, HORIZONTAL_ALIGNMENT_CENTER)
	ghost.add_child(label)
	if board_layer != null:
		board_layer.add_child(ghost)
	ghost.size = Vector2(140, 40)
	ghost.position = at - ghost.size * 0.5
	return ghost


func projectile(attacker, target, color: Color) -> void:
	if attacker == null or target == null or board_layer == null or host == null:
		return
	var start: Vector2 = attacker.get_global_rect().get_center()
	var end: Vector2 = target.get_global_rect().get_center()
	flash(attacker, color, 0.08)
	var dot := ColorRect.new()
	dot.color = color
	dot.size = Vector2(16, 16)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_layer.add_child(dot)
	var from_local := board_layer.get_global_transform().affine_inverse() * start
	var to_local := board_layer.get_global_transform().affine_inverse() * end
	dot.position = from_local - dot.size * 0.5
	var tw := _tween()
	tw.tween_property(dot, "position", to_local - dot.size * 0.5, _dur(0.14)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(dot.queue_free)
	await tw.finished


func show_banner(text_value: String, color: Color, hold: float = 0.28, blocking: bool = true) -> void:
	if banner_host == null or host == null:
		return
	var panel: PanelContainer = banner_host.get_node_or_null("Panel")
	var label: Label = panel.get_node_or_null("Label") if panel != null else null
	if panel == null or label == null:
		return
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	label.text = text_value
	label.add_theme_color_override("font_color", color)
	panel.add_theme_stylebox_override("panel", UIFactory.flat_style(Color(0.05, 0.07, 0.13, 0.92), color, 14, 2, 26, 10))
	panel.pivot_offset = panel.size * 0.5
	panel.visible = true
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.92, 0.92)
	var tw := _tween()
	tw.tween_property(panel, "modulate:a", 1.0, _dur(0.08))
	tw.parallel().tween_property(panel, "scale", Vector2.ONE, _dur(0.10)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(_dur(hold))
	tw.tween_property(panel, "modulate:a", 0.0, _dur(0.09))
	tw.tween_callback(func(): panel.visible = false)
	_banner_tween = tw
	if blocking:
		await tw.finished


## Build the floating banner host used by the battle scene.
static func build_banner() -> Control:
	var host_control := Control.new()
	host_control.name = "BannerHost"
	host_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.108
	panel.anchor_bottom = 0.108
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_END
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_top = 0
	panel.offset_bottom = 0
	var label := UIFactory.label("", 30, Color("#d8aa5c"), true, HORIZONTAL_ALIGNMENT_CENTER)
	label.name = "Label"
	label.custom_minimum_size = Vector2(320, 60)
	panel.add_child(label)
	host_control.add_child(panel)
	return host_control
