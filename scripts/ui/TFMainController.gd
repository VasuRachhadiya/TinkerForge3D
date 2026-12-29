class_name TFMainController
extends Node
## Main scene controller uniting 3D Relic Stage, Sky-Workshop Island, Safe-Area HUD,
## 4-phase gameplay loop, Daily Blueprint, Salvage Rush, Photo Mode, Settings, and Store.

var _stage: TFRelicStage
var _workshop: TFSkyWorkshop
var _ui_layer: CanvasLayer
var _safe_margin: MarginContainer

var _title_panel: PanelContainer
var _hud_top: PanelContainer
var _hud_bottom: PanelContainer
var _status_pill: Label
var _tray_box: HBoxContainer
var _phase_lbl: Label
var _coin_lbl: Label
var _hint_lbl: Label
var _title_lbl: Label
var _solvent_btn: Button
var _modal_root: Control
var _modal_center: CenterContainer
var _active_modal: Control = null
var _puzzle_modal: TFPuzzleModal

var _current_bp: Dictionary = {}
var _puzzle_states: Dictionary = {}
var _rust_progress: float = 0.0
var _level_timer: float = 0.0
var _test_fault_count: int = 0
var _rush_time_left: float = 90.0
var _in_gameplay: bool = false
var _in_workshop: bool = false
var _photo_mode: bool = false
var _paused: bool = false


func _ready() -> void:
	_build_world()
	_build_ui()
	_connect_autoloads()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_show_title_screen()
	if has_node("/root/TFQualityManager"):
		get_node("/root/TFQualityManager").start_warmup_benchmark()


func _build_world() -> void:
	_stage = TFRelicStage.new()
	_stage.name = "RelicStage"
	add_child(_stage)
	_stage.part_detached.connect(_on_part_detached)
	_stage.part_installed.connect(_on_part_installed)
	_stage.disassembly_complete.connect(_on_disassembly_complete)
	_stage.reassembly_complete.connect(_on_reassembly_complete)
	_stage.test_run_finished.connect(_on_test_run_finished)
	_stage.status_hint.connect(_set_status)

	_workshop = TFSkyWorkshop.new()
	_workshop.name = "SkyWorkshop"
	_workshop.visible = false
	add_child(_workshop)

	# Showcase Relic 1 on the Title Screen immediately
	var first_bp: Dictionary = TFRelicCatalog.load_relic("ch1_01_pocket_watch")
	if not first_bp.is_empty():
		_stage.load_relic(first_bp)
		_stage.set_turntable(true)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	add_child(_ui_layer)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_safe_margin)

	var root_box := VBoxContainer.new()
	root_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_box.add_theme_constant_override("separation", 12)
	_safe_margin.add_child(root_box)

	# Top HUD
	_hud_top = PanelContainer.new()
	_hud_top.visible = false
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	_hud_top.add_child(top_row)

	var back_btn := Button.new()
	back_btn.text = "<"
	TFThemeHelper.style_button(back_btn, Color(0.55, 0.34, 0.22), Color.WHITE, 22)
	back_btn.custom_minimum_size = Vector2(64, 54)
	back_btn.pressed.connect(func(): _show_title_screen())
	top_row.add_child(back_btn)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_phase_lbl = Label.new()
	_phase_lbl.add_theme_font_size_override("font_size", 18)
	info_col.add_child(_title_lbl)
	info_col.add_child(_phase_lbl)
	top_row.add_child(info_col)

	_coin_lbl = Label.new()
	_coin_lbl.add_theme_font_size_override("font_size", 22)
	top_row.add_child(_coin_lbl)

	var hint_btn := Button.new()
	hint_btn.text = "X-Ray"
	TFThemeHelper.style_button(hint_btn, Color(0.20, 0.56, 0.62), Color.WHITE, 19)
	hint_btn.pressed.connect(_on_hint_pressed)
	top_row.add_child(hint_btn)

	var cam_btn := Button.new()
	cam_btn.text = "Cam"
	TFThemeHelper.style_button(cam_btn, Color(0.68, 0.50, 0.22), Color.WHITE, 19)
	cam_btn.pressed.connect(func(): _stage.reset_camera())
	top_row.add_child(cam_btn)

	var photo_btn := Button.new()
	photo_btn.text = "Photo"
	TFThemeHelper.style_button(photo_btn, Color(0.42, 0.36, 0.54), Color.WHITE, 19)
	photo_btn.pressed.connect(_toggle_photo_mode)
	top_row.add_child(photo_btn)

	root_box.add_child(_hud_top)

	# Status pill
	_status_pill = Label.new()
	_status_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_pill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_pill.add_theme_font_size_override("font_size", 21)
	_status_pill.visible = false
	root_box.add_child(_status_pill)

	# Flexible center spacer so 3D relic stays visible & tappable!
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_box.add_child(spacer)

	# Bottom Parts Tray / Controls
	_hud_bottom = PanelContainer.new()
	_hud_bottom.visible = false
	var b_col := VBoxContainer.new()
	b_col.add_theme_constant_override("separation", 10)
	_hud_bottom.add_child(b_col)

	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 76)
	_tray_box = HBoxContainer.new()
	_tray_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_tray_box)
	b_col.add_child(scroll)

	root_box.add_child(_hud_bottom)

	# Title Panel (anchored bottom so the 3D sunlit relic shines center-screen!)
	_title_panel = PanelContainer.new()
	_build_title_panel_contents()
	root_box.add_child(_title_panel)

	# Modal layer (CenterContainer guarantees perfect centering across all aspect ratios!)
	_modal_root = Control.new()
	_modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_modal_root)

	_modal_center = CenterContainer.new()
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_root.add_child(_modal_center)

	_puzzle_modal = TFPuzzleModal.new()
	_puzzle_modal.visible = false
	_puzzle_modal.custom_minimum_size = Vector2(920, 420)
	_puzzle_modal.puzzle_solved.connect(_on_puzzle_solved)
	_puzzle_modal.rust_progress_updated.connect(func(p: float):
		_rust_progress = p
		_stage.apply_rust_scrub_visual(p)
	)
	_modal_center.add_child(_puzzle_modal)

	_apply_theme()


