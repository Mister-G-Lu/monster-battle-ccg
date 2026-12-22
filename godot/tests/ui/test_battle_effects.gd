extends GutTest

## Battle feedback helpers: screen shake, particles, floating text, ghosts,
## projectiles and the turn banner run standalone with a tiny test host.

const BattleEffects = preload("res://scripts/ui/battle/battle_effects.gd")
const Layout = preload("res://scripts/ui/battle/battle_layout.gd")


class FastHost extends Control:
	pass


func test_effects_guard_missing_bindings() -> void:
	var effects = BattleEffects.new()
	effects.nudge(null)
	effects.shake(5.0)
	effects.burst(Vector2.ZERO, Color.WHITE, 2)
	await effects.pulse(null, Color.WHITE, 0.1)
	effects.flash(null, Color.WHITE, 0.1)
	effects.action_cue(Vector2.ZERO, "melee", 1)
	effects.spawn_number(Vector2.ZERO, "-1", Color.RED)
	await effects.projectile(null, null, Color.YELLOW)
	await effects.show_banner("TEXT", Color.WHITE)
	effects.reset()
	var ghost := effects.make_ghost({"name": "Drift"}, Vector2(10, 20))
	assert_not_null(ghost)
	ghost.free()
	# A banner host without the expected Panel/Label is ignored safely.
	effects.host = FastHost.new()
	effects.banner_host = Control.new()
	await effects.show_banner("TEXT", Color.WHITE)
	effects.host.free()
	effects.banner_host.free()


func test_effects_animate_board_and_banner() -> void:
	var host := FastHost.new()
	host.size = Vector2(1600, 900)
	add_child(host)
	var board := Control.new()
	board.size = Vector2(1600, 900)
	host.add_child(board)
	var banner := BattleEffects.build_banner()
	host.add_child(banner)
	var panel: PanelContainer = banner.get_node("Panel")
	var label: Label = panel.get_node("Label")
	assert_false(panel.visible)
	var effects = BattleEffects.new()
	effects.host = host
	effects.speed = 0.01
	effects.board_layer = board
	effects.banner_host = banner
	assert_almost_eq(effects._dur(0.2), 0.002, 0.0001)
	var unit := Panel.new()
	unit.size = Vector2(100, 100)
	host.add_child(unit)
	var target := Panel.new()
	target.position = Vector2(300, 120)
	target.size = Vector2(100, 100)
	host.add_child(target)
	effects.nudge(unit)
	effects.shake(5.0)
	effects.shake(7.0)
	effects.burst(Vector2(60, 60), Layout.C_GOLD, 3, 30.0)
	effects.flash(unit, Layout.C_RED, 0.12)
	await effects.pulse(unit, Layout.C_GREEN, 0.10)
	effects.action_cue(Vector2(100, 100), "damage_all", 3)
	effects.spawn_number(Vector2(100, 100), "-4", Layout.C_RED, true)
	var ghost := effects.make_ghost({"name": "Ghost", "tint": "#76bbff"}, Vector2(80, 80))
	assert_almost_eq(ghost.position.x + ghost.size.x * 0.5, 80.0, 0.1, "ghost stays centered on its board point")
	assert_lte(ghost.position.y, 60.0)
	await effects.projectile(unit, target, Color("#ffd27a"))
	await effects.show_banner("YOUR TURN", Layout.C_BLUE, 0.01, true)
	assert_eq(label.text, "YOUR TURN")
	assert_false(panel.visible, "blocking banner hides after its fade")
	assert_eq(label.get_theme_color("font_color"), Layout.C_BLUE)
	effects.show_banner("ENEMY TURN", Layout.C_RED, 2.0, false)
	assert_true(panel.visible, "non-blocking banner is visible while held")
	effects.reset()
	assert_false(panel.visible)
	assert_eq(board.position, Vector2.ZERO)
	await get_tree().create_timer(0.08).timeout
	# Fire-and-forget labels and shards clean themselves up.
	assert_eq(board.get_child_count(), 1, "only the permanent ghost remains")
	remove_child(host)
	host.free()
