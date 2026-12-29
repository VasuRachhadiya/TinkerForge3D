class_name TFPuzzleModal
extends PanelContainer
## Interactive UI modal hosting all 5 tactile mechanical restoration sub-puzzles:
## rust_scrub, gear_train, circuit_route, balance_align, tumbler_dial.

signal puzzle_solved(puzzle_id: String)
signal rust_progress_updated(progress: float)
signal modal_closed

var _puzzle_id: String = ""
var _cfg: Dictionary = {}
var _is_dark: bool = false
var _vbox: VBoxContainer
var _content: VBoxContainer
var _title_lbl: Label
var _status_lbl: Label

# Puzzle states
var _rust_val: float = 0.0
var _rust_bar: ProgressBar
var _gear_driver: int = 0
var _gear_driven: int = 0
var _circuit_rots: Array = []
var _circuit_btns: Array[Button] = []
var _balance_pos: Dictionary = {}
var _tumbler_steps: Array = []


func _init() -> void:
	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 14)
	add_child(_vbox)

	var header := HBoxContainer.new()
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 30)
	header.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "X"
	TFThemeHelper.style_button(close_btn, Color(0.55, 0.32, 0.24), Color.WHITE, 22)
	close_btn.custom_minimum_size = Vector2(68, 52)
	close_btn.pressed.connect(func():
		visible = false
		modal_closed.emit()
	)
	header.add_child(close_btn)
	_vbox.add_child(header)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 22)
	_vbox.add_child(_status_lbl)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	_vbox.add_child(_content)


func open_puzzle(puzzle_id: String, cfg: Dictionary, is_dark: bool, current_rust: float = 0.0) -> void:
	_puzzle_id = puzzle_id
	_cfg = cfg.duplicate(true)
	_is_dark = is_dark
	add_theme_stylebox_override("panel", TFThemeHelper.make_panel_style(is_dark))
	_title_lbl.add_theme_color_override("font_color", TFThemeHelper.ink_color(is_dark))
	_status_lbl.add_theme_color_override("font_color", TFThemeHelper.sub_ink_color(is_dark))

	for c in _content.get_children():
		c.queue_free()

	visible = true
	match puzzle_id:
		"rust_scrub":
			_build_rust_scrub(current_rust)
		"gear_train":
			_build_gear_train()
		"circuit_route":
			_build_circuit_route()
		"balance_align":
			_build_balance_align()
		"tumbler_dial":
			_build_tumbler_dial()


func _build_rust_scrub(current_rust: float) -> void:
	_rust_val = current_rust
	var threshold: float = float(_cfg.get("threshold", 0.92))
	_title_lbl.text = "Corrosion Brush"
	_status_lbl.text = "Scrub oxidation off the brass until cleanliness reaches %d%%!" % int(threshold * 100.0)

	_rust_bar = ProgressBar.new()
	_rust_bar.min_value = 0.0
	_rust_bar.max_value = 100.0
	_rust_bar.value = _rust_val * 100.0
	_rust_bar.custom_minimum_size = Vector2(0, 44)
	_content.add_child(_rust_bar)

	var scrub_pad := Button.new()
	scrub_pad.text = "SCRUB BRASS  (Tap or Drag Across)"
	TFThemeHelper.style_button(scrub_pad, Color(0.76, 0.48, 0.22), Color.WHITE, 26)
	scrub_pad.custom_minimum_size = Vector2(0, 140)
	var brush_lv: int = 1
	if has_node("/root/TFGameState"):
		brush_lv = int(get_node("/root/TFGameState").tool_levels.get("ultrasonic_brush", 1))
	var step_gain: float = 0.14 + float(brush_lv - 1) * 0.035

	scrub_pad.pressed.connect(func(): _advance_rust(step_gain, threshold))
	scrub_pad.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventScreenDrag or (ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
			_advance_rust(step_gain * 0.18, threshold)
	)
	_content.add_child(scrub_pad)


func _advance_rust(gain: float, threshold: float) -> void:
	if _rust_val >= threshold:
		return
	_rust_val = clampf(_rust_val + gain, 0.0, 1.0)
	if _rust_bar != null:
		_rust_bar.value = _rust_val * 100.0
	rust_progress_updated.emit(_rust_val)
	if has_node("/root/TFAudioManager"):
		get_node("/root/TFAudioManager").play_sfx("brush_fizz", 0.9 + _rust_val * 0.45)
	if _rust_val >= threshold:
		_status_lbl.text = "Gleaming brass restored!"
		if has_node("/root/TFAudioManager"):
			get_node("/root/TFAudioManager").play_sfx("snap_chime", 1.15)
		puzzle_solved.emit("rust_scrub")


