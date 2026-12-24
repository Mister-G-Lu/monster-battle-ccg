extends Node

## Owns the run between scenes. A saved encounter can be replayed after closing the game.
const Model = preload("res://scripts/core/battle_model.gd")
const RunLog = preload("res://scripts/core/campaign_run_log.gd")
const CampaignEncounterBuilder = preload("res://scripts/core/campaign_encounter_builder.gd")
const CampaignDraftSystem = preload("res://scripts/core/campaign_draft_system.gd")
const CampaignPackSystem = preload("res://scripts/core/campaign_pack_system.gd")
const CampaignBossDossier = preload("res://scripts/core/campaign_boss_dossier.gd")
## Debug/testing hook: MB_DATA_DIR swaps the data folder (see devtools/balance_lab.py).
const DATA_DIR_ENV := "MB_DATA_DIR"
## Overridable so tests never touch the player's real campaign save, log or profile.
var save_path := "user://shadow_road.json"
var run_log_path := "user://run_log.json"
var profile_path := "user://shadow_road_profile.json"
var run_log: Dictionary = {}
var profile: Dictionary = {}
var _run_log_store: RunLog = RunLog.new()
const SUPPORTED_POWERS := CampaignEncounterBuilder.SUPPORTED_POWERS
## Draft tunables stay available on the facade; CampaignDraftSystem owns them.
const NEUTRAL_DRAFT_FIRST_NODE := CampaignDraftSystem.NEUTRAL_DRAFT_FIRST_NODE
const NEUTRAL_DRAFT_EVERY := CampaignDraftSystem.NEUTRAL_DRAFT_EVERY
const NEUTRAL_DRAFT_SALT := CampaignDraftSystem.NEUTRAL_DRAFT_SALT

## Run limits and seed strides shared by the session, battle scene and sim.
const RUN_VERSION := 1
const MAX_RUN_SEED := 2147483647
const BATTLE_SEED_STRIDE := 1009
const DRAFT_SEED_STRIDE := CampaignDraftSystem.DRAFT_SEED_STRIDE
const DRAFT_FACTION_STRIDE := CampaignDraftSystem.DRAFT_FACTION_STRIDE
const MAX_CARD_COPIES := CampaignDraftSystem.MAX_CARD_COPIES
const STARTER_MONSTERS := 10
const STARTER_ITEMS := 7
const OPENING_STARTER := "starter"
const OPENING_PACK := "pack"
const OPENING_MODES := [OPENING_STARTER, OPENING_PACK]
const BUILD_DECK_MONSTERS := 10
const BUILD_DECK_ITEMS := 10
## The pack build needs 10 + 10; the route deck editor can grow it to 12 + 12.
const MAX_DECK_MONSTERS := 12
const MAX_DECK_ITEMS := 12
const STARTER_MAX_MONSTERS := 15
const STARTER_MAX_ITEMS := 15
## Partner cards a second faction adds to a duo starter (taken from its starter).
const DUO_SECONDARY_MONSTERS := 3
const DUO_SECONDARY_ITEMS := 2
const DUO_SECONDARY_CARDS := DUO_SECONDARY_MONSTERS + DUO_SECONDARY_ITEMS
const STARTER_SHARED_ITEMS := 2
## Second-faction cards in the battle deck needed for the mixed deck bonus.
const MIXED_DECK_MIN_CARDS := 4
const MIXED_DECK_CRYSTAL_BONUS := 1
const OPENING_HAND_MONSTERS := 2
const OPENING_HAND_ITEMS := 2
const DEFAULT_POOL_SIZE := CampaignEncounterBuilder.DEFAULT_POOL_SIZE
const DEFAULT_ITEM_COUNT := CampaignEncounterBuilder.DEFAULT_ITEM_COUNT
const POOL_DEFAULT_LEVEL_MIN := CampaignEncounterBuilder.POOL_DEFAULT_LEVEL_MIN
const POOL_DEFAULT_LEVEL_MAX := CampaignEncounterBuilder.POOL_DEFAULT_LEVEL_MAX
const MAX_RUN_LOG_ENTRIES := RunLog.MAX_ENTRIES
const BOON_START_CRYSTALS := "start_crystals"
const CAMP_OPTION_REST := "rest"
const CAMP_OPTION_RECRUIT := "recruit"
const CAMP_OPTION_CRYSTAL := "crystal"
const CAMP_OPTIONS := [CAMP_OPTION_REST, CAMP_OPTION_RECRUIT, CAMP_OPTION_CRYSTAL]
const CAMP_REST_REMOVALS := 2
const BASE_STARTING_CRYSTALS := 3
const PROFILE_VERSION := 3
const PRE_HISTORY_PROFILE_VERSION := 2
const LEGACY_PROFILE_VERSION := 1
const MAX_RUN_HISTORY := 20
const RUN_RESULT_WON := "won"
const RUN_RESULT_FAILED := "failed"
const RUN_RESULTS := [RUN_RESULT_WON, RUN_RESULT_FAILED]
const PROFILE_SAVE_ERROR := "Could not save campaign progress. Check available disk space and file permissions."
const DEFAULT_TIER := 0
const HELP_OPTION_CRYSTAL := "crystal"
const HELP_OPTION_REST := "rest"
const HELP_OPTIONS := [HELP_OPTION_CRYSTAL, HELP_OPTION_REST]

var campaign: Dictionary = {}
var factions: Array = []
var faction_by_id: Dictionary = {}
var cards: Dictionary = {}
var run: Dictionary = {}
var battle_active := false
var return_to_route := false
var save_error := ""
var _legacy_profile_loaded := false


func _ready() -> void:
	campaign = _read(data_path("campaign.json"))
	_load_factions()
	for card in _read(data_path("cards.json")).get("cards", []):
		cards[str(card.get("id", ""))] = card
	_load_profile()
	if FileAccess.file_exists(save_path):
		var saved := _read(save_path)
		if int(saved.get("version", 0)) == RUN_VERSION and saved.get("deck") is Dictionary:
			run = _upgrade_saved_run(saved)
	if _legacy_profile_loaded and not run.is_empty():
		# Seed discoveries for active saves upgrading from a v1 profile.
		discover_cards(collection_card_ids())
	if phase() == "complete" and not bool(run.get("profile_recorded", false)):
		# Old completed saves record their clear once the profile exists.
		if _record_profile_clear():
			_save()
	_run_log_store.path = run_log_path
	run_log = _run_log_store.load_log()
	if not run_log.is_empty():
		_run_log_store.sync_run_fields(run_log, run)


func _load_factions() -> void:
	factions = []
	faction_by_id = {}
	for raw in _read(data_path("factions.json")).get("factions", []):
		if raw is Dictionary and not str(raw.get("id", "")).is_empty():
			var entry: Dictionary = raw
			factions.append(entry)
			faction_by_id[str(entry["id"])] = entry


