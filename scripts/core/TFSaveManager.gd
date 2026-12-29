extends Node
## TFSaveManager: Atomic save/load with temp-write + .bak corruption recovery.

signal save_completed(ok: bool)
signal save_recovered_from_backup

const DEFAULT_SAVE_PATH: String = "user://tinkerforge3d_save.json"


func save_game(target_path: String = DEFAULT_SAVE_PATH) -> bool:
	if not has_node("/root/TFGameState"):
		return false
	var gs = get_node("/root/TFGameState")
	return write_atomic_dict(target_path, gs.to_save_dict())


func load_game(target_path: String = DEFAULT_SAVE_PATH) -> bool:
	if not has_node("/root/TFGameState"):
		return false
	var res: Dictionary = read_with_recovery(target_path)
	if res.get("ok", false):
		get_node("/root/TFGameState").from_save_dict(res.get("data", {}))
		if res.get("recovered", false):
			save_recovered_from_backup.emit()
		return true
	return false


func write_atomic_dict(path: String, payload: Dictionary) -> bool:
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"
	var json_text: String = JSON.stringify(payload, "\t")

	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		save_completed.emit(false)
		return false
	f.store_string(json_text)
	f.flush()
	f.close()

	# Validate written temp file before swapping
	var check_res: Dictionary = _parse_json_file(tmp_path)
	if not check_res.get("ok", false):
		save_completed.emit(false)
		return false

	var abs_dir: String = ProjectSettings.globalize_path(path.get_base_dir())
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var abs_path: String = ProjectSettings.globalize_path(path)
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)

	# Keep previous valid save as .bak before replacing
	if FileAccess.file_exists(path):
		var old_valid: Dictionary = _parse_json_file(path)
		if old_valid.get("ok", false):
			var cp_err := DirAccess.copy_absolute(abs_path, abs_bak)
			if cp_err != OK:
				push_warning("TFSaveManager: backup copy failed (%d)" % cp_err)

	# Replace primary file atomically where supported
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)
	var ren_err := DirAccess.rename_absolute(abs_tmp, abs_path)
	if ren_err != OK:
		# Fallback copy
		var fb_err := DirAccess.copy_absolute(abs_tmp, abs_path)
		DirAccess.remove_absolute(abs_tmp)
		if fb_err != OK:
			save_completed.emit(false)
			return false

	save_completed.emit(true)
	return true


func read_with_recovery(path: String) -> Dictionary:
	var primary: Dictionary = _parse_json_file(path)
	if primary.get("ok", false):
		return {"ok": true, "data": primary["data"], "recovered": false}

	var bak_path: String = path + ".bak"
	var backup: Dictionary = _parse_json_file(bak_path)
	if backup.get("ok", false):
		# Restore primary from valid backup
		write_atomic_dict(path, backup["data"])
		return {"ok": true, "data": backup["data"], "recovered": true}

	return {"ok": false, "data": {}, "recovered": false}


func _parse_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "data": {}}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "data": {}}
	var raw: String = f.get_as_text()
	f.close()
	if raw.strip_edges().is_empty():
		return {"ok": false, "data": {}}
	var json := JSON.new()
	var err := json.parse(raw)
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"ok": false, "data": {}}
	var d: Dictionary = json.data
	if not d.has("game_id") or d.get("game_id") != "tinkerforge3d":
		return {"ok": false, "data": {}}
	if not d.has("schema_version"):
		return {"ok": false, "data": {}}
	return {"ok": true, "data": d}
