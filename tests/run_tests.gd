extends SceneTree
## Unit & Regression Test Suite for TinkerForge 3D.
## Run: godot_console --headless --path . --script tests/run_tests.gd

const TFPuzzleLogic = preload("res://scripts/gameplay/TFPuzzleLogic.gd")
const TFQualityManagerScript = preload("res://scripts/core/TFQualityManager.gd")
const AdServiceScript = preload("res://scripts/monetization/AdService.gd")
const BillingServiceScript = preload("res://scripts/monetization/BillingService.gd")
const TFSaveManagerScript = preload("res://scripts/core/TFSaveManager.gd")
const TFGameStateScript = preload("res://scripts/core/TFGameState.gd")
const TFDifficultyAdapterScript = preload("res://scripts/core/TFDifficultyAdapter.gd")

var _pass_count: int = 0
var _fail_count: int = 0


func _assert(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		_pass_count += 1
	else:
		_fail_count += 1
		printerr("FAIL: %s %s" % [name, detail])


func _init() -> void:
	print("=== TINKERFORGE 3D UNIT & REGRESSION TESTS ===")
	_test_atomic_save_and_bak_recovery()
	_test_currency_and_clock_tamper_guards()
	_test_puzzle_solvers()
	_test_quality_tier_selection()
	_test_monetization_ads_and_pending_iap()
	_test_difficulty_adapter()

	print("RESULTS: %d passed, %d failed" % [_pass_count, _fail_count])
	quit(0 if _fail_count == 0 else 1)


func _test_atomic_save_and_bak_recovery() -> void:
	var sm = TFSaveManagerScript.new()
	var test_path: String = "user://tf_unit_test_save.json"
	var abs_p: String = ProjectSettings.globalize_path(test_path)
	var abs_b: String = ProjectSettings.globalize_path(test_path + ".bak")
	DirAccess.remove_absolute(abs_p)
	DirAccess.remove_absolute(abs_b)

	var d1 := {"game_id": "tinkerforge3d", "schema_version": 1, "coins": 321}
	var d2 := {"game_id": "tinkerforge3d", "schema_version": 1, "coins": 654}
	_assert(sm.write_atomic_dict(test_path, d1), "atomic_write_v1")
	_assert(sm.write_atomic_dict(test_path, d2), "atomic_write_v2_creates_bak")

	# Corrupt primary file intentionally!
	var cf := FileAccess.open(test_path, FileAccess.WRITE)
	cf.store_string("{CORRUPTED JSON!!!")
	cf.close()

	var rec: Dictionary = sm.read_with_recovery(test_path)
	_assert(bool(rec.get("ok", false)), "bak_recovery_ok")
	_assert(bool(rec.get("recovered", false)), "bak_recovery_flag_true")
	_assert(int(rec.get("data", {}).get("coins", 0)) == 321, "bak_recovery_restored_data", str(rec))

	DirAccess.remove_absolute(abs_p)
	DirAccess.remove_absolute(abs_b)
	sm.free()


func _test_currency_and_clock_tamper_guards() -> void:
	var gs = TFGameStateScript.new()
	gs.coins = 100
	_assert(not gs.spend_coins(-50), "negative_spend_rejected")
	_assert(not gs.spend_coins(999), "overspend_rejected")
	_assert(gs.spend_coins(40) and gs.coins == 60, "valid_spend_ok")
	gs.add_coins(999999999)
	_assert(gs.coins == gs.MAX_COINS, "overflow_clamped_to_max")

	# Offline coins cap (8h) & clock-tamper backward rejection
	gs.clock_high_water_unix = 100000
	gs.last_offline_claim_unix = 100000
	var backward: int = gs.calculate_offline_coins(90000)
	_assert(backward == 0, "backward_clock_tamper_returns_zero")
	var over_cap_100h: int = gs.calculate_offline_coins(100000 + 360000)
	var exact_cap_8h: int = gs.calculate_offline_coins(100000 + 28800)
	_assert(over_cap_100h == exact_cap_8h and exact_cap_8h > 0, "offline_coins_capped_at_8h")
	gs.free()


func _test_puzzle_solvers() -> void:
	# Gear ratios
	var g1 := TFPuzzleLogic.evaluate_gear_train(12, 24, false, 0.5, -1)
	_assert(bool(g1["solved"]), "gear_ratio_direct_valid")
	var g2 := TFPuzzleLogic.evaluate_gear_train(12, 24, true, 0.5, -1)
	_assert(not bool(g2["solved"]), "gear_ratio_wrong_dir_with_idler")
	var g3 := TFPuzzleLogic.evaluate_gear_train(16, 24, true, 0.667, 1)
	_assert(bool(g3["solved"]), "gear_ratio_idler_valid")

	# Circuit BFS
	var circ := {
		"w": 3, "h": 3, "start": [0, 0], "start_dir": 3, "goal": [2, 2], "goal_dir": 1,
		"hazards": [[0, 2]],
		"tiles": [
			{"t": "I"}, {"t": "L"}, {"t": "I"},
			{"t": "I"}, {"t": "L"}, {"t": "L"},
			{"t": "X"}, {"t": "I"}, {"t": "L"}
		]
	}
	_assert(bool(TFPuzzleLogic.evaluate_circuit(circ, [1, 2, 0, 0, 0, 2, 0, 1, 0])["solved"]), "circuit_valid_path")
	_assert(not bool(TFPuzzleLogic.evaluate_circuit(circ, [0, 2, 0, 0, 0, 2, 0, 1, 0])["solved"]), "circuit_broken_path")

	# Balance torque
	var bal := {"fixed_torque": -12, "tolerance": 0.0, "weights": [{"id": "w1", "mass": 4, "pos": 1}]}
	_assert(bool(TFPuzzleLogic.evaluate_balance(bal, {"w1": 3})["solved"]), "balance_exact_zero")
	_assert(not bool(TFPuzzleLogic.evaluate_balance(bal, {"w1": 2})["solved"]), "balance_unbalanced")

	# Tumbler
	var tum := {"steps": 8, "rings": [{"id": "a", "target": 2}, {"id": "b", "target": 5}]}
	_assert(bool(TFPuzzleLogic.evaluate_tumbler(tum, [2, 5])["solved"]), "tumbler_aligned")
	_assert(not bool(TFPuzzleLogic.evaluate_tumbler(tum, [2, 4])["solved"]), "tumbler_misaligned")

	# DAG cycle detection
	var cyclic := [
		{"id": "a", "depends_on": ["b"]},
		{"id": "b", "depends_on": ["a"]}
	]
	_assert(not bool(TFPuzzleLogic.validate_dag(cyclic)["ok"]), "dag_cycle_rejected")


func _test_quality_tier_selection() -> void:
	_assert(TFQualityManagerScript.choose_tier_for_specs("gl_compatibility", 2048, true, 16.0) == TFQualityManagerScript.Tier.LOW, "quality_2gb_gles3_low")
	_assert(TFQualityManagerScript.choose_tier_for_specs("mobile", 4096, true, 16.0) == TFQualityManagerScript.Tier.MEDIUM, "quality_4gb_mobile_medium")
	_assert(TFQualityManagerScript.choose_tier_for_specs("mobile", 8192, true, 8.3) == TFQualityManagerScript.Tier.HIGH, "quality_8gb_120hz_high")
	_assert(TFQualityManagerScript.choose_tier_for_specs("mobile", 8192, true, 32.0) == TFQualityManagerScript.Tier.LOW, "quality_slow_frame_drops_to_low")


func _test_monetization_ads_and_pending_iap() -> void:
	var cfg := {
		"use_test_ad_ids": true,
		"admob": {
			"test_ids": {
				"app_id_android": "ca-app-pub-3940256099942544~3347511713",
				"rewarded_android": "ca-app-pub-3940256099942544/5224354917",
				"interstitial_android": "ca-app-pub-3940256099942544/1033173712"
			},
			"child_safe_non_personalized_default": true,
			"dpdp_2025_under_18_safe_mode": true
		},
		"billing": {
			"products": {
				"remove_ads": {"type": "non_consumable", "grants": {"remove_ads": true}},
				"coin_pouch_s": {"type": "consumable", "grants": {"coins": 600}}
			}
		}
	}
	var ads = AdServiceScript.new()
	ads.initialize(cfg)
	ads.set_mock_offline_fail(true)
	_assert(not ads.show_rewarded("hint"), "offline_rewarded_graceful_fail")
	var flags: Dictionary = ads.get_ad_request_flags()
	_assert(bool(flags["non_personalized_only"]), "dpdp_child_safe_non_personalized")

	var bill = BillingServiceScript.new()
	bill.initialize(cfg)
	var pend: Dictionary = bill.start_purchase("remove_ads", "PENDING", "tok_upi_1")
	_assert(str(pend["state"]) == "PENDING" and not bool(pend["should_grant"]), "upi_pending_does_not_grant_early")
	var canc: Dictionary = bill.start_purchase("remove_ads", "CANCELLED")
	_assert(str(canc["state"]) == "CANCELLED" and not bool(canc["should_grant"]), "cancelled_purchase_safe")
	var ok_p: Dictionary = bill.start_purchase("remove_ads", "PURCHASED", "tok_real_1")
	_assert(bool(ok_p["should_grant"]), "purchased_first_time_grants")
	bill.sync_state({}, {"tok_real_1": "remove_ads"})
	var dup_p: Dictionary = bill.start_purchase("remove_ads", "PURCHASED", "tok_real_1")
	_assert(not bool(dup_p["should_grant"]), "duplicate_token_idempotent_no_double_grant")


func _test_difficulty_adapter() -> void:
	var da = TFDifficultyAdapterScript.new()
	_assert(da.get_snap_tolerance_multiplier("lv1") == 1.0, "adapter_initial_neutral")
	da.record_test_run_fail("lv1")
	_assert(da.get_snap_tolerance_multiplier("lv1") == 1.0, "adapter_after_1_fail_neutral")
	da.record_test_run_fail("lv1")
	_assert(da.get_snap_tolerance_multiplier("lv1") > 1.0, "adapter_widens_after_2_fails")
	_assert(da.get_hint_recharge_multiplier("lv1") < 1.0, "adapter_faster_hint_after_2_fails")
	da.record_success("lv1")
	_assert(da.get_snap_tolerance_multiplier("lv1") == 1.0, "adapter_resets_on_success")
	da.free()