func _upgrade_saved_run(saved: Dictionary) -> Dictionary:
	var had_draft_faction := saved.has("draft_faction")
	if not saved.has("faction"):
		saved["faction"] = ""
	var saved_faction := str(saved.get("faction", ""))
	if not faction_by_id.has(saved_faction):
		saved_faction = ""
		saved["faction"] = ""
	var saved_partner := str(saved.get("secondary_faction", ""))
	var partner_ok := faction_by_id.has(saved_faction) and faction_by_id.has(saved_partner) and saved_partner != saved_faction
	if str(saved.get("phase", "")) == "faction":
		partner_ok = false
	if not saved.has("secondary_faction") or not partner_ok:
		saved["secondary_faction"] = ""
	if not had_draft_faction:
		saved["draft_faction"] = ""
	if str(saved.get("phase", "")) == "opening":
		# Old opening-draft saves restart at the faction choice.
		saved["phase"] = "faction"
		saved["faction"] = ""
		saved["secondary_faction"] = ""
		saved["deck"] = {"monsters": [], "items": []}
		saved["draft"] = []
		saved.erase("opening_hand")
		saved.erase("opening_offers")
	elif str(saved.get("phase", "")) == "draft" and not had_draft_faction:
		# Old all-faction drafts are replaced by the faction-led offers.
		saved["draft"] = []
	if not (saved.get("boons") is Dictionary):
		saved["boons"] = _default_boons()
	else:
		var boons: Dictionary = saved.boons
		boons[BOON_START_CRYSTALS] = maxi(0, int(boons.get(BOON_START_CRYSTALS, 0)))
	var saved_tier := int(saved.get("tier", DEFAULT_TIER))
	saved["tier"] = clampi(saved_tier, DEFAULT_TIER, mini(unlocked_tier(), tier_count()))
	if not (saved.get("help") is Dictionary):
		saved["help"] = _default_help()
	else:
		var saved_help: Dictionary = saved.help
		for option in HELP_OPTIONS:
			saved_help[option] = bool(saved_help.get(option, false))
	if not saved.has("profile_recorded"):
		saved["profile_recorded"] = false
	if not saved.has("draft_source"):
		saved["draft_source"] = ""
	if not saved.has("remove_source"):
		saved["remove_source"] = ""
	if not saved.has("camp_rest_left"):
		saved["camp_rest_left"] = 0
	if not saved.has("camp_removed"):
		saved["camp_removed"] = 0
	if not (str(saved.get("opening", "")) in OPENING_MODES):
		saved["opening"] = OPENING_STARTER
	if not (saved.get("reserve") is Dictionary):
		saved["reserve"] = {"monsters": [], "items": []}
	var reserve_store: Dictionary = saved["reserve"]
	_normalize_pile_store(reserve_store)
	if not (saved.get("opening_packs") is Array):
		saved["opening_packs"] = []
	saved["rounds"] = maxi(0, int(saved.get("rounds", 0)))
	saved["rounds_recorded"] = clampi(int(saved.get("rounds_recorded", 0)), 0, int(saved["rounds"]))
	return saved


func _normalize_pile_store(store: Dictionary) -> void:
	for pile in ["monsters", "items"]:
		if not (store.get(pile) is Array):
			store[pile] = []


## Data file path. MB_DATA_DIR replaces res://data when set, so parallel
## balance runs can point at patched copies without touching the game data.
static func data_path(file_name: String) -> String:
	var custom := OS.get_environment(DATA_DIR_ENV).strip_edges()
	if custom.is_empty():
		return "res://data/%s" % file_name
	return "%s/%s" % [custom.trim_suffix("/"), file_name]


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}


func _save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		save_error = "Could not save the run. Check available disk space and file permissions."
		return
	file.store_string(JSON.stringify(run, "  "))
	if save_error != PROFILE_SAVE_ERROR:
		save_error = ""


## Each new run deletes the previous run log and starts one bounded log file.
func _reset_run_log() -> void:
	_run_log_store.path = run_log_path
	_run_log_store.reset_log(run_log, run)


## Record one event in the active run log (capped at MAX_RUN_LOG_ENTRIES).
func log_run_event(entry: Dictionary) -> void:
	_run_log_store.path = run_log_path
	_run_log_store.append_event(run_log, entry, run)


func _faction_label(faction_id: String) -> String:
	if faction_id.is_empty():
		return ""
	return str(faction_info(faction_id).get("name", faction_id))


func _log_faction_decision(primary: String, secondary: String) -> void:
	log_run_event({
		"event": "faction",
		"primary": primary,
		"secondary": secondary,
		"primary_name": _faction_label(primary),
		"secondary_name": _faction_label(secondary),
		"opening": opening_mode(),
		"tier": selected_tier(),
		"tier_name": tier_title(selected_tier()),
	})


func _log_deck_change(action: String, card_id: String = "") -> void:
	var sizes := deck_pile_sizes()
	var entry := {
		"event": "deck",
		"action": action,
		"monsters": int(sizes.get("monsters", 0)),
		"items": int(sizes.get("items", 0)),
	}
	if not card_id.is_empty():
		entry["card"] = card_id
		entry["card_name"] = str(cards.get(card_id, {}).get("name", card_id))
	log_run_event(entry)


func _reward_source() -> String:
	var source := draft_source() if phase() == "draft" else remove_source()
	return source if not source.is_empty() else "victory"


func _log_draft_skip() -> void:
	log_run_event({
		"event": "skip",
		"node": _reward_node(),
		"source": _reward_source(),
	})


func _default_profile() -> Dictionary:
	return {
		"version": PROFILE_VERSION, "clears": 0,
		"best_tier_cleared": -1, "highest_tier_unlocked": DEFAULT_TIER,
		"discovered_cards": [], "defeats": 0, "total_rounds": 0, "run_history": [],
	}


func _updated_profile() -> Dictionary:
	if not profile.is_empty() and int(profile.get("version", 0)) == PROFILE_VERSION:
		return profile.duplicate(true)
	return _default_profile()


func _load_profile() -> void:
	profile = _default_profile()
	_legacy_profile_loaded = false
	if not FileAccess.file_exists(profile_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(profile_path)) != OK or not (json.data is Dictionary):
		return
	var loaded: Dictionary = json.data
	var version := int(loaded.get("version", 0))
	if version != PROFILE_VERSION and version != PRE_HISTORY_PROFILE_VERSION and version != LEGACY_PROFILE_VERSION:
		return
	profile["clears"] = maxi(0, int(loaded.get("clears", 0)))
	profile["best_tier_cleared"] = clampi(int(loaded.get("best_tier_cleared", -1)), -1, tier_count())
	profile["highest_tier_unlocked"] = clampi(int(loaded.get("highest_tier_unlocked", DEFAULT_TIER)), DEFAULT_TIER, tier_count())
	profile["defeats"] = maxi(0, int(loaded.get("defeats", 0)))
	profile["total_rounds"] = maxi(0, int(loaded.get("total_rounds", 0)))
	if version >= PRE_HISTORY_PROFILE_VERSION:
		profile["discovered_cards"] = _clean_discovered_cards(loaded.get("discovered_cards", []))
		if version == PROFILE_VERSION:
			profile["run_history"] = _clean_run_history(loaded.get("run_history", []))
	else:
		_legacy_profile_loaded = true


func _is_player_card(id: String) -> bool:
	return cards.has(id) and str(cards[id].get("pool", "")) == "player"


func _clean_discovered_cards(raw: Variant) -> Array:
	var cleaned: Array = []
	if not (raw is Array):
		return cleaned
	for raw_id in raw:
		var id := card_id(raw_id)
		if _is_player_card(id) and not (id in cleaned):
			cleaned.append(id)
	return cleaned


func _clean_run_history(raw: Variant) -> Array:
	var cleaned: Array = []
	if not (raw is Array):
		return cleaned
	for raw_entry in raw:
		if not (raw_entry is Dictionary):
			continue
		var entry := _clean_run_history_entry(raw_entry)
		if not entry.is_empty():
			cleaned.append(entry)
	if cleaned.size() > MAX_RUN_HISTORY:
		cleaned.resize(MAX_RUN_HISTORY)
	return cleaned


