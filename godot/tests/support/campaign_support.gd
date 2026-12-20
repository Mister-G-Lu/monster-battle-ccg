extends RefCounted

## Save and restore the CampaignSession autoload around UI tests.

const Fixture = preload("res://tests/support/support.gd")


static func snapshot() -> Dictionary:
	return {
		"run": CampaignSession.run.duplicate(true),
		"battle_active": CampaignSession.battle_active,
		"return_to_route": CampaignSession.return_to_route,
		"save_error": CampaignSession.save_error,
		"save_path": CampaignSession.save_path,
		"run_log_path": CampaignSession.run_log_path,
		"run_log": CampaignSession.run_log.duplicate(true),
	}


static func restore(saved: Dictionary) -> void:
	CampaignSession.run = saved.get("run", {})
	CampaignSession.battle_active = bool(saved.get("battle_active", false))
	CampaignSession.return_to_route = bool(saved.get("return_to_route", false))
	CampaignSession.save_error = str(saved.get("save_error", ""))
	CampaignSession.save_path = str(saved.get("save_path", "user://shadow_road.json"))
	CampaignSession.run_log_path = str(saved.get("run_log_path", "user://run_log.json"))
	CampaignSession.run_log = saved.get("run_log", {}) if saved.get("run_log") is Dictionary else {}


static func begin_case(save_path: String, log_path: String) -> Dictionary:
	var saved := snapshot()
	CampaignSession.save_path = save_path
	CampaignSession.run_log_path = log_path
	CampaignSession.battle_active = false
	CampaignSession.return_to_route = false
	Fixture.delete_user_file(save_path)
	Fixture.delete_user_file(log_path)
	return saved


static func end_case(saved: Dictionary, save_path: String, log_path: String) -> void:
	restore(saved)
	Fixture.delete_user_file(save_path)
	Fixture.delete_user_file(log_path)