func _build_title_panel_contents() -> void:
	for c in _title_panel.get_children():
		c.queue_free()
	var is_dark: bool = _is_dark()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_title_panel.add_child(v)

	var heading := Label.new()
	heading.text = "TINKERFORGE 3D: RELIC RESTORE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 34)
	heading.add_theme_color_override("font_color", TFThemeHelper.ink_color(is_dark))
	v.add_child(heading)

	var sub := Label.new()
	var stars: int = TFGameState.get_total_stars() if has_node("/root/TFGameState") else 0
	var done: int = TFGameState.get_completed_count() if has_node("/root/TFGameState") else 0
	var c_val: int = TFGameState.coins if has_node("/root/TFGameState") else 150
	sub.text = "Restored %d / 32 Relics   |   %d Stars   |   %d Coins" % [done, stars, c_val]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 21)
	sub.add_theme_color_override("font_color", TFThemeHelper.sub_ink_color(is_dark))
	v.add_child(sub)

	var play_btn := Button.new()
	play_btn.text = "PLAY CAMPAIGN"
	TFThemeHelper.style_button(play_btn, Color(0.18, 0.56, 0.52), Color.WHITE, 28)
	play_btn.pressed.connect(func(): _start_next_uncompleted_level())
	v.add_child(play_btn)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	var ch_btn := Button.new()
	ch_btn.text = "Relics (32)"
	ch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TFThemeHelper.style_button(ch_btn, Color(0.72, 0.52, 0.22), Color.WHITE, 22)
	ch_btn.pressed.connect(_open_chapter_browser)
	row1.add_child(ch_btn)

	var ws_btn := Button.new()
	ws_btn.text = "Sky-Workshop"
	ws_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TFThemeHelper.style_button(ws_btn, Color(0.28, 0.45, 0.64), Color.WHITE, 22)
	ws_btn.pressed.connect(_open_sky_workshop)
	row1.add_child(ws_btn)
	v.add_child(row1)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	var daily_btn := Button.new()
	daily_btn.text = "Daily Seed"
	daily_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TFThemeHelper.style_button(daily_btn, Color(0.62, 0.36, 0.46), Color.WHITE, 21)
	daily_btn.pressed.connect(_start_daily_blueprint)
	row2.add_child(daily_btn)

	var rush_btn := Button.new()
	rush_btn.text = "Salvage Rush"
	rush_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TFThemeHelper.style_button(rush_btn, Color(0.72, 0.36, 0.22), Color.WHITE, 21)
	rush_btn.pressed.connect(_start_salvage_rush)
	row2.add_child(rush_btn)

	var shop_btn := Button.new()
	shop_btn.text = "Shop"
	shop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TFThemeHelper.style_button(shop_btn, Color(0.48, 0.38, 0.58), Color.WHITE, 21)
	shop_btn.pressed.connect(_open_store_modal)
	row2.add_child(shop_btn)

	var set_btn := Button.new()
	set_btn.text = "Settings"
	set_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TFThemeHelper.style_button(set_btn, Color(0.36, 0.34, 0.32), Color.WHITE, 21)
	set_btn.pressed.connect(_open_settings_modal)
	row2.add_child(set_btn)
	v.add_child(row2)


