class_name TFRelicStage
extends Node3D
## Sunlit Artisan Watchmaker Studio 3D stage:
## Handles orbit/zoom camera, DAG disassembly, solvent brushing, X-Ray peek,
## reverse reassembly, live physics Test Run animations, and tactile particles.

signal part_detached(part_id: String, part_label: String)
signal part_blocked(part_id: String, reason: String, blockers: Array)
signal part_installed(part_id: String, part_label: String)
signal part_tightened(part_id: String)
signal part_selected_for_scrub(part_id: String)
signal disassembly_complete
signal reassembly_complete
signal test_run_finished(passed: bool, faults: Array)
signal status_hint(text: String)

var mats: TFMaterialLibrary
var blueprint: Dictionary = {}

var _pivot: Node3D
var _camera: Camera3D
var _sun: DirectionalLight3D
var _env: WorldEnvironment
var _bench_mesh: MeshInstance3D
var _relic_root: Node3D
var _fx_sparks: CPUParticles3D
var _fx_steam: CPUParticles3D
var _fx_dust: CPUParticles3D

var _part_nodes: Dictionary = {} # part_id -> { node, mesh, base_pos, base_mat, part_data }
var _detached_ids: Dictionary = {}
var _solvent_done_ids: Dictionary = {}
var _installed_ids: Dictionary = {}
var _tightened_ids: Dictionary = {}
var _cleaned_progress: Dictionary = {} # part_id -> 0..1

var _orbit_yaw: float = 0.45
var _orbit_pitch: float = -0.58
var _orbit_dist: float = 3.65
var _target_focus := Vector3(0.0, 0.22, 0.0)
var _shake_amount: float = 0.0
var _xray_timer: float = 0.0
var _test_running: bool = false
var _test_elapsed: float = 0.0
var _test_will_pass: bool = false
var _test_faults: Array = []
var _auto_turntable: bool = false
var _dragging: bool = false
var _drag_moved: float = 0.0
var _last_tap_ms: int = 0
var _touch_points: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _mode_phase: int = 0 # mirrors TFGameState.RelicPhase
var _solvent_tool_active: bool = false


func _ready() -> void:
	mats = TFMaterialLibrary.new()
	_build_studio_environment()
	_build_particles()
	if is_inside_tree() and has_node("/root/TFQualityManager"):
		get_node("/root/TFQualityManager").tier_changed.connect(func(_t): _apply_quality_to_scene())
	_apply_quality_to_scene()
	_update_camera(0.0)


func _build_studio_environment() -> void:
	# Warm sunlit directional light + cool sky hemisphere fill
	_env = WorldEnvironment.new()
	var env_res := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.40, 0.66, 0.86)
	sky_mat.sky_horizon_color = Color(0.98, 0.92, 0.82)
	sky_mat.ground_bottom_color = Color(0.84, 0.80, 0.72)
	sky_mat.ground_horizon_color = Color(0.96, 0.90, 0.79)
	sky_mat.sun_angle_max = 22.0
	sky.sky_material = sky_mat
	env_res.sky = sky
	env_res.background_mode = Environment.BG_SKY
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_energy = 0.85
	env_res.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.environment = env_res
	add_child(_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.94, 0.84)
	_sun.light_energy = 1.45
	_sun.rotation_degrees = Vector3(-52.0, 34.0, 0.0)
	_sun.shadow_enabled = true
	add_child(_sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.72, 0.84, 1.0)
	fill.light_energy = 0.42
	fill.rotation_degrees = Vector3(-28.0, -145.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)

	# Artisan Watchmaker workbench plinth
	_bench_mesh = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.75
	bm.bottom_radius = 1.88
	bm.height = 0.30
	bm.radial_segments = 32
	_bench_mesh.mesh = bm
	_bench_mesh.position = Vector3(0.0, -0.25, 0.0)
	var skin: String = "walnut"
	if is_inside_tree() and has_node("/root/TFGameState"):
		skin = str(get_node("/root/TFGameState").active_skin)
	_bench_mesh.material_override = mats.make_walnut(skin)
	add_child(_bench_mesh)

	# Brass apron trim ring around workbench
	var trim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.72
	tm.outer_radius = 1.80
	tm.rings = 32
	tm.ring_segments = 8
	trim.mesh = tm
	trim.position = Vector3(0.0, -0.10, 0.0)
	trim.material_override = mats.make_brushed_metal("bench_brass", Color(0.84, 0.65, 0.28))
	add_child(trim)

	# Soft brass tool mat inlay on top of bench
	var mat_inlay := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 1.28
	mm.bottom_radius = 1.28
	mm.height = 0.02
	mm.radial_segments = 32
	mat_inlay.mesh = mm
	mat_inlay.position = Vector3(0.0, -0.095, 0.0)
	mat_inlay.material_override = mats.make_enamel("workmat_sage", Color(0.24, 0.38, 0.36))
	add_child(mat_inlay)

	_relic_root = Node3D.new()
	_relic_root.name = "RelicRoot"
	add_child(_relic_root)

	_pivot = Node3D.new()
	add_child(_pivot)
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.near = 0.1
	_camera.far = 45.0
	_pivot.add_child(_camera)


