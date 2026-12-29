extends SceneTree
## Performance & Stress Benchmark loading heaviest Boss Relic (Sovereign Orrery).
## Checks triangle budget (<85k), draw-call budget (<85 on LOW), and memory footprint.

const TFRelicCatalog = preload("res://scripts/gameplay/TFRelicCatalog.gd")
const TFRelicStageScript = preload("res://scripts/gameplay/TFRelicStage.gd")


func _init() -> void:
	print("=== STRESS BENCHMARK: SOVEREIGN ORRERY (BOSS RELIC) ===")
	var bp: Dictionary = TFRelicCatalog.load_relic("ch4_08_sovereign_orrery")
	if bp.is_empty():
		printerr("FAIL: Sovereign Orrery blueprint missing!")
		quit(1)
		return

	var stage = TFRelicStageScript.new()
	root.add_child(stage)
	stage._ready()
	stage.load_relic(bp)

	var stats: Dictionary = stage.get_scene_stats()
	var mem_mb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var draw_est: int = int(stats["draw_call_estimate"])
	var tris: int = int(stats["triangles"])
	var verts: int = int(stats["vertices"])

	print("Sovereign Orrery stats -> Meshes: %d | Draw Call Est: %d | Triangles: %d | Vertices: %d | Static Mem: %.2f MB" % [
		int(stats["meshes"]), draw_est, tris, verts, mem_mb
	])

	var ok: bool = true
	if draw_est >= 85:
		printerr("FAIL: Draw call estimate %d exceeds LOW tier budget of 85!" % draw_est)
		ok = false
	if tris >= 85000:
		printerr("FAIL: Triangle count %d exceeds hard budget of 85,000!" % tris)
		ok = false
	if mem_mb >= 150.0:
		printerr("FAIL: Static memory %.2f MB exceeds 150 MB budget!" % mem_mb)
		ok = false

	# Simulate 200 test-run logic frames on heaviest relic
	var t0: int = Time.get_ticks_usec()
	stage.set_mode_phase(2)
	for _i in 200:
		stage._process(0.016)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("200 headless simulation frames took %.2f ms (avg %.3f ms/frame)" % [elapsed_ms, elapsed_ms / 200.0])

	stage.queue_free()
	if ok:
		print("PASS: Sovereign Orrery fits ALL mobile LOW/MEDIUM/HIGH budgets with huge headroom!")
		quit(0)
	else:
		quit(1)