func _connect_autoloads() -> void:
	if has_node("/root/TFGameState"):
		TFGameState.coins_changed.connect(func(_c): _update_hud_labels())
		TFGameState.theme_changed.connect(func(_d): _apply_theme())
	if has_node("/root/TFMonetization"):
		TFMonetization.monetization_notice.connect(_set_status)


func _apply_safe_area() -> void:
	var win_sz: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var pad_top: int = maxi(24, safe.position.y) if safe.size.y > 0 else 24
	var pad_bot: int = maxi(24, win_sz.y - (safe.position.y + safe.size.y)) if safe.size.y > 0 else 24
	var pad_l: int = maxi(20, safe.position.x) if safe.size.x > 0 else 20
	var pad_r: int = maxi(20, win_sz.x - (safe.position.x + safe.size.x)) if safe.size.x > 0 else 20
	_safe_margin.add_theme_constant_override("margin_top", clampi(pad_top, 18, 96))
	_safe_margin.add_theme_constant_override("margin_bottom", clampi(pad_bot, 18, 96))
	_safe_margin.add_theme_constant_override("margin_left", clampi(pad_l, 16, 60))
	_safe_margin.add_theme_constant_override("margin_right", clampi(pad_r, 16, 60))


func _is_dark() -> bool:
	return bool(TFGameState.get_setting("dark_ui", false)) if has_node("/root/TFGameState") else false


func _apply_theme() -> void:
	var d: bool = _is_dark()
	_title_panel.add_theme_stylebox_override("panel", TFThemeHelper.make_panel_style(d))
	_hud_top.add_theme_stylebox_override("panel", TFThemeHelper.make_panel_style(d, Color(0.76, 0.57, 0.24), 14))
	_hud_bottom.add_theme_stylebox_override("panel", TFThemeHelper.make_panel_style(d, Color(0.76, 0.57, 0.24), 16))
	_title_lbl.add_theme_color_override("font_color", TFThemeHelper.ink_color(d))
	_phase_lbl.add_theme_color_override("font_color", TFThemeHelper.sub_ink_color(d))
	_coin_lbl.add_theme_color_override("font_color", Color(0.84, 0.62, 0.16))
	_status_pill.add_theme_color_override("font_color", TFThemeHelper.ink_color(d))
	_build_title_panel_contents()


func _close_modal() -> void:
	_puzzle_modal.visible = false
	if _active_modal != null and is_instance_valid(_active_modal):
		_active_modal.queue_free()
		_active_modal = null


func _show_title_screen() -> void:
	_close_modal()
	_in_gameplay = false
	_in_workshop = false
	_photo_mode = false
	_stage.visible = true
	_stage.set_active_camera(true)
	_stage.set_turntable(true)
	_workshop.visible = false
	_workshop.set_active_camera(false)
	_hud_top.visible = false
	_hud_bottom.visible = false
	_status_pill.visible = false
	_title_panel.visible = true
	_build_title_panel_contents()


func _start_next_uncompleted_level() -> void:
	var ids: Array[String] = TFRelicCatalog.get_all_relic_ids()
	for rid in ids:
		if not TFGameState.completed_levels.has(rid):
			start_level(rid, false, false)
			return
	if not ids.is_empty():
		start_level(ids[0], false, false)


func _start_daily_blueprint() -> void:
	var seed_val: int = TFGameState.get_daily_seed()
	var bp: Dictionary = TFRelicCatalog.get_daily_relic(seed_val)
	if not bp.is_empty():
		_begin_blueprint(bp, true, false)


func _start_salvage_rush() -> void:
	var ids: Array[String] = TFRelicCatalog.get_all_relic_ids()
	if ids.is_empty():
		return
	var pick: String = ids[randi() % ids.size()]
	var bp: Dictionary = TFRelicCatalog.load_relic(pick)
	_rush_time_left = 90.0
	_begin_blueprint(bp, false, true)