func _clean_run_history_entry(raw: Dictionary) -> Dictionary:
	var faction := str(raw.get("faction", ""))
	if not faction_by_id.has(faction):
		return {}
	var partner := str(raw.get("secondary_faction", ""))
	if partner == faction or not faction_by_id.has(partner):
		partner = ""
	var opening := str(raw.get("opening", ""))
	if not (opening in OPENING_MODES):
		opening = OPENING_STARTER
	var result := str(raw.get("result", ""))
	if not (result in RUN_RESULTS):
		result = RUN_RESULT_FAILED
	var total_nodes := clampi(int(raw.get("total_nodes", 0)), 0, maxi(0, nodes().size()))
	var last_node := str(raw.get("last_node", ""))
	var last_node_name := str(raw.get("last_node_name", "")).strip_edges()
	if last_node_name.is_empty():
		last_node_name = _node_name(last_node)
	return {
		"run_seed": maxi(0, int(raw.get("run_seed", 0))),
		"faction": faction,
		"secondary_faction": partner,
		"opening": opening,
		"tier": clampi(int(raw.get("tier", DEFAULT_TIER)), DEFAULT_TIER, tier_count()),
		"result": result,
		"cleared_nodes": clampi(int(raw.get("cleared_nodes", 0)), 0, total_nodes),
		"total_nodes": total_nodes,
		"last_node": last_node,
		"last_node_name": last_node_name,
		"rounds": maxi(0, int(raw.get("rounds", 0))),
		"ended_at": str(raw.get("ended_at", "")).strip_edges(),
	}


func _node_name(node_id: String) -> String:
	for node in nodes():
		if node is Dictionary and str(node.get("id", "")) == node_id:
			return str(node.get("name", node_id))
	return node_id


## Recent finished runs, newest first (capped at MAX_RUN_HISTORY).
func run_history() -> Array:
	var raw = profile.get("run_history", [])
	return raw.duplicate(true) if raw is Array else []


## Mark one player-pool card as discovered and persist the profile.
func discover_card(id: String) -> bool:
	return discover_cards([id]) > 0


## Mark player-pool cards as discovered in one profile write. Enemy, unknown and
## duplicate ids are ignored. Returns how many new cards were recorded.
func discover_cards(ids: Array) -> int:
	var updated := _updated_profile()
	var raw = updated.get("discovered_cards", [])
	var discovered: Array = raw.duplicate() if raw is Array else []
	var added := 0
	for raw_id in ids:
		var id := card_id(raw_id)
		if not _is_player_card(id) or id in discovered:
			continue
		discovered.append(id)
		added += 1
	if added == 0:
		return 0
	updated["discovered_cards"] = discovered
	if not _commit_profile(updated):
		return 0
	return added


func is_card_discovered(id: String) -> bool:
	var raw = profile.get("discovered_cards", [])
	return raw is Array and id in raw


func discovered_card_ids() -> Array:
	var raw = profile.get("discovered_cards", [])
	return raw.duplicate() if raw is Array else []


func discovered_card_count() -> int:
	return discovered_card_ids().size()


## Card ids in the standalone Training battle player deck.
func training_card_ids() -> Array:
	var deck = _read(data_path("battle_setup.json")).get("player_deck", {})
	if not (deck is Dictionary):
		return []
	var ids: Array = []
	for pile in ["monsters", "items"]:
		var raw = deck.get(pile, [])
		if raw is Array:
			ids.append_array(raw)
	return ids


func discover_training_cards() -> int:
	return discover_cards(training_card_ids())


## Enter the standalone Training battle; its fixed player deck becomes discovered.
func start_training() -> void:
	battle_active = false
	discover_training_cards()


## Persist an updated profile; restore the previous profile when saving fails.
func _commit_profile(updated: Dictionary) -> bool:
	var previous: Dictionary = profile.duplicate(true)
	profile = updated
	if not _save_profile():
		profile = previous
		return false
	return true


func _save_profile() -> bool:
	var file := FileAccess.open(profile_path, FileAccess.WRITE)
	if file == null:
		save_error = PROFILE_SAVE_ERROR
		return false
	file.store_string(JSON.stringify(profile, "  "))
	file.close()
	if save_error == PROFILE_SAVE_ERROR:
		save_error = ""
	return true


func difficulty_tiers() -> Array:
	var tiers = campaign.get("difficultyTiers", [])
	return tiers if tiers is Array else []


func tier_count() -> int:
	return difficulty_tiers().size()


func unlocked_tier() -> int:
	if not (profile is Dictionary):
		return DEFAULT_TIER
	return clampi(int(profile.get("highest_tier_unlocked", DEFAULT_TIER)), DEFAULT_TIER, tier_count())


func selected_tier() -> int:
	return clampi(int(run.get("tier", DEFAULT_TIER)), DEFAULT_TIER, tier_count())


func tier_title(tier: int) -> String:
	if tier <= 0 or tier > tier_count():
		return "Standard"
	var tiers := difficulty_tiers()
	var entry = tiers[tier - 1]
	if not (entry is Dictionary):
		return "Tier %d" % tier
	var data: Dictionary = entry
	return "Tier %d: %s" % [tier, str(data.get("name", ""))]


func tier_description(tier: int) -> String:
	if tier <= 0:
		return "Standard rules: no modifiers."
	var tiers := difficulty_tiers()
	if tier > tiers.size():
		return ""
	var entry = tiers[tier - 1]
	if not (entry is Dictionary):
		return ""
	var data: Dictionary = entry
	return str(data.get("desc", ""))


## Cumulative rule modifiers for a tier; -1 reads the tier selected for this run.
func tier_modifiers(tier: int = -1) -> Dictionary:
	if tier < 0:
		tier = selected_tier()
	var tiers := difficulty_tiers()
	if tier <= 0 or tier > tiers.size():
		return {}
	var entry = tiers[tier - 1]
	if not (entry is Dictionary):
		return {}
	var data: Dictionary = entry
	var modifiers = data.get("modifiers", {})
	return modifiers.duplicate(true) if modifiers is Dictionary else {}


func set_tier(tier: int) -> bool:
	if phase() != "faction" or tier < 0 or tier > tier_count() or tier > unlocked_tier():
		return false
	run["tier"] = tier
	_save()
	_run_log_store.path = run_log_path
	_run_log_store.set_field(run_log, run, "tier", tier)
	return true


func profile_clears() -> int:
	if not (profile is Dictionary):
		return 0
	return maxi(0, int(profile.get("clears", 0)))


func profile_defeats() -> int:
	if not (profile is Dictionary):
		return 0
	return maxi(0, int(profile.get("defeats", 0)))


func total_run_rounds() -> int:
	if not (profile is Dictionary):
		return 0
	return maxi(0, int(profile.get("total_rounds", 0)))


func best_tier_cleared() -> int:
	if not (profile is Dictionary):
		return -1
	return clampi(int(profile.get("best_tier_cleared", -1)), -1, tier_count())


func profile_progress_text() -> String:
	var best := best_tier_cleared()
	if best < 0:
		return "No campaign cleared yet."
	if best >= tier_count():
		return "Best clear: %s  ·  All difficulty tiers cleared." % tier_title(best)
	var next := mini(tier_count(), maxi(unlocked_tier(), best + 1))
	return "Best clear: %s  ·  Next tier unlocked: %s" % [tier_title(best), tier_title(next)]


func _default_help() -> Dictionary:
	return {HELP_OPTION_CRYSTAL: false, HELP_OPTION_REST: false}


func help_option_enabled(option: String) -> bool:
	if option not in HELP_OPTIONS:
		return false
	var help = run.get("help", {})
	return bool(help.get(option, false)) if help is Dictionary else false