func _build_particles() -> void:
	_fx_sparks = _make_burst_emitter(Color(1.0, 0.84, 0.36), 0.055, 22, 0.65)
	_fx_sparks.position = Vector3(0.0, 0.35, 0.0)
	add_child(_fx_sparks)

	_fx_steam = _make_burst_emitter(Color(0.95, 0.96, 0.98, 0.72), 0.16, 16, 0.95)
	_fx_steam.gravity = Vector3(0.0, 1.8, 0.0)
	_fx_steam.position = Vector3(0.0, 0.42, 0.0)
	add_child(_fx_steam)

	_fx_dust = _make_burst_emitter(Color(0.74, 0.44, 0.22), 0.045, 14, 0.50)
	_fx_dust.position = Vector3(0.0, 0.30, 0.0)
	add_child(_fx_dust)


func _make_burst_emitter(col: Color, radius: float, amount: int, lifetime: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = amount
	p.lifetime = lifetime
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 4
	p.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.material_override = m
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 58.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0.0, -3.5, 0.0)
	return p


func _apply_quality_to_scene() -> void:
	if not is_inside_tree() or not has_node("/root/TFQualityManager"):
		return
	var prof: Dictionary = get_node("/root/TFQualityManager").get_active_profile()
	if _sun != null:
		_sun.shadow_enabled = bool(prof.get("shadows_enabled", true))
	if _env != null and _env.environment != null:
		_env.environment.glow_enabled = bool(prof.get("glow_enabled", false))
		_env.environment.glow_intensity = 0.35
	var ratio: float = float(prof.get("particle_ratio", 0.75))
	if _fx_sparks != null:
		_fx_sparks.amount = maxi(6, int(22 * ratio))
	if _fx_steam != null:
		_fx_steam.amount = maxi(4, int(16 * ratio))
	if _fx_dust != null:
		_fx_dust.amount = maxi(4, int(14 * ratio))


func refresh_bench_skin(skin_id: String) -> void:
	if _bench_mesh != null:
		_bench_mesh.material_override = mats.make_walnut(skin_id)


func load_relic(bp: Dictionary) -> void:
	blueprint = bp.duplicate(true)
	_detached_ids.clear()
	_solvent_done_ids.clear()
	_installed_ids.clear()
	_tightened_ids.clear()
	_cleaned_progress.clear()
	_part_nodes.clear()
	_test_running = false
	_xray_timer = 0.0
	_mode_phase = 0

	for ch in _relic_root.get_children():
		ch.queue_free()

	var accent := Color(str(bp.get("accent_color", "#C99A3B")))
	var enamel := Color(str(bp.get("enamel_color", "#2A6D70")))
	var chassis := TFMeshBuilder.build_relic_chassis(str(bp.get("shape_type", "watch")), mats, accent, enamel)
	_relic_root.add_child(chassis)

	for p in bp.get("parts", []):
		var pid: String = str(p["id"])
		var pos_arr: Array = p.get("pos", [0, 0.2, 0])
		var base_pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))

		var body := StaticBody3D.new()
		body.name = pid
		body.position = base_pos
		body.set_meta("part_id", pid)

		var mi := MeshInstance3D.new()
		mi.mesh = TFMeshBuilder.build_mesh_for_part(p)
		var part_mat := mats.make_part_material(str(p.get("material", "brass")), accent, enamel, float(p.get("rust_level", 0.0)))
		mi.material_override = part_mat
		body.add_child(mi)

		var col := CollisionShape3D.new()
		var sz: Array = p.get("size", [0.3, 0.2, 0.3])
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(float(sz[0]), 0.24), maxf(float(sz[1]), 0.22), maxf(float(sz[2]), 0.24))
		col.shape = box
		body.add_child(col)

		_relic_root.add_child(body)
		_part_nodes[pid] = {
			"body": body,
			"mesh": mi,
			"base_pos": base_pos,
			"base_mat": part_mat,
			"data": p
		}
		_installed_ids[pid] = true # starts assembled for disassembly!
		_tightened_ids[pid] = false # loosened during restore
	reset_camera()