func start_level(relic_id: String, daily: bool = false, rush: bool = false) -> void:
	var bp: Dictionary = TFRelicCatalog.load_relic(relic_id)
	if bp.is_empty():
		return
	_begin_blueprint(bp, daily, rush)


func _begin_blueprint(bp: Dictionary, daily: bool, rush: bool) -> void:
	_close_modal()
	_current_bp = bp
	TFGameState.current_level_id = str(bp["id"])
	TFGameState.current_chapter = int(bp.get("chapter", 1))
	TFGameState.is_daily_mode = daily
	TFGameState.is_salvage_rush = rush
	TFGameState.set_phase(TFGameState.RelicPhase.INSPECT_DISASSEMBLE)
	_puzzle_states.clear()
	for pz in bp.get("sub_puzzles", []):
		_puzzle_states[str(pz)] = false
	_rust_progress = 0.0
	_level_timer = 0.0
	_test_fault_count = 0
	_in_gameplay = true
	_in_workshop = false
	_photo_mode = false

	_workshop.visible = false
	_workshop.set_active_camera(false)
	_stage.visible = true
	_stage.set_active_camera(true)
	_stage.set_turntable(false)
	_stage.load_relic(bp)
	_stage.refresh_bench_skin(TFGameState.active_skin)
	_stage.set_mode_phase(TFGameState.RelicPhase.INSPECT_DISASSEMBLE)

	_title_panel.visible = false
	_hud_top.visible = true
	_hud_bottom.visible = true
	_status_pill.visible = true
	_update_hud_labels()
	_rebuild_bottom_tray()
	_set_status("Drag to orbit · Tap glowing bolts & dome to disassemble!")
	if has_node("/root/TFAnalytics"):
		TFAnalytics.log_event("level_start", {"id": bp["id"], "daily": daily, "rush": rush})


func _update_hud_labels() -> void:
	if _current_bp.is_empty():
		return
	_title_lbl.text = str(_current_bp.get("title", "Relic"))
	var phase_names := ["1/4 Disassemble", "2/4 Restore & Solve", "3/4 Reassemble", "4/4 Live Test Run", "Complete"]
	var pi: int = clampi(TFGameState.current_phase, 0, phase_names.size() - 1)
	var extra: String = "  ·  %.0fs" % _rush_time_left if TFGameState.is_salvage_rush else ""
	_phase_lbl.text = phase_names[pi] + extra
	_coin_lbl.text = "%d c" % TFGameState.coins


func _set_status(text: String) -> void:
	_status_pill.text = text
	_status_pill.visible = _in_gameplay or not _active_modal == null


func _rebuild_bottom_tray() -> void:
	for c in _tray_box.get_children():
		c.queue_free()

	var phase: int = TFGameState.current_phase
	if phase == TFGameState.RelicPhase.INSPECT_DISASSEMBLE:
		_solvent_btn = Button.new()
		_solvent_btn.text = "Solvent Brush"
		TFThemeHelper.style_button(_solvent_btn, Color(0.28, 0.56, 0.64), Color.WHITE, 20)
		_solvent_btn.toggle_mode = true
		_solvent_btn.toggled.connect(func(on: bool):
			_stage.set_solvent_active(on)
			_set_status("Solvent Brush ON — tap corroded bolts!" if on else "Wrench ready — tap unlocked parts!")
		)
		_tray_box.add_child(_solvent_btn)

		for p in _stage.get_remaining_detach_parts():
			var pid: String = str(p["id"])
			var b := Button.new()
			b.text = str(p["label"])
			TFThemeHelper.style_button(b, Color(0.72, 0.52, 0.24) if not bool(p.get("requires_solvent", false)) else Color(0.56, 0.34, 0.22), Color.WHITE, 19)
			b.pressed.connect(func(): _stage.trigger_part_action_by_id(pid))
			_tray_box.add_child(b)

	elif phase == TFGameState.RelicPhase.RESTORE_SOLVE:
		var all_solved: bool = true
		for pz in _current_bp.get("sub_puzzles", []):
			var pzs: String = str(pz)
			var done: bool = bool(_puzzle_states.get(pzs, false))
			if not done:
				all_solved = false
			var b := Button.new()
			b.text = ("[OK] " if done else "") + pzs.replace("_", " ").capitalize()
			TFThemeHelper.style_button(b, Color(0.20, 0.62, 0.44) if done else Color(0.74, 0.46, 0.20), Color.WHITE, 20)
			b.pressed.connect(func(): _open_sub_puzzle(pzs))
			_tray_box.add_child(b)
		if all_solved:
			var next_b := Button.new()
			next_b.text = "REASSEMBLE ->"
			TFThemeHelper.style_button(next_b, Color(0.18, 0.58, 0.56), Color.WHITE, 22)
			next_b.pressed.connect(_enter_reassembly)
			_tray_box.add_child(next_b)

	elif phase == TFGameState.RelicPhase.REASSEMBLE:
		for p in _stage.get_remaining_install_parts():
			var pid: String = str(p["id"])
			var b := Button.new()
			b.text = "Snap: " + str(p["label"])
			TFThemeHelper.style_button(b, Color(0.26, 0.52, 0.64), Color.WHITE, 19)
			b.pressed.connect(func(): _stage.install_next_or_part(pid))
			_tray_box.add_child(b)

	elif phase == TFGameState.RelicPhase.TEST_RUN:
		var ignite := Button.new()
		ignite.text = "IGNITE / TEST LEVER"
		ignite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TFThemeHelper.style_button(ignite, Color(0.84, 0.46, 0.18), Color.WHITE, 26)
		ignite.pressed.connect(func():
			ignite.disabled = true
			_set_status("Running Live Physics Test...")
			_stage.start_test_run(_puzzle_states)
		)
		_tray_box.add_child(ignite)


