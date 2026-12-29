extends Node
## TFGameState: Central runtime and persistent progression state for TinkerForge 3D.

signal state_changed
signal coins_changed(new_amount: int)
signal phase_changed(new_phase: int)
signal level_completed(level_id: String, stars: int, reward_coins: int)
signal theme_changed(is_dark: bool)

enum AppScreen { TITLE, PLAYING, WORKSHOP, DAILY, SALVAGE_RUSH, PHOTO_MODE }
enum RelicPhase { INSPECT_DISASSEMBLE, RESTORE_SOLVE, REASSEMBLE, TEST_RUN, COMPLETE }

const MAX_COINS: int = 999999999
const OFFLINE_CAP_SECONDS: int = 28800 # 8 hours max passive coins

const DEFAULT_SETTINGS := {
	"music_volume": 0.65,
	"sfx_volume": 0.85,
	"haptics_enabled": true,
	"dark_ui": false,
	"quality_tier": "auto",
	"fps_cap": 60,
	"reduced_motion": false,
	"show_hints": true,
	"onboarding_done": false,
	"child_safe_mode": true,
	"ump_consent_status": "unknown",
	"age_under_18": false
}

const TOOL_UPGRADE_COSTS := {
	"magnetic_wrench": [0, 180, 420, 850, 1500],
	"ultrasonic_brush": [0, 200, 480, 950, 1650],
	"precision_driver": [0, 220, 520, 1050, 1800]
}

const SKIN_COSTS := {
	"walnut": 0,
	"blueprint_slate": 450,
	"marble": 900,
	"copper_forge": 1400
}

const TERRACE_COSTS := [0, 350, 750, 1300]

var current_screen: int = AppScreen.TITLE
var current_phase: int = RelicPhase.INSPECT_DISASSEMBLE
var current_level_id: String = "ch1_01_pocket_watch"
var current_chapter: int = 1
var is_daily_mode: bool = false
var is_salvage_rush: bool = false
var active_daily_seed: int = 0

var coins: int = 150
var hints: int = 3
var completed_levels: Dictionary = {} # level_id -> { "stars": int, "best_time": float, "faults": int }
var tool_levels: Dictionary = {
	"magnetic_wrench": 1,
	"ultrasonic_brush": 1,
	"precision_driver": 1
}
var unlocked_terraces: int = 1
var unlocked_skins: Array[String] = ["walnut"]
var active_skin: String = "walnut"
var settings: Dictionary = {}

# Monetization & compliance state
var remove_ads: bool = false
var vip_pass_active: bool = false
var vip_pass_expires_unix: int = 0
var last_offline_claim_unix: int = 0
var clock_high_water_unix: int = 0
var daily_claimed_dates: Array[String] = []
var daily_chest_progress: int = 0
var pending_purchases: Dictionary = {} # product_id -> { "token": String, "unix": int }
var granted_purchase_tokens: Dictionary = {} # token -> product_id
var levels_completed_since_interstitial: int = 0
var total_levels_completed_count: int = 0
var last_interstitial_unix: int = 0

var release_config: Dictionary = {}


func _ready() -> void:
	settings = DEFAULT_SETTINGS.duplicate(true)
	_load_release_config()
	var now: int = _get_unix_now()
	if clock_high_water_unix == 0:
		clock_high_water_unix = now
	if last_offline_claim_unix == 0:
		last_offline_claim_unix = now
	call_deferred("_deferred_initial_load")


func _deferred_initial_load() -> void:
	if has_node("/root/TFSaveManager"):
		var sm = get_node("/root/TFSaveManager")
		sm.load_game()
	if has_node("/root/TFQualityManager"):
		get_node("/root/TFQualityManager").apply_settings_tier()