func set_mode_phase(phase: int) -> void:
	_mode_phase = phase
	if phase == TFGameState.RelicPhase.REASSEMBLE:
		# Reset installed set so player snaps detached parts back in reverse order
		_installed_ids.clear()
		_tightened_ids.clear()
		for pid in _part_nodes.keys():
			var rec: Dictionary = _part_nodes[pid]
			rec["body"].visible = false
			rec["body"].position = rec["base_pos"] + Vector3(0.0, 0.9, 0.0)


func set_solvent_active(active: bool) -> void:
	_solvent_tool_active = active


func set_turntable(enabled: bool) -> void:
	_auto_turntable = enabled


func set_lighting_preset(preset: String) -> void:
	if _sun == null or _env == null:
		return
	match preset:
		"sunset":
			_sun.light_color = Color(1.0, 0.74, 0.48)
			_sun.light_energy = 1.65
			_sun.rotation_degrees = Vector3(-24.0, 62.0, 0.0)
		"studio_cool":
			_sun.light_color = Color(0.86, 0.94, 1.0)
			_sun.light_energy = 1.35
			_sun.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
		_:
			_sun.light_color = Color(1.0, 0.94, 0.84)
			_sun.light_energy = 1.45
			_sun.rotation_degrees = Vector3(-52.0, 34.0, 0.0)


func activate_xray(duration_sec: float = 15.0) -> void:
	_xray_timer = duration_sec
	var xray_mat := mats.make_xray_hint(Color(0.32, 0.90, 0.96))
	for pid in _part_nodes.keys():
		var rec: Dictionary = _part_nodes[pid]
		var kind: String = str(rec["data"].get("kind", ""))
		if kind in ["glass", "plate", "wing"]:
			rec["mesh"].material_override = xray_mat
	status_hint.emit("X-Ray Peek active (%.0fs)" % duration_sec)


func apply_rust_scrub_visual(progress: float) -> void:
	var p: float = clampf(progress, 0.0, 1.0)
	for pid in _part_nodes.keys():
		var rec: Dictionary = _part_nodes[pid]
		var m: Material = rec["base_mat"]
		if m is ShaderMaterial and m.shader != null and m.shader.resource_path.ends_with("rust_dissolve.gdshader"):
			m.set_shader_parameter("clean_progress", p)
			m.set_shader_parameter("glint_pulse", 1.0 if p >= 0.92 else 0.35)
	if _fx_dust != null and not DisplayServer.get_name() == "headless":
		_fx_dust.restart()


