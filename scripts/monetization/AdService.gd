class_name AdService
extends RefCounted
## Pluggable AdMob + UMP consent wrapper with mock fallback for desktop/editor/tests.

signal consent_updated(status: String)
signal rewarded_result(ok: bool, placement: String)
signal interstitial_closed(shown: bool)

var _use_mock: bool = true
var _consent_status: String = "unknown"
var _admob_plugin: Object = null
var _child_safe: bool = true
var _under_18: bool = false
var _force_mock_offline_fail: bool = false
var _app_id: String = ""
var _rewarded_id: String = ""
var _interstitial_id: String = ""


func initialize(config: Dictionary) -> void:
	var admob_cfg: Dictionary = config.get("admob", {})
	var use_test: bool = bool(config.get("use_test_ad_ids", true))
	var ids: Dictionary = admob_cfg.get("test_ids" if use_test else "production_ids", {})
	_app_id = str(ids.get("app_id_android", ""))
	_rewarded_id = str(ids.get("rewarded_android", ""))
	_interstitial_id = str(ids.get("interstitial_android", ""))
	_child_safe = bool(admob_cfg.get("child_safe_non_personalized_default", true))
	_under_18 = bool(admob_cfg.get("dpdp_2025_under_18_safe_mode", true))

	# Never use empty production IDs silently — fall back to mock safely
	if _rewarded_id.is_empty() or _interstitial_id.is_empty():
		_use_mock = true
		return

	if OS.get_name() == "Android" and Engine.has_singleton("PoingGodotAdMob"):
		_admob_plugin = Engine.get_singleton("PoingGodotAdMob")
		_use_mock = false
	else:
		_use_mock = true


func set_mock_offline_fail(fail: bool) -> void:
	_force_mock_offline_fail = fail


func is_using_mock() -> bool:
	return _use_mock


func get_consent_status() -> String:
	return _consent_status


func get_ad_request_flags() -> Dictionary:
	# DPDP Act 2023 / DPDP Rules 2025 + child-safe defaults
	return {
		"non_personalized_only": _child_safe or _under_18 or _consent_status != "granted_personalized",
		"tag_for_under_age_of_consent": _under_18,
		"max_ad_content_rating": "G" if _under_18 else "PG"
	}


func request_ump_consent(show_form_if_required: bool = true) -> String:
	if _use_mock or _admob_plugin == null:
		# Mock GDPR/DPDP-safe non-personalized consent
		_consent_status = "granted_non_personalized" if show_form_if_required else _consent_status
		consent_updated.emit(_consent_status)
		return _consent_status
	# Real Poing AdMob v5 UMP flow is invoked via plugin wrapper nodes when installed on Android.
	_consent_status = "pending_ump"
	consent_updated.emit(_consent_status)
	return _consent_status


func set_under_18_safe_mode(enabled: bool) -> void:
	_under_18 = enabled


func show_rewarded(placement: String) -> bool:
	if _force_mock_offline_fail:
		rewarded_result.emit(false, placement)
		return false
	if _use_mock:
		rewarded_result.emit(true, placement)
		return true
	# Native Android trigger delegated to Poing AdMob singleton when wired
	rewarded_result.emit(false, placement)
	return false


func show_interstitial() -> bool:
	if _force_mock_offline_fail:
		interstitial_closed.emit(false)
		return false
	if _use_mock:
		interstitial_closed.emit(true)
		return true
	interstitial_closed.emit(false)
	return false
