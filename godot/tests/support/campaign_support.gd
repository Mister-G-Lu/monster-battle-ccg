extends RefCounted

## Save and restore the CampaignSession autoload around UI tests.

const Fixture = preload("res://tests/support/support.gd")
const RunLog = preload("res://scripts/core/campaign_run_log.gd")
const PROFILE_PATH := "user://campaign_ui_test_profile.json"


static func snapshot() -> Dictionary:
	return {
		"run": CampaignSession.run.duplicate(true),
		"battle_active": CampaignSession.battle_active,
		"hydra_battle_active": CampaignSession.hydra_battle_active,
		"return_to_route": CampaignSession.return_to_route,
		"save_error": CampaignSession.save_error,
		"save_path": CampaignSession.save_path,
		"run_log_path": CampaignSession.run_log_path,
		"run_log": CampaignSession.run_log.duplicate(true),
		"profile_path": CampaignSession.profile_path,
		"profile": CampaignSession.profile.duplicate(true),
	}


static func restore(saved: Dictionary) -> void:
	CampaignSession.run = saved.get("run", {})
	CampaignSession.battle_active = bool(saved.get("battle_active", false))
	CampaignSession.hydra_battle_active = bool(saved.get("hydra_battle_active", false))
	CampaignSession.return_to_route = bool(saved.get("return_to_route", false))
	CampaignSession.save_error = str(saved.get("save_error", ""))
	CampaignSession.save_path = str(saved.get("save_path", "user://shadow_road.json"))
	CampaignSession.run_log_path = str(saved.get("run_log_path", "user://run_log.json"))
	CampaignSession.run_log = saved.get("run_log", {}) if saved.get("run_log") is Dictionary else {}
	CampaignSession.profile_path = str(saved.get("profile_path", "user://shadow_road_profile.json"))
	CampaignSession.profile = saved.get("profile", {}) if saved.get("profile") is Dictionary else {}


static func begin_case(save_path: String, log_path: String) -> Dictionary:
	var saved := snapshot()
	CampaignSession.save_path = save_path
	CampaignSession.run_log_path = log_path
	CampaignSession.profile_path = PROFILE_PATH
	CampaignSession.profile = CampaignSession._default_profile()
	CampaignSession.battle_active = false
	CampaignSession.hydra_battle_active = false
	CampaignSession.return_to_route = false
	Fixture.delete_user_file(save_path)
	_delete_log_files(log_path)
	Fixture.delete_user_file(PROFILE_PATH)
	return saved


static func end_case(saved: Dictionary, save_path: String, log_path: String) -> void:
	restore(saved)
	Fixture.delete_user_file(save_path)
	_delete_log_files(log_path)
	Fixture.delete_user_file(PROFILE_PATH)


static func _delete_log_files(log_path: String) -> void:
	Fixture.delete_user_file(log_path)
	Fixture.delete_user_file(RunLog.text_path_for(log_path))
