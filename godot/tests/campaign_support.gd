extends RefCounted

## Save and restore the CampaignSession autoload around UI tests.


static func snapshot() -> Dictionary:
	return {
		"run": CampaignSession.run.duplicate(true),
		"battle_active": CampaignSession.battle_active,
		"return_to_route": CampaignSession.return_to_route,
		"save_error": CampaignSession.save_error,
		"save_path": CampaignSession.save_path,
	}


static func restore(saved: Dictionary) -> void:
	CampaignSession.run = saved.get("run", {})
	CampaignSession.battle_active = bool(saved.get("battle_active", false))
	CampaignSession.return_to_route = bool(saved.get("return_to_route", false))
	CampaignSession.save_error = str(saved.get("save_error", ""))
	CampaignSession.save_path = str(saved.get("save_path", "user://shadow_road.json"))