func _load_release_config() -> void:
	var cfg_path: String = "res://config/release_config.json"
	if not FileAccess.file_exists(cfg_path):
		return
	var f := FileAccess.open(cfg_path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		release_config = parsed


func _get_unix_now() -> int:
	return int(Time.get_unix_time_from_system())


func update_clock_high_water(now_unix: int = -1) -> int:
	var ts: int = now_unix if now_unix >= 0 else _get_unix_now()
	if ts > clock_high_water_unix:
		clock_high_water_unix = ts
	return clock_high_water_unix


func add_coins(amount: int) -> int:
	if amount <= 0:
		return coins
	coins = mini(MAX_COINS, coins + amount)
	coins_changed.emit(coins)
	state_changed.emit()
	return coins


func spend_coins(amount: int) -> bool:
	if amount < 0:
		return false
	if amount == 0:
		return true
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	state_changed.emit()
	return true


func add_hints(amount: int) -> void:
	if amount <= 0:
		return
	hints = mini(999, hints + amount)
	state_changed.emit()


func use_hint() -> bool:
	if hints <= 0:
		return false
	hints -= 1
	state_changed.emit()
	return true


func set_phase(new_phase: int) -> void:
	current_phase = new_phase
	phase_changed.emit(new_phase)


func get_total_stars() -> int:
	var total: int = 0
	for k in completed_levels.keys():
		var rec = completed_levels[k]
		if typeof(rec) == TYPE_DICTIONARY:
			total += int(rec.get("stars", 0))
	return total


func get_completed_count() -> int:
	return completed_levels.size()


func get_passive_coins_per_hour() -> int:
	var stars: int = get_total_stars()
	var base: int = 20 + stars * 14
	var terrace_bonus: int = (unlocked_terraces - 1) * 35
	var vip_mult: int = 2 if vip_pass_active else 1
	return (base + terrace_bonus) * vip_mult


func calculate_offline_coins(now_unix: int = -1) -> int:
	var raw_now: int = now_unix if now_unix >= 0 else _get_unix_now()
	# Time-tamper clamping: reject backward clock manipulation
	if raw_now < clock_high_water_unix:
		return 0
	if last_offline_claim_unix <= 0:
		return 0
	var elapsed: int = clampi(raw_now - last_offline_claim_unix, 0, OFFLINE_CAP_SECONDS)
	if elapsed < 60:
		return 0
	var per_hour: int = get_passive_coins_per_hour()
	return int(floor(float(per_hour) * float(elapsed) / 3600.0))


func claim_offline_coins(mult: int = 1, now_unix: int = -1) -> int:
	var raw_now: int = now_unix if now_unix >= 0 else _get_unix_now()
	var safe_now: int = maxi(raw_now, clock_high_water_unix)
	var earned: int = calculate_offline_coins(safe_now) * clampi(mult, 1, 2)
	last_offline_claim_unix = safe_now
	clock_high_water_unix = safe_now
	if earned > 0:
		add_coins(earned)
	save_now()
	return earned


func record_level_completion(level_id: String, stars: int, clear_time: float, faults: int, reward_coins: int) -> void:
	var clamped_stars: int = clampi(stars, 1, 3)
	var prev: Dictionary = completed_levels.get(level_id, {})
	var best_stars: int = maxi(int(prev.get("stars", 0)), clamped_stars)
	var best_time: float = clear_time
	if prev.has("best_time"):
		best_time = minf(float(prev.get("best_time", clear_time)), clear_time)
	var best_faults: int = faults
	if prev.has("faults"):
		best_faults = mini(int(prev.get("faults", faults)), faults)
	completed_levels[level_id] = {
		"stars": best_stars,
		"best_time": best_time,
		"faults": best_faults
	}
	levels_completed_since_interstitial += 1
	total_levels_completed_count += 1
	add_coins(reward_coins)
	if has_node("/root/TFDifficultyAdapter"):
		get_node("/root/TFDifficultyAdapter").record_success(level_id)
	level_completed.emit(level_id, clamped_stars, reward_coins)
	save_now()


func get_tool_upgrade_cost(tool_id: String) -> int:
	var lv: int = int(tool_levels.get(tool_id, 1))
	var costs: Array = TOOL_UPGRADE_COSTS.get(tool_id, [])
	if lv >= costs.size():
		return -1
	return int(costs[lv])


func upgrade_tool(tool_id: String) -> bool:
	var cost: int = get_tool_upgrade_cost(tool_id)
	if cost < 0:
		return false
	if not spend_coins(cost):
		return false
	tool_levels[tool_id] = int(tool_levels.get(tool_id, 1)) + 1
	save_now()
	return true


func unlock_skin(skin_id: String) -> bool:
	if unlocked_skins.has(skin_id):
		active_skin = skin_id
		save_now()
		return true
	var cost: int = int(SKIN_COSTS.get(skin_id, 99999))
	if not spend_coins(cost):
		return false
	unlocked_skins.append(skin_id)
	active_skin = skin_id
	save_now()
	return true


func unlock_next_terrace() -> bool:
	if unlocked_terraces >= TERRACE_COSTS.size():
		return false
	var cost: int = int(TERRACE_COSTS[unlocked_terraces])
	if not spend_coins(cost):
		return false
	unlocked_terraces += 1
	save_now()
	return true


func get_today_key() -> String:
	var d: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.get("year", 2026)), int(d.get("month", 1)), int(d.get("day", 1))]