func _on_part_detached(_pid: String, label: String) -> void:
	_set_status("Removed %s (%d/%d)" % [label, _stage.get_detached_count(), _stage.get_total_parts_count()])
	_rebuild_bottom_tray()


func _on_disassembly_complete() -> void:
	TFGameState.set_phase(TFGameState.RelicPhase.RESTORE_SOLVE)
	_stage.set_mode_phase(TFGameState.RelicPhase.RESTORE_SOLVE)
	_update_hud_labels()
	_rebuild_bottom_tray()
	_set_status("Disassembled! Restore & solve each subsystem below.")
	var subs: Array = _current_bp.get("sub_puzzles", [])
	if not subs.is_empty():
		_open_sub_puzzle(str(subs[0]))


func _open_sub_puzzle(pzs: String) -> void:
	var cfg: Dictionary = _current_bp.get("puzzle_config", {}).get(pzs, {})
	_puzzle_modal.open_puzzle(pzs, cfg, _is_dark(), _rust_progress)


func _on_puzzle_solved(pzs: String) -> void:
	_puzzle_states[pzs] = true
	_rebuild_bottom_tray()
	# Check if all solved
	var all_done: bool = true
	for pz in _current_bp.get("sub_puzzles", []):
		if not bool(_puzzle_states.get(str(pz), false)):
			all_done = false
			break
	if all_done:
		_puzzle_modal.visible = false
		_enter_reassembly()


func _enter_reassembly() -> void:
	TFGameState.set_phase(TFGameState.RelicPhase.REASSEMBLE)
	_stage.set_mode_phase(TFGameState.RelicPhase.REASSEMBLE)
	_update_hud_labels()
	_rebuild_bottom_tray()
	_set_status("All restored! Tap parts in reverse order to magnetically snap & tighten.")


func _on_part_installed(_pid: String, label: String) -> void:
	_set_status("Snapped %s (%d/%d)" % [label, _stage.get_installed_count(), _stage.get_total_parts_count()])
	_rebuild_bottom_tray()


func _on_reassembly_complete() -> void:
	TFGameState.set_phase(TFGameState.RelicPhase.TEST_RUN)
	_stage.set_mode_phase(TFGameState.RelicPhase.TEST_RUN)
	_update_hud_labels()
	_rebuild_bottom_tray()
	_set_status("All tightened! Pull the brass IGNITE / TEST lever!")


func _on_test_run_finished(passed: bool, faults: Array) -> void:
	if not passed:
		_test_fault_count += 1
		if has_node("/root/TFDifficultyAdapter"):
			TFDifficultyAdapter.record_test_run_fail(str(_current_bp.get("id", "")))
		var first_label: String = str(faults[0].get("label", "component")) if not faults.is_empty() else "mechanism"
		_set_status("Sputter! Check: %s — fix & test again!" % first_label)
		_rebuild_bottom_tray()
		return

	TFGameState.set_phase(TFGameState.RelicPhase.COMPLETE)
	var par: float = float(_current_bp.get("par_time", 60.0))
	var stars: int = 3 if (_test_fault_count == 0 and _level_timer <= par * 1.25) else (2 if _test_fault_count <= 1 else 1)
	var reward: int = int(_current_bp.get("coin_reward", 80)) + (stars - 1) * 25
	if TFGameState.is_daily_mode:
		var tk: String = TFGameState.get_today_key()
		if not TFGameState.daily_claimed_dates.has(tk):
			TFGameState.daily_claimed_dates.append(tk)
			TFGameState.daily_chest_progress = mini(30, TFGameState.daily_chest_progress + 1)
	TFGameState.record_level_completion(str(_current_bp["id"]), stars, _level_timer, _test_fault_count, reward)
	_workshop.rebuild_display()
	_open_result_modal(stars, reward)
	if has_node("/root/TFMonetization"):
		TFMonetization.maybe_show_interstitial()


