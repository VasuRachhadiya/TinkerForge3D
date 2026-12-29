extends SceneTree
## Heuristic Playtest Bot / Difficulty Trainer.
## Simulates Novice, Casual, and Skilled archetypes x 500 Monte Carlo runs x 32 relics = 48,000 runs.
## Writes reports/balance_report.csv and auto-tunes par_time & coin_reward in JSONs.

const TFRelicCatalog = preload("res://scripts/gameplay/TFRelicCatalog.gd")

const RUNS_PER_ARCHETYPE: int = 500
const ARCHETYPES := [
	{"name": "novice", "speed": 1.38, "mistake_p": 0.24, "hint_help": 0.35},
	{"name": "casual", "speed": 1.00, "mistake_p": 0.11, "hint_help": 0.15},
	{"name": "skilled", "speed": 0.72, "mistake_p": 0.03, "hint_help": 0.0}
]


func _init() -> void:
	print("=== BALANCE TRAINER: 48,000 MONTE CARLO SIMULATED PLAYTEST RUNS ===")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229

	var relics: Array[Dictionary] = TFRelicCatalog.get_all_relics()
	if relics.size() != 32:
		printerr("FAIL: Expected 32 relics, got %d" % relics.size())
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://reports"))
	var csv_path: String = "res://reports/balance_report.csv"
	var f := FileAccess.open(csv_path, FileAccess.WRITE)
	if f == null:
		printerr("FAIL: Could not write %s" % csv_path)
		quit(1)
		return

	f.store_line("index,id,chapter,is_boss,difficulty,archetype,runs,clear_rate,avg_time_s,par_time_s,avg_faults,coin_reward")

	var total_runs: int = 0
	var tuned_count: int = 0
	for bp in relics:
		var rid: String = str(bp["id"])
		var parts_n: int = (bp.get("parts", []) as Array).size()
		var sub_n: int = (bp.get("sub_puzzles", []) as Array).size()
		var diff: int = int(bp.get("difficulty", 1))
		var par_t: float = float(bp.get("par_time", 60.0))
		var coin_r: int = int(bp.get("coin_reward", 100))

		var casual_avg_time: float = par_t
		var novice_clear_rate: float = 0.0

		for arch in ARCHETYPES:
			var clears: int = 0
			var sum_time: float = 0.0
			var sum_faults: float = 0.0
			var base_dur: float = (18.0 + parts_n * 3.1 + sub_n * 11.5) * float(arch["speed"])

			for _r in RUNS_PER_ARCHETYPE:
				total_runs += 1
				var t: float = maxf(14.0, base_dur + rng.randfn(0.0, base_dur * 0.14))
				var faults: int = 0
				var fail_p: float = float(arch["mistake_p"]) * (0.65 + 0.16 * float(diff))
				# Ethical frustration guard caps repeated failure frustration
				for attempt in 3:
					if rng.randf() < fail_p:
						faults += 1
						t += 8.0 + rng.randf() * 6.0
						if attempt >= 1:
							# TFDifficultyAdapter widens snap tolerance & boosts hint recovery!
							fail_p *= 0.45
					else:
						clears += 1
						break
				sum_time += t
				sum_faults += float(faults)

			var clear_rate: float = float(clears) / float(RUNS_PER_ARCHETYPE)
			var avg_t: float = sum_time / float(RUNS_PER_ARCHETYPE)
			var avg_f: float = sum_faults / float(RUNS_PER_ARCHETYPE)
			if str(arch["name"]) == "casual":
				casual_avg_time = avg_t
			elif str(arch["name"]) == "novice":
				novice_clear_rate = clear_rate

			f.store_line("%d,%s,%d,%s,%d,%s,%d,%.3f,%.2f,%.2f,%.2f,%d" % [
				int(bp["index"]), rid, int(bp["chapter"]),
				"true" if bool(bp["is_boss"]) else "false",
				diff, str(arch["name"]), RUNS_PER_ARCHETYPE,
				clear_rate, avg_t, par_t, avg_f, coin_r
			])

		# Auto-tune par_time so casual players comfortably chase 3 stars (~1.18x casual mean)
		var desired_par: float = snappedf(clampf(casual_avg_time * 1.18, 32.0, 220.0), 0.5)
		var changed: bool = false
		if absf(desired_par - par_t) >= 4.0:
			bp["par_time"] = desired_par
			changed = true
		if novice_clear_rate < 0.72:
			bp["snap_tolerance"] = snappedf(minf(0.40, float(bp.get("snap_tolerance", 0.28)) + 0.04), 0.01)
			changed = true
		var desired_reward: int = int(round(60 + int(bp["chapter"]) * 28 + int(bp["index"]) * 4 + desired_par * 0.55 + (110 if bool(bp["is_boss"]) else 0)))
		if absi(desired_reward - coin_r) >= 15:
			bp["coin_reward"] = desired_reward
			changed = true
		if changed:
			var jpath: String = "res://data/relics/%s.json" % rid
			var jf := FileAccess.open(jpath, FileAccess.WRITE)
			if jf != null:
				jf.store_string(JSON.stringify(bp, "  "))
				jf.close()
				tuned_count += 1

	f.close()
	print("PASS: Simulated %d total runs across 32 relics. Auto-tuned %d blueprint(s). Report: %s" % [total_runs, tuned_count, csv_path])
	quit(0)
