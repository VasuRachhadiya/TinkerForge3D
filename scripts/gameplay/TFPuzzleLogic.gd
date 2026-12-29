class_name TFPuzzleLogic
extends RefCounted
## Pure mathematical DAG & sub-puzzle solvers shared by live gameplay, bots, and unit tests.

const DIR_DX := [0, 1, 0, -1] # N, E, S, W
const DIR_DY := [-1, 0, 1, 0]
const DIR_OPP := [2, 3, 0, 1]


static func validate_dag(parts: Array) -> Dictionary:
	var by_id: Dictionary = {}
	for p in parts:
		if typeof(p) != TYPE_DICTIONARY or not p.has("id"):
			return {"ok": false, "error": "Invalid part entry"}
		var pid: String = str(p["id"])
		if by_id.has(pid):
			return {"ok": false, "error": "Duplicate part id: " + pid}
		by_id[pid] = p

	# Verify all dependencies exist
	for pid in by_id.keys():
		var deps: Array = by_id[pid].get("depends_on", [])
		for d in deps:
			if not by_id.has(str(d)):
				return {"ok": false, "error": "Missing dep '%s' on '%s'" % [str(d), pid]}

	# Kahn's topological sort to confirm zero cycles & full reachability
	var in_deg: Dictionary = {}
	var dependents: Dictionary = {}
	for pid in by_id.keys():
		in_deg[pid] = 0
		dependents[pid] = []
	for pid in by_id.keys():
		for d in by_id[pid].get("depends_on", []):
			var ds: String = str(d)
			in_deg[pid] = int(in_deg[pid]) + 1
			dependents[ds].append(pid)

	var queue: Array[String] = []
	for pid in by_id.keys():
		if int(in_deg[pid]) == 0:
			queue.append(pid)

	var topo: Array[String] = []
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		topo.append(cur)
		for nxt in dependents[cur]:
			in_deg[nxt] = int(in_deg[nxt]) - 1
			if int(in_deg[nxt]) == 0:
				queue.append(nxt)

	if topo.size() != by_id.size():
		return {"ok": false, "error": "Cycle detected in dependency graph", "topo": topo}

	# Verify reverse reassembly order is valid (every dep must be installed before a part? Wait:
	# During DISASSEMBLY, bolts (layer 0, depends_on=[]) come off FIRST, then plate (depends_on=bolts).
	# During REASSEMBLY, plate goes back FIRST, then bolts lock it down — exact reverse topo order!)
	return {"ok": true, "error": "", "detach_order": topo, "reassemble_order": _reversed(topo)}