func _build_gear_train() -> void:
	var avail: Array = _cfg.get("available", [12, 16, 20, 24])
	var use_idler: bool = bool(_cfg.get("use_idler", false))
	var target_r: float = float(_cfg.get("target_ratio", 0.5))
	var target_d: int = int(_cfg.get("target_dir", -1))
	_gear_driver = int(avail[0])
	_gear_driven = int(avail[0])
	_title_lbl.text = "Gear Train Calibration"
	_status_lbl.text = "Target Ratio: %.2f   Dir: %s (%s)" % [
		target_r,
		"CW (+1)" if target_d > 0 else "CCW (-1)",
		"Idler Mesh" if use_idler else "Direct Mesh"
	]

	var readout := Label.new()
	readout.add_theme_font_size_override("font_size", 24)
	readout.add_theme_color_override("font_color", TFThemeHelper.ink_color(_is_dark))
	_content.add_child(readout)

	var update_fn := func():
		var res: Dictionary = TFPuzzleLogic.evaluate_gear_train(_gear_driver, _gear_driven, use_idler, target_r, target_d)
		readout.text = "Driver %dT  ->  Driven %dT  =  Ratio %.2f (%s)" % [
			_gear_driver, _gear_driven, float(res["ratio"]),
			"CW" if int(res["direction"]) > 0 else "CCW"
		]
		if bool(res["solved"]):
			_status_lbl.text = "Perfect tooth mesh locked!"
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("snap_chime", 1.1)
			puzzle_solved.emit("gear_train")

	var lbl_a := Label.new()
	lbl_a.text = "Input Driver Gear:"
	lbl_a.add_theme_color_override("font_color", TFThemeHelper.ink_color(_is_dark))
	_content.add_child(lbl_a)
	var row_a := HBoxContainer.new()
	row_a.add_theme_constant_override("separation", 8)
	for teeth in avail:
		var t_val: int = int(teeth)
		var b := Button.new()
		b.text = "%dT" % t_val
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TFThemeHelper.style_button(b, Color(0.68, 0.50, 0.22), Color.WHITE, 22)
		b.pressed.connect(func():
			_gear_driver = t_val
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("dial_detent", 1.0)
			update_fn.call()
		)
		row_a.add_child(b)
	_content.add_child(row_a)

	var lbl_b := Label.new()
	lbl_b.text = "Output Driven Gear:"
	lbl_b.add_theme_color_override("font_color", TFThemeHelper.ink_color(_is_dark))
	_content.add_child(lbl_b)
	var row_b := HBoxContainer.new()
	row_b.add_theme_constant_override("separation", 8)
	for teeth in avail:
		var t_val: int = int(teeth)
		var b := Button.new()
		b.text = "%dT" % t_val
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TFThemeHelper.style_button(b, Color(0.24, 0.48, 0.52), Color.WHITE, 22)
		b.pressed.connect(func():
			_gear_driven = t_val
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("dial_detent", 1.15)
			update_fn.call()
		)
		row_b.add_child(b)
	_content.add_child(row_b)
	update_fn.call()


func _build_circuit_route() -> void:
	_title_lbl.text = "Steam / Power Circuit"
	_status_lbl.text = "Rotate brass elbows from IN (top-left) to OUT (bottom-right). Avoid red capacitors!"
	var w: int = int(_cfg.get("w", 3))
	var tiles: Array = _cfg.get("tiles", [])
	_circuit_rots.clear()
	_circuit_btns.clear()
	for t in tiles:
		_circuit_rots.append(int(t.get("rot", 0)))

	var grid := GridContainer.new()
	grid.columns = w
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content.add_child(grid)

	var refresh_grid := func():
		var res: Dictionary = TFPuzzleLogic.evaluate_circuit(_cfg, _circuit_rots)
		var visited: Array = res.get("visited", [])
		for idx in tiles.size():
			var x: int = idx % w
			var y: int = int(idx / w)
			var key: String = "%d,%d" % [x, y]
			var tt: String = str(tiles[idx].get("t", "X"))
			var b: Button = _circuit_btns[idx]
			if tt == "X":
				b.text = "CAP\n(!)"
				TFThemeHelper.style_button(b, Color(0.66, 0.24, 0.22), Color.WHITE, 20)
			else:
				var ports: Array[int] = TFPuzzleLogic.get_tile_ports(tt, int(_circuit_rots[idx]))
				b.text = _ports_to_glyph(ports)
				var is_lit: bool = visited.has(key)
				TFThemeHelper.style_button(b, Color(0.20, 0.62, 0.56) if is_lit else Color(0.36, 0.31, 0.26), Color.WHITE, 26)
		if bool(res["solved"]):
			_status_lbl.text = "Circuit energized! Safe flow established."
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("snap_chime", 1.15)
			puzzle_solved.emit("circuit_route")

	for idx in tiles.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(120, 96)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_idx: int = idx
		b.pressed.connect(func():
			if str(tiles[cap_idx].get("t", "X")) == "X":
				if has_node("/root/TFAudioManager"):
					get_node("/root/TFAudioManager").play_sfx("clunk", 0.85)
				return
			_circuit_rots[cap_idx] = (int(_circuit_rots[cap_idx]) + 1) % 4
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("dial_detent", 1.05)
			refresh_grid.call()
		)
		_circuit_btns.append(b)
		grid.add_child(b)
	refresh_grid.call()


