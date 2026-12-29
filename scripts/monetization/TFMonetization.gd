extends Node
## TFMonetization: Coordinates AdService, BillingService, caps, UMP consent, and idempotent grants.

signal monetization_notice(message: String)
signal purchase_resolved(product_id: String, state: String)

var ads: AdService
var billing: BillingService

var _disabled_until_completed: int = 3
var _min_levels_between: int = 2
var _min_cooldown_sec: int = 150


func _ready() -> void:
	ads = AdService.new()
	billing = BillingService.new()
	call_deferred("_deferred_init")


func _deferred_init() -> void:
	var cfg: Dictionary = {}
	if has_node("/root/TFGameState"):
		var gs = get_node("/root/TFGameState")
		cfg = gs.release_config
		var rules: Dictionary = cfg.get("admob", {}).get("interstitial_rules", {})
		_disabled_until_completed = int(rules.get("disabled_until_level_completed", 3))
		_min_levels_between = int(rules.get("min_levels_between", 2))
		_min_cooldown_sec = int(rules.get("min_cooldown_seconds", 150))
		billing.sync_state(gs.pending_purchases, gs.granted_purchase_tokens)
	ads.initialize(cfg)
	billing.initialize(cfg)


func can_show_interstitial(now_unix: int = -1) -> bool:
	if not has_node("/root/TFGameState"):
		return false
	var gs = get_node("/root/TFGameState")
	if gs.remove_ads:
		return false
	# Day-1 retention shield: OFF for first 3 completed levels
	if gs.total_levels_completed_count < _disabled_until_completed:
		return false
	if gs.levels_completed_since_interstitial < _min_levels_between:
		return false
	var ts: int = now_unix if now_unix >= 0 else int(Time.get_unix_time_from_system())
	if ts - gs.last_interstitial_unix < _min_cooldown_sec:
		return false
	return true


func maybe_show_interstitial(now_unix: int = -1) -> bool:
	if not can_show_interstitial(now_unix):
		return false
	var shown: bool = ads.show_interstitial()
	if shown and has_node("/root/TFGameState"):
		var gs = get_node("/root/TFGameState")
		var ts: int = now_unix if now_unix >= 0 else int(Time.get_unix_time_from_system())
		gs.levels_completed_since_interstitial = 0
		gs.last_interstitial_unix = ts
		gs.save_now()
		if has_node("/root/TFAnalytics"):
			get_node("/root/TFAnalytics").log_event("ad_interstitial_shown")
	return shown


func show_rewarded_for(placement: String) -> bool:
	var ok: bool = ads.show_rewarded(placement)
	if has_node("/root/TFAnalytics"):
		get_node("/root/TFAnalytics").log_event("ad_rewarded", {"placement": placement, "ok": ok})
	if not ok:
		monetization_notice.emit("No ad available right now. You can continue playing offline!")
	return ok


func request_purchase(product_id: String, mock_outcome: String = "PURCHASED", mock_token: String = "") -> Dictionary:
	var res: Dictionary = billing.start_purchase(product_id, mock_outcome, mock_token)
	var state: String = str(res.get("state", "FAILED"))
	var token: String = str(res.get("token", ""))
	if has_node("/root/TFGameState"):
		var gs = get_node("/root/TFGameState")
		match state:
			"PENDING":
				gs.pending_purchases[product_id] = {"token": token, "unix": int(Time.get_unix_time_from_system())}
				gs.save_now()
				monetization_notice.emit("Payment pending confirmation (UPI/bank). Items unlock once cleared.")
			"PURCHASED":
				handle_purchased_event(product_id, token)
			"CANCELLED":
				monetization_notice.emit("Purchase cancelled.")
			"FAILED":
				monetization_notice.emit("Store unavailable. Please try again later.")
	purchase_resolved.emit(product_id, state)
	return res


## Idempotent grant persisted locally BEFORE acknowledging or consuming.
func handle_purchased_event(product_id: String, token: String) -> bool:
	if not has_node("/root/TFGameState"):
		return false
	var gs = get_node("/root/TFGameState")
	if token.is_empty():
		return false
	# Idempotency guard: already granted this exact token
	if gs.granted_purchase_tokens.has(token):
		return false
	if not billing.verify_purchase_token_stub(product_id, token):
		return false

	var info: Dictionary = billing.get_product_info(product_id)
	var grants: Dictionary = info.get("grants", {})

	if bool(grants.get("remove_ads", false)):
		gs.remove_ads = true
	if grants.has("coins"):
		gs.add_coins(int(grants["coins"]))
	if grants.has("hints"):
		gs.add_hints(int(grants["hints"]))
	if grants.has("skin"):
		var s: String = str(grants["skin"])
		if not gs.unlocked_skins.has(s):
			gs.unlocked_skins.append(s)
	if grants.has("vip_skin"):
		var vs: String = str(grants["vip_skin"])
		if not gs.unlocked_skins.has(vs):
			gs.unlocked_skins.append(vs)
		gs.vip_pass_active = true
		gs.vip_pass_expires_unix = int(Time.get_unix_time_from_system()) + 30 * 86400

	gs.pending_purchases.erase(product_id)
	gs.granted_purchase_tokens[token] = product_id
	billing.sync_state(gs.pending_purchases, gs.granted_purchase_tokens)
	gs.save_now() # Persist BEFORE ack/consume!
	billing.finalize_after_persist(product_id, token)
	monetization_notice.emit("Unlocked: %s" % product_id.replace("_", " ").capitalize())
	return true


func open_consent_settings() -> String:
	var status: String = ads.request_ump_consent(true)
	if has_node("/root/TFGameState"):
		get_node("/root/TFGameState").set_setting("ump_consent_status", status)
	monetization_notice.emit("Privacy & ad consent preference updated (%s)." % status)
	return status


func restore_purchases() -> Array[String]:
	var restored: Array[String] = billing.restore_purchases()
	monetization_notice.emit("Restored %d purchase(s)." % restored.size())
	return restored