func set_help_option(option: String, enabled: bool) -> bool:
	if phase() != "faction" or option not in HELP_OPTIONS:
		return false
	if not (run.get("help") is Dictionary):
		run["help"] = _default_help()
	var help: Dictionary = run.help
	help[option] = enabled
	_save()
	log_run_event({"event": "help", "option": option, "enabled": enabled})
	return true


func setup_summary() -> String:
	var parts: Array = [tier_title(selected_tier())]
	var labels: Array = []
	if help_option_enabled(HELP_OPTION_CRYSTAL):
		labels.append("Crystal +1")
	if help_option_enabled(HELP_OPTION_REST):
		labels.append("Camp Rest +1")
	parts.append("Help: " + ", ".join(PackedStringArray(labels)) if not labels.is_empty() else "No help")
	var mixed_bonus := mixed_deck_crystal_bonus()
	if mixed_bonus > 0:
		parts.append("Mixed deck +%d" % mixed_bonus)
	return "  ·  ".join(PackedStringArray(parts))


func _default_boons() -> Dictionary:
	return {BOON_START_CRYSTALS: 0}


## Starting crystals granted by the camp crystal boon, clamped for old/corrupt saves.
func camp_crystal_bonus() -> int:
	var boons = run.get("boons", {})
	return maxi(0, int(boons.get(BOON_START_CRYSTALS, 0))) if boons is Dictionary else 0


## Positive starting crystal bonus from camp boons, the Crystal help option and the mixed deck bonus.
func starting_crystal_bonus() -> int:
	var crystals := camp_crystal_bonus()
	if help_option_enabled(HELP_OPTION_CRYSTAL):
		crystals += 1
	crystals += mixed_deck_crystal_bonus()
	return crystals


## Cards in card_ids that add a real faction other than primary (a dual card counts once).
func cards_outside_primary(card_ids: Array, primary: String) -> int:
	if primary.is_empty():
		return 0
	var count := 0
	for raw_id in card_ids:
		var card: Dictionary = cards.get(str(raw_id), {})
		for kind in card.get("kind_list", []):
			var fid := str(kind)
			if fid != primary and faction_by_id.has(fid):
				count += 1
				break
	return count


## Cards in the battle deck that add a real faction other than the starter.
func mixed_deck_card_count() -> int:
	return cards_outside_primary(deck_card_ids(), faction_id())


## True when the deck holds enough second-faction cards for the mixed bonus.
func has_mixed_deck_bonus() -> bool:
	return mixed_deck_card_count() >= MIXED_DECK_MIN_CARDS


## Starting crystals for a mixed deck; reserve cards do not count.
func mixed_deck_crystal_bonus() -> int:
	return MIXED_DECK_CRYSTAL_BONUS if has_mixed_deck_bonus() else 0


## Starting crystal penalty from difficulty tiers (never negative).
func starting_crystal_penalty() -> int:
	return maxi(0, -int(tier_modifiers().get("start_crystal_delta", 0)))


## Total crystals the player starts every battle with.
func starting_crystals() -> int:
	return maxi(0, BASE_STARTING_CRYSTALS + starting_crystal_bonus() - starting_crystal_penalty())


func camp_rest_removals() -> int:
	return CAMP_REST_REMOVALS + (1 if help_option_enabled(HELP_OPTION_REST) else 0)


func camp_rest_remaining() -> int:
	return maxi(0, int(run.get("camp_rest_left", 0)))


## True once a camp Rest has cut at least one card; leaving then finishes Rest.
func camp_rest_touched() -> bool:
	return remove_source() == "camp" and int(run.get("camp_removed", 0)) > 0


func deck_card_count() -> int:
	var sizes := deck_pile_sizes()
	return int(sizes.get("monsters", 0)) + int(sizes.get("items", 0))


func _reward_node() -> int:
	if run.has("reward_node"):
		return maxi(0, int(run.get("reward_node", 0)))
	return maxi(0, int(run.get("node", 0)) - 1)


func new_run(opening_mode: String = OPENING_STARTER) -> void:
	if not (opening_mode in OPENING_MODES):
		opening_mode = OPENING_STARTER
	run = {
		"version": RUN_VERSION, "seed": randi_range(1, MAX_RUN_SEED - 1), "node": 0,
		"phase": "faction", "faction": "", "secondary_faction": "", "opening": opening_mode,
		"deck": {"monsters": [], "items": []}, "reserve": {"monsters": [], "items": []},
		"opening_packs": [], "draft": [], "draft_faction": "",
		"draft_source": "", "remove_source": "", "camp_rest_left": 0, "camp_removed": 0,
		"reward_node": 0, "boons": _default_boons(),
		"tier": DEFAULT_TIER, "help": _default_help(), "profile_recorded": false,
		"rounds": 0, "rounds_recorded": 0,
	}
	battle_active = false
	return_to_route = false
	_reset_run_log()
	_save()


func phase() -> String:
	return str(run.get("phase", ""))


func has_run() -> bool:
	return not run.is_empty()


func run_seed() -> int:
	return int(run.get("seed", 0))


func node_index() -> int:
	return maxi(0, int(run.get("node", 0)))


func faction_id() -> String:
	return str(run.get("faction", ""))


func secondary_faction_id() -> String:
	return str(run.get("secondary_faction", ""))


## True after the first faction is picked and the partner choice is still open.
func awaiting_second_faction() -> bool:
	if phase() != "faction" or opening_mode() != OPENING_STARTER:
		return false
	return faction_by_id.has(faction_id()) and secondary_faction_id().is_empty()


func warband_name() -> String:
	var primary_name := str(faction_info(faction_id()).get("name", ""))
	if primary_name.is_empty():
		return "Warband"
	var partner_name := str(faction_info(secondary_faction_id()).get("name", ""))
	if not partner_name.is_empty():
		return "%s + %s warband" % [primary_name, partner_name]
	return primary_name + " warband"


func opening_mode() -> String:
	var mode := str(run.get("opening", OPENING_STARTER))
	return mode if mode in OPENING_MODES else OPENING_STARTER


func set_opening_mode(mode: String) -> bool:
	if phase() != "faction" or not faction_id().is_empty() or not (mode in OPENING_MODES):
		return false
	run["opening"] = mode
	_save()
	_run_log_store.path = run_log_path
	_run_log_store.set_field(run_log, run, "opening", mode)
	return true


func draft_faction() -> String:
	return str(run.get("draft_faction", ""))


func draft_source() -> String:
	return str(run.get("draft_source", ""))


func remove_source() -> String:
	return str(run.get("remove_source", ""))


func current_draft_offers() -> Array:
	var offers = run.get("draft", [])
	return offers.duplicate() if offers is Array else []


func deck_pile_sizes() -> Dictionary:
	var deck: Dictionary = run.get("deck", {})
	return {
		"monsters": (deck.get("monsters", []) as Array).size(),
		"items": (deck.get("items", []) as Array).size(),
	}


func deck_card_ids() -> Array:
	var deck: Dictionary = run.get("deck", {})
	return (deck.get("monsters", []) as Array).duplicate() + (deck.get("items", []) as Array).duplicate()


func _store_pile(store: Dictionary, pile: String) -> Array:
	var value = store.get(pile, [])
	return value if value is Array else []


func reserve_pile_sizes() -> Dictionary:
	var reserve: Dictionary = run.get("reserve", {}) if run.get("reserve") is Dictionary else {}
	return {
		"monsters": _store_pile(reserve, "monsters").size(),
		"items": _store_pile(reserve, "items").size(),
	}


func reserve_card_ids() -> Array:
	var reserve: Dictionary = run.get("reserve", {}) if run.get("reserve") is Dictionary else {}
	return _store_pile(reserve, "monsters").duplicate() + _store_pile(reserve, "items").duplicate()


