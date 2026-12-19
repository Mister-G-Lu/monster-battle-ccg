extends GutTest

const Session = preload("res://scripts/core/campaign_session.gd")
const Fixture = preload("res://tests/support.gd")
const PlaybackSettings = preload("res://scripts/ui/playback_settings.gd")


func _session_with_campaign() -> Session:
	var session := Session.new()
	var loaded := Fixture.load_fixture()
	session.cards = loaded.cards
	var campaign: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))
	session.campaign = campaign
	return session


func test_early_encounters_respect_their_limits() -> void:
	var session := _session_with_campaign()
	var campaign: Dictionary = session.campaign
	var nodes: Array = campaign.regions[0].nodes
	for index in range(3):
		var node: Dictionary = nodes[index]
		var pool: Dictionary = node.pool
		for seed_value in range(5):
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var deck := session._enemy_deck(node, rng)
			assert_eq(deck.monsters.size(), int(pool.size))
			assert_eq(deck.items.size(), int(pool.itemCount))
			for id in deck.monsters:
				var card: Dictionary = session.cards[id]
				assert_lte(int(card.level), int(pool.lvMax))
				assert_lte(int(card.cost), int(pool.maxCost))
			for id in deck.items:
				var card: Dictionary = session.cards[id]
				assert_lte(int(card.level), int(pool.itemMaxLevel))
				assert_lte(int(card.cost), int(pool.itemMaxCost))
	session.run = {"node": 0, "seed": 42, "deck": {"monsters": [], "items": []}}
	session.campaign = campaign
	assert_eq(int(session.encounter({}).enemy_opening_deploy_limit), 1)
	session.free()


func test_boss_power_and_one_shot_flags_reset_after_retry() -> void:
	var session := _session_with_campaign()
	session.save_path = "user://test_campaign_retry_power.json"
	session.run = {
		"node": session.nodes().size() - 1, "seed": 42, "phase": "route",
		"deck": {"monsters": [], "items": []},
	}
	var first: Dictionary = session.encounter({})
	assert_eq(str(first.get("enemy_power", {}).get("id", "")), "toll")
	var first_power: Dictionary = first.enemy_power
	first_power["eclipse_used"] = true
	first_power["start_total"] = 99
	assert_false(session.current_node().power.has("eclipse_used"), "encounter returns a copy of authored power data")
	session.finish_battle(false)
	assert_eq(str(session.run.phase), "failed")
	session.retry_current()
	assert_eq(str(session.run.phase), "route")
	assert_eq(int(session.run.node), session.nodes().size() - 1)
	var second: Dictionary = session.encounter({})
	assert_eq(str(second.get("enemy_power", {}).get("id", "")), "toll")
	assert_false(second.enemy_power.has("eclipse_used"), "retry starts with clean one-shot flags")
	assert_false(second.enemy_power.has("start_total"), "engine setup seeds the baseline, not the session")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	session.free()


func test_playback_settings_include_slow_and_fast_rates() -> void:
	assert_true(0.5 in PlaybackSettings.RATES)
	assert_true(1.0 in PlaybackSettings.RATES)
	assert_true(2.5 in PlaybackSettings.RATES)
	var dialog := PlaybackSettings.new()
	add_child(dialog)
	dialog.free()


func test_playback_settings_open_dialog_connects_rate_callback() -> void:
	var host := Node.new()
	add_child(host)
	var seen: Array = []
	var dialog = PlaybackSettings.open_dialog(host, func(rate: float): seen.append(rate))
	assert_true(dialog is AcceptDialog)
	assert_eq(host.get_child_count(), 1)
	dialog.emit_signal("rate_changed", 0.5)
	assert_eq(seen.size(), 1)
	assert_almost_eq(float(seen[0]), 0.5, 0.0001)
	remove_child(host)
	host.free()

func test_every_declared_campaign_power_is_supported() -> void:
	var session := _session_with_campaign()
	var campaign: Dictionary = session.campaign
	var saw_toll := false
	var node_index := 0
	for region in campaign.regions:
		for node in region.nodes:
			var power: Dictionary = node.get("power", {})
			if not power.is_empty():
				var power_id := str(power.get("id", ""))
				assert_true(power_id in Session.SUPPORTED_POWERS, "campaign power must be supported: %s" % power_id)
				if power_id == "toll":
					saw_toll = true
					session.run = {"node": node_index, "seed": 42, "deck": {"monsters": [], "items": []}}
					var enc: Dictionary = session.encounter({})
					assert_eq(str(enc.get("enemy_power", {}).get("id", "")), "toll")
			node_index += 1
	assert_true(saw_toll, "campaign data should declare the final boss toll power")
	session.free()