func _on_hint_pressed() -> void:
	if TFGameState.use_hint():
		_stage.activate_xray(15.0)
		var txt: String = _stage.auto_detach_next_hint()
		if not txt.is_empty():
			_set_status(txt)
	elif has_node("/root/TFMonetization") and TFMonetization.show_rewarded_for("xray_hint"):
		_stage.activate_xray(15.0)
	else:
		_set_status("Hint recharging — try inspecting the highlighted rim!")


func _toggle_photo_mode() -> void:
	_photo_mode = not _photo_mode
	_stage.set_turntable(_photo_mode)
	_hud_bottom.visible = not _photo_mode
	_set_status("Photo Mode ON — tap Photo again to return" if _photo_mode else "Returned to workbench")


func _make_modal(title: String, bottom_docked: bool = false) -> VBoxContainer:
	_close_modal()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", TFThemeHelper.make_panel_style(_is_dark()))
	panel.custom_minimum_size = Vector2(920, 460 if bottom_docked else 560)
	if bottom_docked:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.offset_left = 36
		panel.offset_right = -36
		panel.offset_top = -780
		panel.offset_bottom = -36
		_modal_root.add_child(panel)
	else:
		_modal_center.add_child(panel)
	_active_modal = panel

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var h := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", TFThemeHelper.ink_color(_is_dark()))
	h.add_child(lbl)

	var cb := Button.new()
	cb.text = "Close"
	TFThemeHelper.style_button(cb, Color(0.55, 0.32, 0.24), Color.WHITE, 20)
	cb.pressed.connect(_close_modal)
	h.add_child(cb)
	v.add_child(h)
	return v


func _open_result_modal(stars: int, reward: int) -> void:
	var v := _make_modal("Restoration Certificate!")
	var info := Label.new()
	info.text = "%s\n%d / 3 STARS\nTime: %.1fs   |   Faults: %d\nEarned: +%d Coins" % [
		str(_current_bp.get("title", "Relic")), stars, _level_timer, _test_fault_count, reward
	]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 26)
	info.add_theme_color_override("font_color", TFThemeHelper.ink_color(_is_dark()))
	v.add_child(info)

	var ad_btn := Button.new()
	ad_btn.text = "WATCH AD: +%d BONUS COINS (2x)" % reward
	TFThemeHelper.style_button(ad_btn, Color(0.76, 0.54, 0.18), Color.WHITE, 22)
	ad_btn.pressed.connect(func():
		if TFMonetization.show_rewarded_for("double_coins"):
			TFGameState.add_coins(reward)
			ad_btn.disabled = true
			ad_btn.text = "Bonus Claimed!"
	)
	v.add_child(ad_btn)

	var next_btn := Button.new()
	next_btn.text = "NEXT RELIC"
	TFThemeHelper.style_button(next_btn, Color(0.18, 0.58, 0.52), Color.WHITE, 24)
	next_btn.pressed.connect(_start_next_uncompleted_level)
	v.add_child(next_btn)

	var ws_btn := Button.new()
	ws_btn.text = "VISIT SKY-WORKSHOP"
	TFThemeHelper.style_button(ws_btn, Color(0.28, 0.45, 0.64), Color.WHITE, 22)
	ws_btn.pressed.connect(_open_sky_workshop)
	v.add_child(ws_btn)