func trigger_part_action_by_id(pid: String) -> bool:
	if not _part_nodes.has(pid):
		return false
	var rec: Dictionary = _part_nodes[pid]
	var data: Dictionary = rec["data"]

	if _mode_phase == TFGameState.RelicPhase.INSPECT_DISASSEMBLE:
		# Allow solvent application if needed
		if bool(data.get("requires_solvent", false)) and not _solvent_done_ids.has(pid):
			if _solvent_tool_active:
				_solvent_done_ids[pid] = true
				_emit_fx(_fx_dust, rec["body"].global_position)
				_play_sfx("air_hiss", 1.05)
				status_hint.emit("Solvent cleared corrosion on %s!" % str(data["label"]))
				return true
			else:
				_pulse_blocker(pid)
				_play_sfx("clunk", 0.9)
				status_hint.emit("Corroded! Toggle Solvent Brush first.")
				part_blocked.emit(pid, "needs_solvent", [pid])
				return false

		var check: Dictionary = TFPuzzleLogic.can_detach_part(data, _detached_ids, _solvent_done_ids)
		if not bool(check["ok"]):
			for b_id in check.get("blockers", []):
				_pulse_blocker(str(b_id))
			_shake_amount = 0.06
			_play_sfx("clunk", 0.85)
			status_hint.emit("Blocked! Remove highlighted part(s) first.")
			part_blocked.emit(pid, str(check["reason"]), check["blockers"])
			return false

		_detached_ids[pid] = true
		_installed_ids.erase(pid)
		_animate_detach(rec["body"])
		_play_sfx("ratchet" if str(data["kind"]) == "bolt" else "tray_clink", 0.92 + float(_detached_ids.size()) * 0.05)
		_haptic(20)
		part_detached.emit(pid, str(data["label"]))
		if _detached_ids.size() >= _part_nodes.size():
			disassembly_complete.emit()
		return true

	elif _mode_phase == TFGameState.RelicPhase.REASSEMBLE:
		return install_next_or_part(pid)

	elif _mode_phase == TFGameState.RelicPhase.RESTORE_SOLVE:
		part_selected_for_scrub.emit(pid)
		return true

	return false