func collection_pile_sizes() -> Dictionary:
	var deck_sizes := deck_pile_sizes()
	var reserve_sizes := reserve_pile_sizes()
	return {
		"monsters": int(deck_sizes.get("monsters", 0)) + int(reserve_sizes.get("monsters", 0)),
		"items": int(deck_sizes.get("items", 0)) + int(reserve_sizes.get("items", 0)),
	}


func collection_card_ids() -> Array:
	return deck_card_ids() + reserve_card_ids()


func collection_card_count() -> int:
	var sizes := collection_pile_sizes()
	return int(sizes.get("monsters", 0)) + int(sizes.get("items", 0))


func owned_copy_count(card_id: String) -> int:
	var count := 0
	for store in [run.get("deck", {}), run.get("reserve", {})]:
		if not (store is Dictionary):
			continue
		for pile in ["monsters", "items"]:
			for raw_id in _store_pile(store, pile):
				if str(raw_id) == card_id:
					count += 1
	return count


func faction_info(faction_id: String) -> Dictionary:
	return faction_by_id.get(faction_id, {})


func _starter_cards(raw_ids: Array, require_monster: bool) -> Array:
	var result: Array = []
	for raw_id in raw_ids:
		var id := card_id(raw_id)
		if not cards.has(id):
			continue
		var card: Dictionary = cards[id]
		if card.get("pool") != "player":
			continue
		if (str(card.get("type", "")) == Model.TYPE_MONSTER) == require_monster:
			result.append(id)
	return result


func _starter_all_cards(faction_id: String) -> Dictionary:
	if not faction_by_id.has(faction_id):
		return {}
	var starter: Dictionary = faction_by_id[faction_id].get("starter", {})
	var monsters := _starter_cards(starter.get("monsters", []), true)
	var items := _starter_cards(starter.get("items", []), false)
	if monsters.size() != STARTER_MONSTERS or items.size() != STARTER_ITEMS:
		return {}
	return {"monsters": monsters, "items": items}


func _faction_items(card_ids: Array, faction_id: String) -> Array:
	var result: Array = []
	for raw_id in card_ids:
		var id := card_id(raw_id)
		if faction_id in cards.get(id, {}).get("kind_list", []):
			result.append(id)
	return result


func _starter_shared_items(starter: Dictionary, faction_id: String) -> Array:
	var faction_items := _faction_items(starter.items, faction_id)
	var shared: Array = []
	for raw_id in starter.items:
		var id := card_id(raw_id)
		if not (id in faction_items):
			shared.append(id)
	return shared


## Checks one explicit duo group: exact card count, ids from the allowed starter
## pile, and no duplicate. Returns [] when the raw data is not valid.
func _duo_group(raw, expected: int, allowed: Array) -> Array:
	if not (raw is Array) or (raw as Array).size() != expected:
		return []
	var ids: Array = []
	for raw_id in raw:
		var id := card_id(raw_id)
		if not (id in allowed) or id in ids:
			return []
		ids.append(id)
	return ids


## Explicit split from factions.json: duo.core (7 creatures + 3 faction items kept
## by the primary) and duo.partner (3 creatures + 2 faction items the faction adds
## as the second pick). Shared items come from the faction starter.
func _duo_split(faction_id: String) -> Dictionary:
	var starter := _starter_all_cards(faction_id)
	if starter.is_empty():
		return {}
	var duo = faction_info(faction_id).get("duo", {})
	if not (duo is Dictionary):
		return {}
	var core = duo.get("core", {})
	var partner = duo.get("partner", {})
	if not (core is Dictionary) or not (partner is Dictionary):
		return {}
	var shared := _starter_shared_items(starter, faction_id)
	if shared.size() != STARTER_SHARED_ITEMS:
		return {}
	var faction_items := _faction_items(starter.items, faction_id)
	var core_m := _duo_group(core.get("monsters", []), STARTER_MONSTERS - DUO_SECONDARY_MONSTERS, starter.monsters)
	var core_i := _duo_group(core.get("items", []), STARTER_ITEMS - DUO_SECONDARY_ITEMS - STARTER_SHARED_ITEMS, faction_items)
	var partner_m := _duo_group(partner.get("monsters", []), DUO_SECONDARY_MONSTERS, starter.monsters)
	var partner_i := _duo_group(partner.get("items", []), DUO_SECONDARY_ITEMS, faction_items)
	if core_m.is_empty() or core_i.is_empty() or partner_m.is_empty() or partner_i.is_empty():
		return {}
	return {
		"core_monsters": core_m, "core_items": core_i,
		"partner_monsters": partner_m, "partner_items": partner_i,
		"shared_items": shared,
	}


## 5 cards a partner faction contributes to a duo starter.
func duo_partner_cards(faction_id: String) -> Dictionary:
	var split := _duo_split(faction_id)
	if split.is_empty():
		return {}
	return {"monsters": split.partner_monsters, "items": split.partner_items}


## Keeps the starter at 10 creatures + 7 items: primary duo.core + partner
## duo.partner + the 2 shared items.
func _duo_starter_deck(primary: String, secondary: String) -> Dictionary:
	var primary_split := _duo_split(primary)
	var partner_split := _duo_split(secondary)
	if primary_split.is_empty() or partner_split.is_empty():
		return {}
	var monsters: Array = (primary_split.core_monsters as Array) + (partner_split.partner_monsters as Array)
	var items: Array = (primary_split.core_items as Array) + (partner_split.partner_items as Array) + (primary_split.shared_items as Array)
	return {"monsters": monsters, "items": items}


## Store a starter deck, mark the route phase, save and record discoveries.
func _start_route_deck(deck: Dictionary) -> void:
	var monsters: Array = deck.monsters
	var items: Array = deck.items
	run["deck"] = deck
	run["reserve"] = {"monsters": [], "items": []}
	run["opening_packs"] = []
	run["opening_hand"] = {
		"monsters": monsters.slice(0, OPENING_HAND_MONSTERS),
		"items": items.slice(0, OPENING_HAND_ITEMS),
	}
	run["phase"] = "route"
	_save()
	discover_cards(monsters + items)


## First step of the two-faction starter: store the primary faction and wait
## for the partner pick. Pack draft opens all five packs, so it starts at once.
func choose_primary_faction(primary_id: String) -> void:
	if phase() != "faction" or not faction_id().is_empty():
		return
	if opening_mode() == OPENING_PACK:
		choose_faction(primary_id)
		return
	if _duo_split(primary_id).is_empty():
		return
	run["faction"] = primary_id
	run["secondary_faction"] = ""
	_run_log_store.path = run_log_path
	_run_log_store.set_faction(run_log, run, primary_id)
	_save()


## Return from the partner pick to the first-faction pick before the deck exists.
func clear_primary_faction() -> void:
	if not awaiting_second_faction():
		return
	run["faction"] = ""
	run["secondary_faction"] = ""
	_run_log_store.path = run_log_path
	_run_log_store.set_faction(run_log, run, "")
	_save()


## Second step of the two-faction starter: mix 5 partner cards into the deck.
func choose_secondary_faction(partner_id: String) -> void:
	if not awaiting_second_faction() or partner_id == faction_id():
		return
	var deck := _duo_starter_deck(faction_id(), partner_id)
	if deck.is_empty():
		return
	run["secondary_faction"] = partner_id
	_start_route_deck(deck)
	_log_faction_decision(faction_id(), partner_id)