func _open_chapter_browser() -> void:
	var v := _make_modal("32 Relic Blueprints (4 Chapters)")
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 740)
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)

	for ch in TFRelicCatalog.get_manifest().get("chapters", []):
		var cl := Label.new()
		cl.text = "Chapter %d: %s" % [int(ch["chapter"]), str(ch["theme"])]
		cl.add_theme_font_size_override("font_size", 24)
		cl.add_theme_color_override("font_color", Color(str(ch["accent"])))
		list.add_child(cl)

		for rid in ch.get("relic_ids", []):
			var r_str: String = str(rid)
			var bp: Dictionary = TFRelicCatalog.load_relic(r_str)
			var rec: Dictionary = TFGameState.completed_levels.get(r_str, {})
			var st: int = int(rec.get("stars", 0))
			var btn := Button.new()
			btn.text = "%s%s   [%s]" % [
				"[BOSS] " if bool(bp.get("is_boss", false)) else "",
				str(bp.get("title", r_str)),
				("%d Stars" % st) if st > 0 else "Play"
			]
			TFThemeHelper.style_button(btn, Color(0.20, 0.54, 0.46) if st > 0 else Color(0.36, 0.34, 0.32), Color.WHITE, 20)
			btn.pressed.connect(func(): start_level(r_str))
			list.add_child(btn)


func _open_sky_workshop() -> void:
	_close_modal()
	_in_gameplay = false
	_in_workshop = true
	_stage.visible = false
	_stage.set_active_camera(false)
	_title_panel.visible = false
	_hud_top.visible = false
	_hud_bottom.visible = false
	_status_pill.visible = false
	_workshop.visible = true
	_workshop.set_active_camera(true)
	_workshop.rebuild_display()

	var v := _make_modal("Sky-Workshop Island", true)
	var pending_offline: int = TFGameState.calculate_offline_coins()
	var claim := Button.new()
	claim.text = "Claim Offline Coins: %d c  (cap 8h)" % pending_offline
	TFThemeHelper.style_button(claim, Color(0.76, 0.54, 0.18), Color.WHITE, 22)
	claim.pressed.connect(func():
		var got: int = TFGameState.claim_offline_coins(1)
		claim.text = "Claimed %d c!" % got
		claim.disabled = true
	)
	v.add_child(claim)

	var t_btn := Button.new()
	t_btn.text = "Unlock Next Terrace (Current: %d/4)" % TFGameState.unlocked_terraces
	TFThemeHelper.style_button(t_btn, Color(0.26, 0.50, 0.66), Color.WHITE, 20)
	t_btn.pressed.connect(func():
		if TFGameState.unlock_next_terrace():
			_workshop.rebuild_display()
			t_btn.text = "Unlocked! Terrace %d/4" % TFGameState.unlocked_terraces
	)
	v.add_child(t_btn)

	for tool_id in ["magnetic_wrench", "ultrasonic_brush", "precision_driver"]:
		var lv: int = int(TFGameState.tool_levels.get(tool_id, 1))
		var cost: int = TFGameState.get_tool_upgrade_cost(tool_id)
		var b := Button.new()
		b.text = "%s Lv.%d  (%s)" % [tool_id.replace("_", " ").capitalize(), lv, "MAX" if cost < 0 else "%d c" % cost]
		TFThemeHelper.style_button(b, Color(0.22, 0.52, 0.46), Color.WHITE, 20)
		b.pressed.connect(func():
			if TFGameState.upgrade_tool(tool_id):
				_open_sky_workshop()
		)
		v.add_child(b)

	var skins_row := HBoxContainer.new()
	skins_row.add_theme_constant_override("separation", 8)
	for skin_pair in [["walnut", "Walnut"], ["blueprint_slate", "Slate"], ["marble", "Marble"], ["copper_forge", "Copper"]]:
		var sid: String = skin_pair[0]
		var sb := Button.new()
		sb.text = skin_pair[1]
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TFThemeHelper.style_button(sb, Color(0.46, 0.34, 0.24), Color.WHITE, 18)
		sb.pressed.connect(func():
			if TFGameState.unlock_skin(sid):
				_stage.refresh_bench_skin(sid)
		)
		skins_row.add_child(sb)
	v.add_child(skins_row)

	var back := Button.new()
	back.text = "Back to Title"
	TFThemeHelper.style_button(back, Color(0.38, 0.34, 0.32), Color.WHITE, 22)
	back.pressed.connect(_show_title_screen)
	v.add_child(back)


