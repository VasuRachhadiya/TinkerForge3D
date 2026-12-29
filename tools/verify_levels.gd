extends SceneTree
## Headless Dependency & Solvability Solver for all 32 Relic Blueprints.
## Run: godot_console --headless --path . --script tools/verify_levels.gd

const TFPuzzleLogic = preload("res://scripts/gameplay/TFPuzzleLogic.gd")
const TFRelicCatalog = preload("res://scripts/gameplay/TFRelicCatalog.gd")


func _init() -> void:
	print("=== VERIFY LEVELS: 32 RELIC DAG & SUB-PUZZLE SOLVER ===")
	var relics: Array[Dictionary] = TFRelicCatalog.get_all_relics()
	if relics.size() != 32:
		printerr("FAIL: Expected 32 relics, found %d" % relics.size())
		quit(1)
		return

	var errors: int = 0
	for bp in relics:
		var rid: String = str(bp.get("id", "unknown"))
		var parts: Array = bp.get("parts", [])
		var dag: Dictionary = TFPuzzleLogic.validate_dag(parts)
		if not bool(dag["ok"]):
			printerr("FAIL [%s] DAG: %s" % [rid, str(dag["error"])])
			errors += 1
			continue

		# Simulate forward disassembly using topological order
		var detached: Dictionary = {}
		var solvent: Dictionary = {}
		for pid in dag["detach_order"]:
			var p: Dictionary = _find_part(parts, str(pid))
			if bool(p.get("requires_solvent", false)):
				solvent[str(pid)] = true
			var chk: Dictionary = TFPuzzleLogic.can_detach_part(p, detached, solvent)
			if not bool(chk["ok"]):
				printerr("FAIL [%s] Cannot detach %s in topo order: %s" % [rid, pid, str(chk)])
				errors += 1
				break
			detached[str(pid)] = true

		# Simulate reverse reassembly order
		var installed: Dictionary = {}
		for pid in dag["reassemble_order"]:
			var p2: Dictionary = _find_part(parts, str(pid))
			var chk2: Dictionary = TFPuzzleLogic.can_reassemble_part(p2, parts, installed)
			if not bool(chk2["ok"]):
				printerr("FAIL [%s] Cannot reassemble %s in reverse order: %s" % [rid, pid, str(chk2)])
				errors += 1
				break
			installed[str(pid)] = true

		# Validate every sub-puzzle mathematically
		var pcfg: Dictionary = bp.get("puzzle_config", {})
		for pz in bp.get("sub_puzzles", []):
			var pzs: String = str(pz)
			if not pcfg.has(pzs):
				printerr("FAIL [%s] Missing puzzle_config for %s" % [rid, pzs])
				errors += 1
				continue
			var c: Dictionary = pcfg[pzs]
			match pzs:
				"rust_scrub":
					var th: float = float(c.get("threshold", 0.0))
					if th < 0.7 or th > 1.0:
						printerr("FAIL [%s] Invalid rust threshold %.2f" % [rid, th])
						errors += 1
				"gear_train":
					var sol: Array = c.get("sol", [])
					if sol.size() != 2:
						printerr("FAIL [%s] Missing gear_train solution" % rid)
						errors += 1
					else:
						var gr: Dictionary = TFPuzzleLogic.evaluate_gear_train(
							int(sol[0]), int(sol[1]),
							bool(c.get("use_idler", false)),
							float(c.get("target_ratio", 1.0)),
							int(c.get("target_dir", -1))
						)
						if not bool(gr["solved"]):
							printerr("FAIL [%s] gear_train solution invalid: %s" % [rid, str(gr)])
							errors += 1
				"circuit_route":
					var tiles: Array = c.get("tiles", [])
					var sol_rots: Array = []
					for t in tiles:
						sol_rots.append(int(t.get("sol", 0)))
					var cr: Dictionary = TFPuzzleLogic.evaluate_circuit(c, sol_rots)
					if not bool(cr["solved"]):
						printerr("FAIL [%s] circuit_route solution failed BFS: %s" % [rid, str(cr)])
						errors += 1
				"balance_align":
					var pos_map: Dictionary = {}
					for w in c.get("weights", []):
						pos_map[str(w["id"])] = int(w.get("target", 1))
					var br: Dictionary = TFPuzzleLogic.evaluate_balance(c, pos_map)
					if not bool(br["solved"]):
						printerr("FAIL [%s] balance_align solution torque != 0: %s" % [rid, str(br)])
						errors += 1
				"tumbler_dial":
					var tgt_steps: Array = []
					for r in c.get("rings", []):
						tgt_steps.append(int(r.get("target", 0)))
					var tr: Dictionary = TFPuzzleLogic.evaluate_tumbler(c, tgt_steps)
					if not bool(tr["solved"]):
						printerr("FAIL [%s] tumbler_dial solution failed" % rid)
						errors += 1

	if errors == 0:
		print("PASS: All 32/32 Relic DAGs and all sub-puzzles verified mathematically solvable!")
		quit(0)
	else:
		printerr("FAIL: %d verification error(s) found." % errors)
		quit(1)


func _find_part(parts: Array, pid: String) -> Dictionary:
	for p in parts:
		if str(p.get("id", "")) == pid:
			return p
	return {}