## Direct solo-faction starter and pack-draft start. The starter UI uses
## choose_primary_faction then choose_secondary_faction for a duo deck.
func choose_faction(faction_id: String) -> void:
	if phase() != "faction":
		return
	var starter := _starter_all_cards(faction_id)
	if starter.is_empty():
		return
	run["faction"] = faction_id
	run["secondary_faction"] = ""
	_run_log_store.path = run_log_path
	_run_log_store.set_faction(run_log, run, faction_id)
	_log_faction_decision(faction_id, "")
	if opening_mode() == OPENING_PACK:
		_begin_pack_opening(faction_id)
		return
	_start_route_deck({"monsters": starter.monsters, "items": starter.items})


func _begin_pack_opening(faction_id: String) -> void:
	var packs := _packs().generate_packs(faction_id)
	var reserve := {"monsters": [], "items": []}
	for raw_pack in packs:
		if not (raw_pack is Dictionary):
			continue
		for raw_id in raw_pack.get("cards", []):
			var id := card_id(raw_id)
			if not cards.has(id):
				continue
			var pile := "monsters" if str(cards[id].get("type", "")) == Model.TYPE_MONSTER else "items"
			reserve[pile].append(id)
	run["deck"] = {"monsters": [], "items": []}
	run["reserve"] = reserve
	run["opening_packs"] = packs
	run["opening_hand"] = {"monsters": [], "items": []}
	run["phase"] = "build"
	_save()
	discover_cards(reserve["monsters"] + reserve["items"])


## Starting pack generator lives in CampaignPackSystem.
func _packs() -> CampaignPackSystem:
	return CampaignPackSystem.new(self)


## Draft offers, copy limits and neutral cadence live in CampaignDraftSystem.
func _drafts() -> CampaignDraftSystem:
	return CampaignDraftSystem.new(self)


static func neutral_draft_due(node: int) -> bool:
	return CampaignDraftSystem.neutral_draft_due(node)


func draft_offers_for(faction_id: String) -> Array:
	return _drafts().draft_offers_for(faction_id)


func choose_draft_faction(faction_id: String) -> void:
	if run.get("phase") != "draft" or not faction_by_id.has(faction_id):
		return
	run["draft_faction"] = faction_id
	run["draft"] = draft_offers_for(faction_id)
	_save()


func can_edit_deck() -> bool:
	return phase() == "route"


## Deck cap used by the route deck editor: 12 + 12 in pack mode, 15 + 15 for
## starter decks that grow with recruit picks.
func deck_editor_limit(pile: String) -> int:
	if opening_mode() == OPENING_PACK:
		return MAX_DECK_MONSTERS if pile == "monsters" else MAX_DECK_ITEMS
	return starter_deck_limit(pile)


func open_deck_editor() -> bool:
	if not can_edit_deck():
		return false
	run["phase"] = "deck"
	_save()
	return true


func close_deck_editor() -> void:
	if phase() != "deck":
		return
	run["phase"] = "route"
	_refresh_opening_hand()
	_save()


func finish_build() -> bool:
	if phase() != "build":
		return false
	var sizes := deck_pile_sizes()
	if int(sizes.get("monsters", 0)) != BUILD_DECK_MONSTERS or int(sizes.get("items", 0)) != BUILD_DECK_ITEMS:
		return false
	_refresh_opening_hand()
	run["phase"] = "route"
	_save()
	_log_deck_change("done")
	return true


func move_to_deck(card_id: String) -> bool:
	if phase() not in ["build", "deck"] or not cards.has(card_id):
		return false
	var pile := "monsters" if str(cards[card_id].get("type", "")) == Model.TYPE_MONSTER else "items"
	var limit := _deck_limit(pile, phase() == "build")
	var deck: Dictionary = run.get("deck", {})
	var deck_cards: Array = _store_pile(deck, pile)
	if deck_cards.size() >= limit:
		return false
	var reserve: Dictionary = run.get("reserve", {}) if run.get("reserve") is Dictionary else {}
	var reserve_cards: Array = _store_pile(reserve, pile)
	var index := _find_card_index(reserve_cards, card_id)
	if index < 0:
		return false
	reserve_cards.remove_at(index)
	deck[pile] = deck_cards + [card_id]
	_refresh_opening_hand()
	_save()
	_log_deck_change("add", card_id)
	return true


func move_to_reserve(card_id: String) -> bool:
	if phase() not in ["build", "deck"] or not cards.has(card_id):
		return false
	var pile := "monsters" if str(cards[card_id].get("type", "")) == Model.TYPE_MONSTER else "items"
	var deck: Dictionary = run.get("deck", {})
	var deck_cards: Array = _store_pile(deck, pile)
	if phase() == "deck" and pile == "monsters" and deck_cards.size() <= 1:
		return false
	var index := _find_card_index(deck_cards, card_id)
	if index < 0:
		return false
	deck_cards.remove_at(index)
	deck[pile] = deck_cards
	var reserve: Dictionary = run.get("reserve", {}) if run.get("reserve") is Dictionary else {}
	var reserve_cards: Array = _store_pile(reserve, pile)
	reserve[pile] = reserve_cards + [card_id]
	_refresh_opening_hand()
	_save()
	_log_deck_change("remove", card_id)
	return true


## Pack build needs exactly 10 + 10; the route editor uses deck_editor_limit().
func _deck_limit(pile: String, building: bool) -> int:
	if building:
		return BUILD_DECK_MONSTERS if pile == "monsters" else BUILD_DECK_ITEMS
	return deck_editor_limit(pile)


## Starter decks grow with recruit picks up to this cap per pile.
func starter_deck_limit(pile: String) -> int:
	return STARTER_MAX_MONSTERS if pile == "monsters" else STARTER_MAX_ITEMS


## True when a recruit pick can be added or stored (pack always stores in reserve).
## Starter counts deck + reserve so moving cards to the reserve does not raise the
## 15 + 15 owned collection cap.
func can_add_recruit(card_id: String) -> bool:
	if not cards.has(card_id):
		return false
	if opening_mode() == OPENING_PACK:
		return true
	var card: Dictionary = cards[card_id]
	var pile := "monsters" if str(card.get("type", "")) == Model.TYPE_MONSTER else "items"
	var deck: Dictionary = run.get("deck", {})
	var reserve: Dictionary = run.get("reserve", {}) if run.get("reserve") is Dictionary else {}
	return _store_pile(deck, pile).size() + _store_pile(reserve, pile).size() < starter_deck_limit(pile)


func auto_build_deck() -> bool:
	if phase() not in ["build", "deck"]:
		return false
	var building := phase() == "build"
	var monsters: Array = []
	var items: Array = []
	for store in [run.get("deck", {}), run.get("reserve", {})]:
		if not (store is Dictionary):
			continue
		for raw_id in _store_pile(store, "monsters"):
			if cards.has(str(raw_id)):
				monsters.append(str(raw_id))
		for raw_id in _store_pile(store, "items"):
			if cards.has(str(raw_id)):
				items.append(str(raw_id))
	monsters.sort_custom(_card_better)
	items.sort_custom(_card_better)
	var monster_cap := _deck_limit("monsters", building)
	var item_cap := _deck_limit("items", building)
	var picked_monsters: Array = monsters.slice(0, mini(monster_cap, monsters.size()))
	var picked_items: Array = items.slice(0, mini(item_cap, items.size()))
	run["deck"] = {"monsters": picked_monsters, "items": picked_items}
	run["reserve"] = {
		"monsters": monsters.slice(picked_monsters.size()),
		"items": items.slice(picked_items.size()),
	}
	_refresh_opening_hand()
	_save()
	_log_deck_change("auto")
	return true


func _find_card_index(pile_cards: Array, card_id: String) -> int:
	for i in range(pile_cards.size()):
		if str(pile_cards[i]) == card_id:
			return i
	return -1