static func _reversed(arr: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for i in range(arr.size() - 1, -1, -1):
		out.append(arr[i])
	return out


static func can_detach_part(part: Dictionary, detached_ids: Dictionary, solvent_done_ids: Dictionary) -> Dictionary:
	var pid: String = str(part.get("id", ""))
	if detached_ids.has(pid):
		return {"ok": false, "reason": "already_detached", "blockers": []}
	if bool(part.get("requires_solvent", false)) and not solvent_done_ids.has(pid):
		return {"ok": false, "reason": "needs_solvent", "blockers": [pid]}
	var blockers: Array[String] = []
	for d in part.get("depends_on", []):
		var ds: String = str(d)
		if not detached_ids.has(ds):
			blockers.append(ds)
	if not blockers.is_empty():
		return {"ok": false, "reason": "blocked", "blockers": blockers}
	return {"ok": true, "reason": "", "blockers": []}


static func can_reassemble_part(part: Dictionary, all_parts: Array, installed_ids: Dictionary) -> Dictionary:
	var pid: String = str(part.get("id", ""))
	if installed_ids.has(pid):
		return {"ok": false, "reason": "already_installed", "blockers": []}
	# Reverse dependency: any part that depends on `pid` must already be seated inside first.
	var blockers: Array[String] = []
	for other in all_parts:
		var oid: String = str(other.get("id", ""))
		if oid == pid:
			continue
		for d in other.get("depends_on", []):
			if str(d) == pid and not installed_ids.has(oid):
				blockers.append(oid)
	if not blockers.is_empty():
		return {"ok": false, "reason": "install_inner_first", "blockers": blockers}
	return {"ok": true, "reason": "", "blockers": []}


static func evaluate_gear_train(driver_teeth: int, driven_teeth: int, use_idler: bool, target_ratio: float, target_dir: int) -> Dictionary:
	if driver_teeth <= 0 or driven_teeth <= 0:
		return {"solved": false, "ratio": 0.0, "direction": 0}
	var ratio: float = float(driver_teeth) / float(driven_teeth)
	var direction: int = 1 if use_idler else -1
	var ratio_ok: bool = absf(ratio - target_ratio) <= 0.03
	var dir_ok: bool = direction == target_dir
	return {
		"solved": ratio_ok and dir_ok,
		"ratio": snappedf(ratio, 0.001),
		"direction": direction,
		"ratio_ok": ratio_ok,
		"dir_ok": dir_ok
	}


static func get_tile_ports(tile_type: String, rot: int) -> Array[int]:
	var r: int = ((rot % 4) + 4) % 4
	match tile_type:
		"I":
			if r % 2 == 0:
				return [0, 2]
			return [1, 3]
		"L":
			match r:
				0: return [0, 1]
				1: return [1, 2]
				2: return [2, 3]
				_: return [3, 0]
		_:
			return []


static func evaluate_circuit(cfg: Dictionary, rotations: Array) -> Dictionary:
	var w: int = int(cfg.get("w", 3))
	var h: int = int(cfg.get("h", 3))
	var tiles: Array = cfg.get("tiles", [])
	if tiles.size() != w * h or rotations.size() != w * h:
		return {"solved": false, "visited": [], "hit_hazard": false}

	var start: Array = cfg.get("start", [0, 0])
	var start_dir: int = int(cfg.get("start_dir", 3))
	var goal: Array = cfg.get("goal", [w - 1, h - 1])
	var goal_dir: int = int(cfg.get("goal_dir", 1))
	var hazards: Dictionary = {}
	for hz in cfg.get("hazards", []):
		hazards["%d,%d" % [int(hz[0]), int(hz[1])]] = true

	var sx: int = int(start[0])
	var sy: int = int(start[1])
	var s_idx: int = sy * w + sx
	var s_ports: Array[int] = get_tile_ports(str(tiles[s_idx].get("t", "X")), int(rotations[s_idx]))
	if not s_ports.has(start_dir):
		return {"solved": false, "visited": [], "hit_hazard": false}

	var visited_map: Dictionary = {}
	var queue: Array = [[sx, sy]]
	visited_map["%d,%d" % [sx, sy]] = true
	var hit_hazard: bool = false
	var reached_goal: bool = false

	while not queue.is_empty():
		var cur: Array = queue.pop_front()
		var cx: int = int(cur[0])
		var cy: int = int(cur[1])
		var c_idx: int = cy * w + cx
		var c_ports: Array[int] = get_tile_ports(str(tiles[c_idx].get("t", "X")), int(rotations[c_idx]))
		if cx == int(goal[0]) and cy == int(goal[1]) and c_ports.has(goal_dir):
			reached_goal = true
		for p_dir in c_ports:
			var nx: int = cx + int(DIR_DX[p_dir])
			var ny: int = cy + int(DIR_DY[p_dir])
			if nx < 0 or nx >= w or ny < 0 or ny >= h:
				continue
			var key: String = "%d,%d" % [nx, ny]
			if hazards.has(key):
				hit_hazard = true
				continue
			if visited_map.has(key):
				continue
			var n_idx: int = ny * w + nx
			var n_ports: Array[int] = get_tile_ports(str(tiles[n_idx].get("t", "X")), int(rotations[n_idx]))
			if n_ports.has(int(DIR_OPP[p_dir])):
				visited_map[key] = true
				queue.append([nx, ny])

	return {
		"solved": reached_goal and not hit_hazard,
		"reached_goal": reached_goal,
		"hit_hazard": hit_hazard,
		"visited": visited_map.keys()
	}


static func evaluate_balance(cfg: Dictionary, positions: Dictionary) -> Dictionary:
	var net_torque: float = float(cfg.get("fixed_torque", 0.0))
	var tol: float = float(cfg.get("tolerance", 0.0))
	for w in cfg.get("weights", []):
		var wid: String = str(w["id"])
		var mass: float = float(w["mass"])
		var pos: float = float(positions.get(wid, w.get("pos", 1)))
		net_torque += mass * pos
	return {
		"solved": absf(net_torque) <= tol + 0.001,
		"net_torque": snappedf(net_torque, 0.01)
	}


static func evaluate_tumbler(cfg: Dictionary, current_steps: Array) -> Dictionary:
	var rings: Array = cfg.get("rings", [])
	if current_steps.size() != rings.size():
		return {"solved": false, "aligned_count": 0}
	var mod: int = maxi(4, int(cfg.get("steps", 8)))
	var aligned: int = 0
	for i in rings.size():
		var cur: int = ((int(current_steps[i]) % mod) + mod) % mod
		var tgt: int = ((int(rings[i].get("target", 0)) % mod) + mod) % mod
		if cur == tgt:
			aligned += 1
	return {
		"solved": aligned == rings.size(),
		"aligned_count": aligned,
		"total_rings": rings.size()
	}


static func evaluate_test_run(blueprint: Dictionary, tightened_ids: Dictionary, puzzle_states: Dictionary, installed_ids: Dictionary) -> Dictionary:
	var faults: Array[Dictionary] = []
	for p in blueprint.get("parts", []):
		var pid: String = str(p["id"])
		if not installed_ids.has(pid):
			faults.append({"kind": "missing_part", "part_id": pid, "label": str(p["label"])})
		elif not tightened_ids.has(pid) and str(p["kind"]) in ["bolt", "pin", "clip"]:
			faults.append({"kind": "loose_fastener", "part_id": pid, "label": str(p["label"])})

	for pz in blueprint.get("sub_puzzles", []):
		var pzs: String = str(pz)
		if not bool(puzzle_states.get(pzs, false)):
			faults.append({"kind": "puzzle_unsolved", "part_id": pzs, "label": pzs.replace("_", " ").capitalize()})

	return {"passed": faults.is_empty(), "faults": faults}
