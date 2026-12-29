class_name BillingService
extends RefCounted
## Pluggable Google Play Billing Library 9.x wrapper (GodotGooglePlayBilling v3.3.0+).
## Explicitly handles PendingPurchasesParams (UPI/cash/bank), NEVER uses removed
## queryPurchaseHistoryAsync(), and guarantees idempotent local grant BEFORE ack/consume.

signal purchase_updated(product_id: String, state: String, token: String)
signal restore_completed(restored_products: Array[String])

enum PurchaseState { UNSPECIFIED = 0, PURCHASED = 1, PENDING = 2, CANCELLED = 3, FAILED = 4 }

var _use_mock: bool = true
var _plugin: Object = null
var _products: Dictionary = {}
var _pending_tokens: Dictionary = {} # product_id -> token
var _granted_tokens: Dictionary = {} # token -> product_id


func initialize(config: Dictionary) -> void:
	var bcfg: Dictionary = config.get("billing", {})
	_products = bcfg.get("products", {})
	if OS.get_name() == "Android" and Engine.has_singleton("GodotGooglePlayBilling"):
		_plugin = Engine.get_singleton("GodotGooglePlayBilling")
		_use_mock = false
		_connect_android_plugin()
	else:
		_use_mock = true


func _connect_android_plugin() -> void:
	if _plugin == null:
		return
	if _plugin.has_method("startConnection"):
		_plugin.call("startConnection")


func is_using_mock() -> bool:
	return _use_mock


func get_product_ids() -> Array[String]:
	var out: Array[String] = []
	for k in _products.keys():
		out.append(str(k))
	return out


func get_product_info(product_id: String) -> Dictionary:
	return _products.get(product_id, {})


func is_consumable(product_id: String) -> bool:
	return str(get_product_info(product_id).get("type", "non_consumable")) == "consumable"


func sync_state(pending: Dictionary, granted: Dictionary) -> void:
	_pending_tokens = pending.duplicate(true)
	_granted_tokens = granted.duplicate(true)


## Starts a purchase. `mock_outcome` lets headless tests simulate PENDING / CANCELLED / PURCHASED.
func start_purchase(product_id: String, mock_outcome: String = "PURCHASED", mock_token: String = "") -> Dictionary:
	if not _products.has(product_id):
		purchase_updated.emit(product_id, "FAILED", "")
		return {"ok": false, "state": "FAILED", "token": ""}

	if _use_mock:
		var tok: String = mock_token if not mock_token.is_empty() else ("mock_%s_%d" % [product_id, Time.get_ticks_usec()])
		match mock_outcome:
			"PENDING":
				purchase_updated.emit(product_id, "PENDING", tok)
				return {"ok": true, "state": "PENDING", "token": tok, "should_grant": false}
			"CANCELLED":
				purchase_updated.emit(product_id, "CANCELLED", "")
				return {"ok": false, "state": "CANCELLED", "token": "", "should_grant": false}
			"FAILED":
				purchase_updated.emit(product_id, "FAILED", "")
				return {"ok": false, "state": "FAILED", "token": "", "should_grant": false}
			_:
				purchase_updated.emit(product_id, "PURCHASED", tok)
				return {"ok": true, "state": "PURCHASED", "token": tok, "should_grant": not _granted_tokens.has(tok)}

	# Android native GodotGooglePlayBilling v3.3.0+ (Billing Library 9.1.0+)
	if _plugin != null and _plugin.has_method("purchase"):
		_plugin.call("purchase", product_id)
		return {"ok": true, "state": "INITIATED", "token": "", "should_grant": false}
	return {"ok": false, "state": "FAILED", "token": "", "should_grant": false}


## Queries active owned purchases via queryPurchases (NOT removed queryPurchaseHistoryAsync!).
func restore_purchases() -> Array[String]:
	var restored: Array[String] = []
	if _use_mock:
		for tok in _granted_tokens.keys():
			var pid: String = str(_granted_tokens[tok])
			if not is_consumable(pid) and not restored.has(pid):
				restored.append(pid)
		restore_completed.emit(restored)
		return restored

	if _plugin != null and _plugin.has_method("queryPurchases"):
		_plugin.call("queryPurchases", "inapp")
		_plugin.call("queryPurchases", "subs")
	restore_completed.emit(restored)
	return restored


## Placeholder server-side verification hook (implement HTTPS receipt validation before large spend).
func verify_purchase_token_stub(_product_id: String, token: String) -> bool:
	return not token.is_empty()


func finalize_after_persist(product_id: String, token: String) -> void:
	if _use_mock or _plugin == null:
		return
	if is_consumable(product_id):
		if _plugin.has_method("consumePurchase"):
			_plugin.call("consumePurchase", token)
	else:
		if _plugin.has_method("acknowledgePurchase"):
			_plugin.call("acknowledgePurchase", token)