func _card_better(a, b) -> bool:
	var a_id := str(a)
	var b_id := str(b)
	var a_score := int(cards.get(a_id, {}).get("score", 0))
	var b_score := int(cards.get(b_id, {}).get("score", 0))
	if a_score != b_score:
		return a_score > b_score
	return a_id < b_id


func _refresh_opening_hand() -> void:
	if node_index() != 0:
		return
	var deck: Dictionary = run.get("deck", {})
	var monsters: Array = _store_pile(deck, "monsters")
	var items: Array = _store_pile(deck, "items")
	run["opening_hand"] = {
		"monsters": monsters.slice(0, OPENING_HAND_MONSTERS),
		"items": items.slice(0, OPENING_HAND_ITEMS),
	}


func nodes() -> Array:
	var result: Array = []
	for act in campaign.get("regions", []):
		for node in act.get("nodes", []):
			result.append(node)
	return result


func current_node() -> Dictionary:
	var all := nodes()
	var index := int(run.get("node", 0))
	if index < 0 or index >= all.size():
		return {}
	return _encounters().resolve_node(all[index])


func current_act() -> Dictionary:
	var index := int(run.get("node", 0))
	for act in campaign.get("regions", []):
		var count: int = act.get("nodes", []).size()
		if index < count:
			return act
		index -= count
	return {}


## Normalize JSON numeric/string card ids to the string keys used in cards.
static func card_id(value: Variant) -> String:
	return str(int(value)) if value is float or value is int else str(value)



## Shared campaign battle seed so the session, battle scene and simulator
## always replay the same enemy roster and shuffle for a node.
static func battle_seed(seed_value: int, node_index: int) -> int:
	return seed_value + node_index * BATTLE_SEED_STRIDE


## Seed, deck, scout and encounter selection live in CampaignEncounterBuilder.
## Helpers hold a strong session reference only while a call runs and are
## never cached, so the object graph stays acyclic (see ADR-0007).
func _encounters() -> CampaignEncounterBuilder:
	return CampaignEncounterBuilder.new(self)


func encounter(base: Dictionary) -> Dictionary:
	return _encounters().build_encounter(base)


## Visual scout for the route screen: up to three distinct cards from the exact
## seeded enemy deck (two creatures plus one item, or three when there are no
## items). What is shown is what enters play.
func enemy_preview() -> Dictionary:
	return _encounters().enemy_preview()


## Read-only region boss dossier: every elite/boss node with each authored
## random variant, its power, hint, deck shape and key cards.
func boss_dossier() -> Array:
	return CampaignBossDossier.new(campaign, cards).build_regions()


## Equip and armor only make sense on a monster of a matching faction (or any
## monster for neutral "all" items); consume cards are cast by any faction.
static func item_fits_kinds(card: Dictionary, kinds: Array) -> bool:
	return CampaignEncounterBuilder.item_fits_kinds(card, kinds)