func install_next_or_part(pid: String) -> bool:
	if not _part_nodes.has(pid):
		return false
	var rec: Dictionary = _part_nodes[pid]
	var data: Dictionary = rec["data"]
	var check: Dictionary = TFPuzzleLogic.can_reassemble_part(data, blueprint.get("parts", []), _installed_ids)
	if not bool(check["ok"]):
		_play_sfx("clunk", 0.82)
		_shake_amount = 0.05
		status_hint.emit("Seat inner component first!")
		return false

	_installed_ids[pid] = true
	_tightened_ids[pid] = true
	var body: StaticBody3D = rec["body"]
	body.visible = true
	body.position = rec["base_pos"] + Vector3(0.0, 0.85, 0.0)
	if DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.tween_property(body, "position", rec["base_pos"], 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		body.position = rec["base_pos"]
	_emit_fx(_fx_sparks, rec["base_pos"] + Vector3(0.0, 0.15, 0.0))
	_play_sfx("snap_chime", 0.90 + float(_installed_ids.size()) * 0.06)
	_haptic(24)
	part_installed.emit(pid, str(data["label"]))
	part_tightened.emit(pid)
	if _installed_ids.size() >= _part_nodes.size():
		reassembly_complete.emit()
	return true


func auto_detach_next_hint() -> String:
	for p in blueprint.get("parts", []):
		var pid: String = str(p["id"])
		if _detached_ids.has(pid):
			continue
		if bool(p.get("requires_solvent", false)) and not _solvent_done_ids.has(pid):
			_pulse_blocker(pid)
			return "Apply Solvent to %s" % str(p["label"])
		var chk: Dictionary = TFPuzzleLogic.can_detach_part(p, _detached_ids, _solvent_done_ids)
		if bool(chk["ok"]):
			_pulse_blocker(pid)
			return "Next part: %s" % str(p["label"])
	return ""


func get_next_reassemble_part_id() -> String:
	for p in blueprint.get("parts", []):
		var pid: String = str(p["id"])
		if _installed_ids.has(pid):
			continue
		var chk: Dictionary = TFPuzzleLogic.can_reassemble_part(p, blueprint.get("parts", []), _installed_ids)
		if bool(chk["ok"]):
			return pid
	return ""


func get_remaining_detach_parts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in blueprint.get("parts", []):
		if not _detached_ids.has(str(p["id"])):
			out.append(p)
	return out


func get_remaining_install_parts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in blueprint.get("parts", []):
		if not _installed_ids.has(str(p["id"])):
			out.append(p)
	return out


func get_detached_count() -> int:
	return _detached_ids.size()


func get_installed_count() -> int:
	return _installed_ids.size()


func get_total_parts_count() -> int:
	return _part_nodes.size()


func start_test_run(puzzle_states: Dictionary, force_loose_fault: bool = false) -> void:
	var tight: Dictionary = _tightened_ids.duplicate()
	if force_loose_fault and tight.has("bolt_1"):
		tight.erase("bolt_1")
	var eval: Dictionary = TFPuzzleLogic.evaluate_test_run(blueprint, tight, puzzle_states, _installed_ids)
	_test_will_pass = bool(eval["passed"])
	_test_faults = eval["faults"]
	_test_running = true
	_test_elapsed = 0.0
	_play_sfx("ignite", 1.0)
	_emit_fx(_fx_steam, Vector3(0.0, 0.35, 0.0))
	if has_node("/root/TFAudioManager"):
		get_node("/root/TFAudioManager").duck_music(2.2, -9.0)


func set_active_camera(active: bool) -> void:
	if _camera != null:
		_camera.current = active


func get_active_camera() -> Camera3D:
	return _camera


func reset_camera() -> void:
	_orbit_yaw = 0.52
	_orbit_pitch = -0.50
	_orbit_dist = 4.35
	_target_focus = Vector3(0.0, 0.08, 0.0)


func get_scene_stats() -> Dictionary:
	var mesh_count: int = 0
	var tri_est: int = 0
	var vert_est: int = 0
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.visible and cur.mesh != null:
			mesh_count += 1
			var m: Mesh = cur.mesh
			if m is ArrayMesh:
				for s in m.get_surface_count():
					var arr: Array = m.surface_get_arrays(s)
					if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
						var vc: int = arr[Mesh.ARRAY_VERTEX].size()
						vert_est += vc
						if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null and arr[Mesh.ARRAY_INDEX].size() > 0:
							tri_est += int(arr[Mesh.ARRAY_INDEX].size() / 3)
						else:
							tri_est += int(vc / 3)
			else:
				var faces: PackedVector3Array = m.get_faces()
				tri_est += int(faces.size() / 3)
				vert_est += faces.size()
		for c in cur.get_children():
			stack.append(c)
	return {
		"draw_call_estimate": mesh_count + 4,
		"meshes": mesh_count,
		"triangles": tri_est,
		"vertices": vert_est
	}


func _animate_detach(body: StaticBody3D) -> void:
	if DisplayServer.get_name() == "headless":
		body.visible = false
		return
	var start_pos: Vector3 = body.position
	var tw := create_tween()
	tw.tween_property(body, "position", start_pos + Vector3(0.0, 0.85, 0.0), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(body, "rotation_degrees:y", body.rotation_degrees.y + 360.0, 0.28)
	tw.tween_property(body, "scale", Vector3.ONE * 0.05, 0.14)
	tw.tween_callback(func():
		body.visible = false
		body.scale = Vector3.ONE
	)


func _pulse_blocker(pid: String) -> void:
	if not _part_nodes.has(pid):
		return
	var rec: Dictionary = _part_nodes[pid]
	var m: Material = rec["mesh"].material_override
	if m is ShaderMaterial:
		m.set_shader_parameter("rim_highlight", 1.8)
		if DisplayServer.get_name() != "headless":
			get_tree().create_timer(1.1).timeout.connect(func():
				if is_instance_valid(m):
					m.set_shader_parameter("rim_highlight", 0.0)
			)


func _emit_fx(emitter: CPUParticles3D, world_pos: Vector3) -> void:
	if emitter == null or DisplayServer.get_name() == "headless":
		return
	emitter.global_position = world_pos
	emitter.restart()


func _play_sfx(name: String, pitch: float = 1.0) -> void:
	if has_node("/root/TFAudioManager"):
		get_node("/root/TFAudioManager").play_sfx(name, pitch)


func _haptic(ms: int) -> void:
	if has_node("/root/TFAudioManager"):
		get_node("/root/TFAudioManager").haptic_tick(ms)


func _process(delta: float) -> void:
	if _auto_turntable:
		_orbit_yaw += delta * 0.48
	if _xray_timer > 0.0:
		_xray_timer -= delta
		if _xray_timer <= 0.0:
			for pid in _part_nodes.keys():
				var rec: Dictionary = _part_nodes[pid]
				rec["mesh"].material_override = rec["base_mat"]
	if _shake_amount > 0.0:
		_shake_amount = maxf(0.0, _shake_amount - delta * 0.35)
	if _test_running:
		_step_test_run(delta)
	_update_camera(delta)


func _step_test_run(delta: float) -> void:
	_test_elapsed += delta
	var speed: float = 3.8 if _test_will_pass else (1.5 if _test_elapsed < 1.3 else 0.25)
	for pid in _part_nodes.keys():
		var rec: Dictionary = _part_nodes[pid]
		var kind: String = str(rec["data"].get("kind", ""))
		var body: Node3D = rec["body"]
		if not body.visible:
			continue
		if kind == "gear":
			body.rotation.y += delta * speed * (1.0 if pid == "gear_drive" else -1.5)
		elif kind == "dial" or kind == "wing":
			body.rotation.y += delta * speed * 0.7
			body.rotation.z = sin(_test_elapsed * 2.5) * 0.14
		elif kind == "core":
			body.position.y = rec["base_pos"].y + sin(_test_elapsed * 6.0) * 0.035

	var end_time: float = 3.6 if _test_will_pass else 2.2
	if not _test_will_pass and _test_elapsed > 1.3 and _test_elapsed < 1.38:
		_play_sfx("sputter", 1.0)
		_shake_amount = 0.12
		_emit_fx(_fx_dust, Vector3(0.0, 0.42, 0.0))
		if has_node("/root/TFAudioManager"):
			get_node("/root/TFAudioManager").haptic_double_buzz()

	if _test_elapsed >= end_time:
		_test_running = false
		if _test_will_pass:
			_play_sfx("victory", 1.0)
			_emit_fx(_fx_sparks, Vector3(0.0, 0.55, 0.0))
		else:
			if not _test_faults.is_empty():
				_pulse_blocker(str(_test_faults[0].get("part_id", "")))
		test_run_finished.emit(_test_will_pass, _test_faults)


func _update_camera(_delta: float) -> void:
	if _pivot == null or _camera == null:
		return
	var shake := Vector3(
		randf_range(-_shake_amount, _shake_amount),
		randf_range(-_shake_amount, _shake_amount),
		0.0
	)
	if _pivot.is_inside_tree():
		_pivot.global_position = _target_focus + shake
	else:
		_pivot.position = _target_focus + shake
	_pivot.rotation = Vector3(_orbit_pitch, _orbit_yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, _orbit_dist)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_points[event.index] = event.position
			if _touch_points.size() == 1:
				_dragging = true
				_drag_moved = 0.0
		else:
			var was_tap: bool = _touch_points.size() == 1 and _drag_moved < 18.0
			_touch_points.erase(event.index)
			if _touch_points.is_empty():
				_dragging = false
				_prev_pinch_dist = 0.0
			if was_tap:
				_handle_tap(event.position)
	elif event is InputEventScreenDrag:
		_touch_points[event.index] = event.position
		if _touch_points.size() == 2:
			var keys: Array = _touch_points.keys()
			var d: float = (_touch_points[keys[0]] as Vector2).distance_to(_touch_points[keys[1]])
			if _prev_pinch_dist > 0.0:
				_orbit_dist = clampf(_orbit_dist - (d - _prev_pinch_dist) * 0.008, 2.1, 6.2)
			_prev_pinch_dist = d
			_drag_moved += 30.0
		elif _dragging:
			_orbit_yaw -= event.relative.x * 0.0075
			_orbit_pitch = clampf(_orbit_pitch - event.relative.y * 0.006, -1.28, -0.18)
			_drag_moved += event.relative.length()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_orbit_dist = clampf(_orbit_dist - 0.25, 2.1, 6.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_orbit_dist = clampf(_orbit_dist + 0.25, 2.1, 6.2)


func _handle_tap(screen_pos: Vector2) -> void:
	if _camera == null:
		return
	var now: int = Time.get_ticks_msec()
	var is_double: bool = (now - _last_tap_ms) < 320
	_last_tap_ms = now

	var from: Vector3 = _camera.project_ray_origin(screen_pos)
	var to: Vector3 = from + _camera.project_ray_normal(screen_pos) * 18.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var col: Object = hit.get("collider", null)
		if col is StaticBody3D and col.has_meta("part_id"):
			var pid: String = str(col.get_meta("part_id"))
			if is_double:
				_target_focus = col.global_position
				_orbit_dist = 2.6
			else:
				trigger_part_action_by_id(pid)
	elif is_double:
		reset_camera()