func get_daily_seed(date_key: String = "") -> int:
	var k: String = date_key if not date_key.is_empty() else get_today_key()
	var h: int = 2166136261
	for i in k.length():
		h = ((h ^ k.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return h


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if key == "dark_ui":
		theme_changed.emit(bool(value))
	elif key == "quality_tier" or key == "fps_cap":
		if has_node("/root/TFQualityManager"):
			get_node("/root/TFQualityManager").apply_settings_tier()
	elif key == "music_volume" or key == "sfx_volume":
		if has_node("/root/TFAudioManager"):
			get_node("/root/TFAudioManager").apply_volumes()
	save_now()


func get_setting(key: String, fallback: Variant = null) -> Variant:
	return settings.get(key, DEFAULT_SETTINGS.get(key, fallback))


func is_level_unlocked(level_index: int) -> bool:
	if level_index <= 0:
		return true
	# Sequential unlock: or unlock if previous chapter has at least 4 relics restored
	return level_index <= get_completed_count() + 1


func to_save_dict() -> Dictionary:
	update_clock_high_water()
	return {
		"schema_version": 1,
		"game_id": "tinkerforge3d",
		"coins": coins,
		"hints": hints,
		"completed_levels": completed_levels,
		"tool_levels": tool_levels,
		"unlocked_terraces": unlocked_terraces,
		"unlocked_skins": unlocked_skins,
		"active_skin": active_skin,
		"settings": settings,
		"remove_ads": remove_ads,
		"vip_pass_active": vip_pass_active,
		"vip_pass_expires_unix": vip_pass_expires_unix,
		"last_offline_claim_unix": last_offline_claim_unix,
		"clock_high_water_unix": clock_high_water_unix,
		"daily_claimed_dates": daily_claimed_dates,
		"daily_chest_progress": daily_chest_progress,
		"pending_purchases": pending_purchases,
		"granted_purchase_tokens": granted_purchase_tokens,
		"levels_completed_since_interstitial": levels_completed_since_interstitial,
		"total_levels_completed_count": total_levels_completed_count,
		"last_interstitial_unix": last_interstitial_unix
	}


func from_save_dict(data: Dictionary) -> void:
	if data.get("game_id", "") != "tinkerforge3d":
		return
	coins = clampi(int(data.get("coins", 150)), 0, MAX_COINS)
	hints = clampi(int(data.get("hints", 3)), 0, 999)
	if typeof(data.get("completed_levels")) == TYPE_DICTIONARY:
		completed_levels = data["completed_levels"].duplicate(true)
	if typeof(data.get("tool_levels")) == TYPE_DICTIONARY:
		for k in tool_levels.keys():
			tool_levels[k] = clampi(int(data["tool_levels"].get(k, 1)), 1, 5)
	unlocked_terraces = clampi(int(data.get("unlocked_terraces", 1)), 1, TERRACE_COSTS.size())
	if typeof(data.get("unlocked_skins")) == TYPE_ARRAY:
		unlocked_skins.clear()
		for s in data["unlocked_skins"]:
			unlocked_skins.append(str(s))
		if not unlocked_skins.has("walnut"):
			unlocked_skins.append("walnut")
	active_skin = str(data.get("active_skin", "walnut"))
	if not unlocked_skins.has(active_skin):
		active_skin = "walnut"
	settings = DEFAULT_SETTINGS.duplicate(true)
	if typeof(data.get("settings")) == TYPE_DICTIONARY:
		for k in data["settings"].keys():
			settings[k] = data["settings"][k]
	remove_ads = bool(data.get("remove_ads", false))
	vip_pass_active = bool(data.get("vip_pass_active", false))
	vip_pass_expires_unix = int(data.get("vip_pass_expires_unix", 0))
	var now: int = _get_unix_now()
	clock_high_water_unix = maxi(now, int(data.get("clock_high_water_unix", now)))
	last_offline_claim_unix = clampi(int(data.get("last_offline_claim_unix", now)), 0, clock_high_water_unix)
	if typeof(data.get("daily_claimed_dates")) == TYPE_ARRAY:
		daily_claimed_dates.clear()
		for d in data["daily_claimed_dates"]:
			daily_claimed_dates.append(str(d))
	daily_chest_progress = clampi(int(data.get("daily_chest_progress", 0)), 0, 30)
	if typeof(data.get("pending_purchases")) == TYPE_DICTIONARY:
		pending_purchases = data["pending_purchases"].duplicate(true)
	if typeof(data.get("granted_purchase_tokens")) == TYPE_DICTIONARY:
		granted_purchase_tokens = data["granted_purchase_tokens"].duplicate(true)
	levels_completed_since_interstitial = maxi(0, int(data.get("levels_completed_since_interstitial", 0)))
	total_levels_completed_count = maxi(0, int(data.get("total_levels_completed_count", completed_levels.size())))
	last_interstitial_unix = maxi(0, int(data.get("last_interstitial_unix", 0)))
	state_changed.emit()


func save_now() -> void:
	if has_node("/root/TFSaveManager"):
		get_node("/root/TFSaveManager").save_game()