## Public helper shared by encounters and encounter-legality tests.
func enemy_deck_for(node: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	return _encounters().enemy_deck_for(node, rng)


## True when a victory at node_index opens an inter-act camp.
func camp_after_node(node_index: int) -> bool:
	var offset := 0
	var regions: Array = campaign.get("regions", [])
	for index in range(regions.size()):
		if index > 0 and offset == node_index:
			return true
		var region: Dictionary = regions[index]
		offset += region.get("nodes", []).size()
	return false


## True when the current node starts a later act, where a camp follows the
## victory recruit. Camps do not consume a node.
func camp_due_after_reward() -> bool:
	return camp_after_node(int(run.get("node", 0)))


func _finish_reward() -> void:
	run["draft"] = []
	run["draft_faction"] = ""
	run["draft_source"] = ""
	run["remove_source"] = ""
	run["camp_rest_left"] = 0
	run["phase"] = "camp" if camp_due_after_reward() else "route"
	_save()


## Skip the current reward draft without taking a card.
func decline_reward() -> void:
	if phase() != "draft":
		return
	_log_draft_skip()
	_finish_reward()


## Reopen the draft for one extra reward pick (balance probes/tests).
func open_bonus_draft() -> bool:
	if phase() not in ["route", "camp"]:
		return false
	run["draft"] = []
	run["draft_faction"] = ""
	run["draft_source"] = ""
	run["phase"] = "draft"
	_save()
	return true


func _apply_boon(boon_id: String, amount: int) -> void:
	if not (run.get("boons") is Dictionary):
		run["boons"] = _default_boons()
	var boons: Dictionary = run.boons
	boons[boon_id] = maxi(0, int(boons.get(boon_id, 0)) + amount)


func _finish_camp(option: String) -> void:
	var detail := ""
	if option == CAMP_OPTION_CRYSTAL:
		detail = "+1 starting crystal"
	elif option == CAMP_OPTION_REST:
		var removed := maxi(0, int(run.get("camp_removed", 0)))
		detail = "removed %d card%s" % [removed, "" if removed == 1 else "s"]
	log_run_event({
		"event": "camp",
		"node": _reward_node(),
		"act": str(current_act().get("id", "")),
		"option": option,
		"detail": detail,
	})
	run["draft"] = []
	run["draft_faction"] = ""
	run["draft_source"] = ""
	run["remove_source"] = ""
	run["camp_rest_left"] = 0
	run["camp_removed"] = 0
	run["phase"] = "route"
	_save()


## Camp choices: rest removes camp_rest_removals() cards, recruit opens a
## bonus draft, and crystal adds one starting crystal to every later battle.
func choose_camp_option(option: String) -> void:
	if phase() != "camp" or option not in CAMP_OPTIONS:
		return
	match option:
		CAMP_OPTION_REST:
			run["remove_source"] = "camp"
			run["camp_rest_left"] = camp_rest_removals()
			run["camp_removed"] = 0
			run["phase"] = "remove"
			_save()
		CAMP_OPTION_RECRUIT:
			run["draft"] = []
			run["draft_faction"] = ""
			run["draft_source"] = "camp"
			run["phase"] = "draft"
			_save()
		CAMP_OPTION_CRYSTAL:
			_apply_boon(BOON_START_CRYSTALS, 1)
			_finish_camp(CAMP_OPTION_CRYSTAL)


func finish_battle(won: bool, rounds: int = 0) -> void:
	if run.is_empty() or phase() in ["failed", "complete", "faction", "build", "deck"]:
		return
	battle_active = false
	return_to_route = true
	var node_index := int(run.get("node", 0))
	var node := current_node()
	var battle_rounds := maxi(0, rounds)
	run["rounds"] = maxi(0, int(run.get("rounds", 0))) + battle_rounds
	log_run_event({
		"event": "battle",
		"node": node_index,
		"node_id": str(node.get("id", "")),
		"title": str(node.get("name", "")),
		"node_type": str(node.get("type", "")),
		"won": won,
		"rounds": battle_rounds,
	})
	if not won:
		run["phase"] = "failed"
		_record_failed_run()
		_save()
		return
	run["node"] = node_index + 1
	run["reward_node"] = node_index
	run["draft"] = []
	run["draft_faction"] = ""
	run["draft_source"] = ""
	if int(run.node) >= nodes().size():
		run["phase"] = "complete"
		_save()
		# Never mark the run recorded unless the profile write succeeds.
		if _record_profile_clear():
			_save()
		log_run_event({
			"event": "run_clear",
			"nodes": int(run.node),
			"rounds": int(run.get("rounds", 0)),
		})
	else:
		run["phase"] = "draft"
		_flush_pending_rounds()
		_save()


func _pending_rounds() -> int:
	var total := maxi(0, int(run.get("rounds", 0)))
	var recorded := clampi(int(run.get("rounds_recorded", 0)), 0, total)
	return total - recorded


func _mark_rounds_recorded() -> void:
	run["rounds_recorded"] = maxi(0, int(run.get("rounds", 0)))


## Add any finished-battle rounds not yet counted in the profile total. The run
## keeps the pending amount until a profile write succeeds.
func _flush_pending_rounds() -> bool:
	var pending := _pending_rounds()
	if pending <= 0:
		return true
	var updated := _updated_profile()
	updated["total_rounds"] = maxi(0, int(updated.get("total_rounds", 0))) + pending
	if not _commit_profile(updated):
		return false
	_mark_rounds_recorded()
	return true


func _record_failed_run() -> bool:
	if faction_id().is_empty():
		return false
	var updated := _updated_profile()
	_record_run_history(updated, RUN_RESULT_FAILED)
	updated["defeats"] = maxi(0, int(updated.get("defeats", 0))) + 1
	updated["total_rounds"] = maxi(0, int(updated.get("total_rounds", 0))) + _pending_rounds()
	if not _commit_profile(updated):
		return false
	_mark_rounds_recorded()
	return true


## Record one completed run in the persistent profile and unlock the next tier.
func _record_profile_clear() -> bool:
	if bool(run.get("profile_recorded", false)):
		return false
	var updated := _updated_profile()
	var tier := selected_tier()
	updated["clears"] = maxi(0, int(updated.get("clears", 0))) + 1
	updated["best_tier_cleared"] = maxi(int(updated.get("best_tier_cleared", -1)), tier)
	updated["highest_tier_unlocked"] = maxi(
		int(updated.get("highest_tier_unlocked", DEFAULT_TIER)),
		mini(tier_count(), tier + 1)
	)
	updated["total_rounds"] = maxi(0, int(updated.get("total_rounds", 0))) + _pending_rounds()
	_record_run_history(updated, RUN_RESULT_WON)
	if not _commit_profile(updated):
		return false
	_mark_rounds_recorded()
	run["profile_recorded"] = true
	return true


func _record_run_history(updated: Dictionary, result: String) -> void:
	var raw = updated.get("run_history", [])
	var history: Array = raw.duplicate(true) if raw is Array else []
	var entry := _make_run_history_entry(result)
	var replaced := false
	for i in range(history.size()):
		if history[i] is Dictionary and _same_run_history_entry(history[i], entry):
			history[i] = entry
			replaced = true
			break
	if not replaced:
		history.push_front(entry)
	if history.size() > MAX_RUN_HISTORY:
		history.resize(MAX_RUN_HISTORY)
	updated["run_history"] = history


func _make_run_history_entry(result: String) -> Dictionary:
	var all := nodes()
	var total := all.size()
	var cleared := clampi(int(run.get("node", 0)), 0, total)
	var last_node := ""
	var last_node_name := ""
	if total > 0:
		var last_index := clampi(int(run.get("node", 0)), 0, total - 1)
		var node: Dictionary = all[last_index] if all[last_index] is Dictionary else {}
		last_node = str(node.get("id", ""))
		last_node_name = str(node.get("name", last_node))
	return {
		"run_seed": maxi(0, run_seed()),
		"faction": faction_id(),
		"secondary_faction": secondary_faction_id(),
		"opening": opening_mode(),
		"tier": selected_tier(),
		"result": result,
		"cleared_nodes": cleared,
		"total_nodes": total,
		"last_node": last_node,
		"last_node_name": last_node_name,
		"rounds": maxi(0, int(run.get("rounds", 0))),
		"ended_at": Time.get_datetime_string_from_system(true),
	}


func _same_run_history_entry(left: Dictionary, right: Dictionary) -> bool:
	return (
		int(left.get("run_seed", 0)) == int(right.get("run_seed", 0))
		and str(left.get("faction", "")) == str(right.get("faction", ""))
		and str(left.get("secondary_faction", "")) == str(right.get("secondary_faction", ""))
	)


## A lost encounter keeps the run at the same node so it can be tried again.
func retry_current() -> void:
	if phase() != "failed":
		return
	run["phase"] = "route"
	battle_active = false
	return_to_route = false
	_save()
	var node := current_node()
	log_run_event({
		"event": "retry",
		"node": node_index(),
		"node_id": str(node.get("id", "")),
		"title": str(node.get("name", "")),
		"node_type": str(node.get("type", "")),
	})


func choose_recruit(id: String) -> void:
	if phase() != "draft":
		return
	if id.is_empty():
		skip_recruit()
		return
	if id not in run.get("draft", []) or not cards.has(id):
		return
	var pile := "monsters" if cards[id].get("type") == "monster" else "items"
	var added: bool = can_add_recruit(id)
	if opening_mode() == OPENING_PACK:
		run.reserve[pile].append(id)
	elif added:
		run.deck[pile].append(id)
	var source := _reward_source()
	if added:
		log_run_event({
			"event": "recruit",
			"node": _reward_node(),
			"card": id,
			"card_name": str(cards[id].get("name", id)),
			"source": source,
		})
	if source == "camp":
		_finish_camp(CAMP_OPTION_RECRUIT)
	else:
		_finish_reward()
	discover_card(id)


## Skipping a recruit declines the reward without changing the deck; deck
## changes happen in the route deck editor. A camp bonus draft backs out to
## the camp choices without taking a card.
func skip_recruit() -> void:
	if phase() != "draft":
		return
	if draft_source() == "camp":
		run["draft"] = []
		run["draft_faction"] = ""
		run["draft_source"] = ""
		run["phase"] = "camp"
		_save()
		return
	_log_draft_skip()
	_finish_reward()


func remove_card(card_id: String) -> void:
	if phase() != "remove":
		return
	var deck: Dictionary = run.get("deck", {}) if run.get("deck") is Dictionary else {}
	var deck_monsters: Array = _store_pile(deck, "monsters")
	var keeps_last_monster := deck_monsters.size() <= 1 and card_id in deck_monsters
	var removed := false
	if not keeps_last_monster:
		removed = _remove_from_store(deck, card_id)
	if not removed and opening_mode() == OPENING_PACK:
		removed = _remove_from_store(run.get("reserve", {}), card_id)
	if not removed:
		return
	_refresh_opening_hand()
	var source := _reward_source()
	log_run_event({
		"event": "remove",
		"node": _reward_node(),
		"card": card_id,
		"card_name": str(cards.get(card_id, {}).get("name", card_id)),
		"source": source,
	})
	if source == "camp":
		run["camp_removed"] = int(run.get("camp_removed", 0)) + 1
		var remaining := maxi(0, int(run.get("camp_rest_left", 0)) - 1)
		run["camp_rest_left"] = remaining
		if remaining > 0 and collection_card_count() > 0:
			_save()
			return
		_finish_camp(CAMP_OPTION_REST)
		return
	_finish_reward()


func _remove_from_store(store: Variant, card_id: String) -> bool:
	if not (store is Dictionary):
		return false
	for pile in ["monsters", "items"]:
		var pile_cards: Array = _store_pile(store, pile)
		var index := _find_card_index(pile_cards, card_id)
		if index < 0:
			continue
		pile_cards.remove_at(index)
		return true
	return false


func cancel_remove() -> void:
	if phase() != "remove":
		return
	if remove_source() == "camp":
		if camp_rest_touched():
			_finish_camp(CAMP_OPTION_REST)
			return
		run["remove_source"] = ""
		run["camp_rest_left"] = 0
		run["camp_removed"] = 0
		run["phase"] = "camp"
		_save()
		return
	_finish_reward()