func _open_store_modal() -> void:
	var v := _make_modal("Artisan Forge Store (Optional)")
	var note := Label.new()
	note.text = "All 32 campaign relics are 100% beatable free.\nSupports UPI/pending confirmation cleanly via Billing 9.x."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", TFThemeHelper.sub_ink_color(_is_dark()))
	v.add_child(note)

	for pid in TFMonetization.billing.get_product_ids():
		var info: Dictionary = TFMonetization.billing.get_product_info(pid)
		var b := Button.new()
		b.text = "%s  —  %s" % [pid.replace("_", " ").capitalize(), str(info.get("fallback_price", ""))]
		TFThemeHelper.style_button(b, Color(0.42, 0.36, 0.58), Color.WHITE, 22)
		b.pressed.connect(func(): TFMonetization.request_purchase(pid))
		v.add_child(b)

	var res_btn := Button.new()
	res_btn.text = "Restore Purchases"
	TFThemeHelper.style_button(res_btn, Color(0.26, 0.48, 0.52), Color.WHITE, 20)
	res_btn.pressed.connect(func(): TFMonetization.restore_purchases())
	v.add_child(res_btn)


func _open_settings_modal() -> void:
	var v := _make_modal("Settings & Privacy")
	var dark_btn := Button.new()
	dark_btn.text = "Studio UI Theme: %s" % ("Dark" if _is_dark() else "Light")
	TFThemeHelper.style_button(dark_btn, Color(0.32, 0.36, 0.42), Color.WHITE, 20)
	dark_btn.pressed.connect(func():
		TFGameState.set_setting("dark_ui", not _is_dark())
		_open_settings_modal()
	)
	v.add_child(dark_btn)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 8)
	for tier in ["auto", "low", "medium", "high"]:
		var qb := Button.new()
		qb.text = tier.to_upper()
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TFThemeHelper.style_button(qb, Color(0.22, 0.46, 0.52), Color.WHITE, 18)
		qb.pressed.connect(func(): TFGameState.set_setting("quality_tier", tier))
		q_row.add_child(qb)
	v.add_child(q_row)

	var hap_btn := Button.new()
	var h_on: bool = bool(TFGameState.get_setting("haptics_enabled", true))
	hap_btn.text = "Haptics: %s" % ("ON" if h_on else "OFF")
	TFThemeHelper.style_button(hap_btn, Color(0.46, 0.40, 0.30), Color.WHITE, 20)
	hap_btn.pressed.connect(func():
		TFGameState.set_setting("haptics_enabled", not h_on)
		_open_settings_modal()
	)
	v.add_child(hap_btn)

	var u18_btn := Button.new()
	var u18: bool = bool(TFGameState.get_setting("age_under_18", false))
	u18_btn.text = "DPDP Under-18 Safe Ads: %s" % ("ON" if u18 else "Standard Non-Personalized")
	TFThemeHelper.style_button(u18_btn, Color(0.26, 0.50, 0.44), Color.WHITE, 19)
	u18_btn.pressed.connect(func():
		TFGameState.set_setting("age_under_18", not u18)
		TFMonetization.ads.set_under_18_safe_mode(not u18)
		_open_settings_modal()
	)
	v.add_child(u18_btn)

	var ump_btn := Button.new()
	ump_btn.text = "Privacy / Ad Consent Preferences (UMP)"
	TFThemeHelper.style_button(ump_btn, Color(0.28, 0.44, 0.60), Color.WHITE, 20)
	ump_btn.pressed.connect(func(): TFMonetization.open_consent_settings())
	v.add_child(ump_btn)

	var promo := Label.new()
	promo.text = "Also by vasurachhadiya: Clockwork Breach (3D Diorama Destruction)"
	promo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	promo.add_theme_color_override("font_color", TFThemeHelper.sub_ink_color(_is_dark()))
	v.add_child(promo)


func _process(delta: float) -> void:
	if _paused or not _in_gameplay:
		return
	if TFGameState.current_phase < TFGameState.RelicPhase.COMPLETE:
		_level_timer += delta
		if TFGameState.is_salvage_rush:
			_rush_time_left = maxf(0.0, _rush_time_left - delta)
			_update_hud_labels()
			if _rush_time_left <= 0.0:
				_set_status("Time up! Watch an ad for +15s rescue or retry.")
				_in_gameplay = false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_paused = true
			if has_node("/root/TFAudioManager"):
				TFAudioManager.pause_audio(true)
			if has_node("/root/TFGameState"):
				TFGameState.save_now()
		NOTIFICATION_APPLICATION_RESUMED:
			_paused = false
			if has_node("/root/TFAudioManager"):
				TFAudioManager.pause_audio(false)
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android Predictive Back handling
			if _active_modal != null or _puzzle_modal.visible:
				_close_modal()
			elif _in_gameplay or _in_workshop:
				_show_title_screen()