func _ports_to_glyph(ports: Array[int]) -> String:
	var s := {}
	for p in ports:
		s[p] = true
	if s.has(0) and s.has(2): return "|\n|"
	if s.has(1) and s.has(3): return "---"
	if s.has(0) and s.has(1): return "└─"
	if s.has(1) and s.has(2): return "┌─"
	if s.has(2) and s.has(3): return "─┐"
	if s.has(3) and s.has(0): return "─┘"
	return "+"


func _build_balance_align() -> void:
	_title_lbl.text = "Counterweight Balance"
	_balance_pos.clear()
	var fixed_t: float = float(_cfg.get("fixed_torque", -12.0))
	_status_lbl.text = "Fixed load: %.0f N·m. Slide brass masses until net torque = 0!" % fixed_t

	var meter := Label.new()
	meter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meter.add_theme_font_size_override("font_size", 28)
	_content.add_child(meter)

	var eval_fn := func():
		var res: Dictionary = TFPuzzleLogic.evaluate_balance(_cfg, _balance_pos)
		var net: float = float(res["net_torque"])
		meter.text = "Net Torque: %.1f  [%s]" % [net, "BALANCED!" if bool(res["solved"]) else ("LIGHT" if net < 0 else "HEAVY")]
		meter.add_theme_color_override("font_color", Color(0.18, 0.72, 0.44) if bool(res["solved"]) else TFThemeHelper.ink_color(_is_dark))
		if bool(res["solved"]):
			_status_lbl.text = "Gimbal arms perfectly level!"
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("snap_chime", 1.1)
			puzzle_solved.emit("balance_align")

	for w in _cfg.get("weights", []):
		var wid: String = str(w["id"])
		var start_p: int = int(w.get("pos", 1))
		_balance_pos[wid] = start_p
		var lbl := Label.new()
		lbl.text = "Mass %s (%d kg) — Notch %d" % [wid.to_upper(), int(w["mass"]), start_p]
		lbl.add_theme_color_override("font_color", TFThemeHelper.ink_color(_is_dark))
		_content.add_child(lbl)

		var sl := HSlider.new()
		sl.min_value = int(w.get("min", 1))
		sl.max_value = int(w.get("max", 5))
		sl.step = 1
		sl.value = start_p
		sl.custom_minimum_size = Vector2(0, 56)
		sl.value_changed.connect(func(v: float):
			_balance_pos[wid] = int(v)
			lbl.text = "Mass %s (%d kg) — Notch %d" % [wid.to_upper(), int(w["mass"]), int(v)]
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("dial_detent", 0.9 + v * 0.06)
			eval_fn.call()
		)
		_content.add_child(sl)
	eval_fn.call()


func _build_tumbler_dial() -> void:
	_title_lbl.text = "Lock Tumbler Dial"
	var mod: int = int(_cfg.get("steps", 8))
	var rings: Array = _cfg.get("rings", [])
	_status_lbl.text = "Rotate all %d concentric brass rings until each golden pin aligns!" % rings.size()
	_tumbler_steps.clear()

	var count_lbl := Label.new()
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.add_theme_font_size_override("font_size", 26)
	count_lbl.add_theme_color_override("font_color", TFThemeHelper.ink_color(_is_dark))
	_content.add_child(count_lbl)

	var ring_btns: Array[Button] = []
	var refresh_fn := func():
		var res: Dictionary = TFPuzzleLogic.evaluate_tumbler(_cfg, _tumbler_steps)
		count_lbl.text = "Pins Aligned: %d / %d" % [int(res["aligned_count"]), rings.size()]
		for i in rings.size():
			var cur: int = int(_tumbler_steps[i])
			var tgt: int = int(rings[i]["target"])
			var aligned: bool = (cur == tgt)
			ring_btns[i].text = "%s Ring: %d / %d  %s" % [
				str(rings[i]["id"]).capitalize(), cur, mod, "[LOCKED]" if aligned else "(Target %d)" % tgt
			]
			TFThemeHelper.style_button(ring_btns[i], Color(0.20, 0.62, 0.44) if aligned else Color(0.66, 0.48, 0.22), Color.WHITE, 22)
		if bool(res["solved"]):
			_status_lbl.text = "All golden alignment pins dropped!"
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("snap_chime", 1.2)
			puzzle_solved.emit("tumbler_dial")

	for i in rings.size():
		_tumbler_steps.append(int(rings[i].get("start", 0)))
		var b := Button.new()
		var idx: int = i
		b.pressed.connect(func():
			_tumbler_steps[idx] = (int(_tumbler_steps[idx]) + 1) % mod
			if has_node("/root/TFAudioManager"):
				get_node("/root/TFAudioManager").play_sfx("dial_detent", 0.95 + idx * 0.12)
				get_node("/root/TFAudioManager").haptic_tick(16)
			refresh_fn.call()
		)
		ring_btns.append(b)
		_content.add_child(b)
	refresh_fn.call()
