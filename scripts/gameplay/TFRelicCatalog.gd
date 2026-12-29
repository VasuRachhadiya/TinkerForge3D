class_name TFRelicCatalog
extends RefCounted
## Loads the 32 modular Relic Blueprints from res://data/relics/

const MANIFEST_PATH: String = "res://data/relics/manifest.json"
const RELIC_DIR: String = "res://data/relics/"

static var _manifest_cache: Dictionary = {}
static var _relic_cache: Dictionary = {}


static func get_manifest() -> Dictionary:
	if not _manifest_cache.is_empty():
		return _manifest_cache
	if not FileAccess.file_exists(MANIFEST_PATH):
		return {}
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_manifest_cache = parsed
	return _manifest_cache


static func get_all_relic_ids() -> Array[String]:
	var out: Array[String] = []
	var m: Dictionary = get_manifest()
	for ch in m.get("chapters", []):
		for rid in ch.get("relic_ids", []):
			out.append(str(rid))
	return out


static func load_relic(relic_id: String) -> Dictionary:
	if _relic_cache.has(relic_id):
		return _relic_cache[relic_id].duplicate(true)
	var path: String = RELIC_DIR + relic_id + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_relic_cache[relic_id] = parsed
		return parsed.duplicate(true)
	return {}


static func get_all_relics() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rid in get_all_relic_ids():
		var r: Dictionary = load_relic(rid)
		if not r.is_empty():
			out.append(r)
	return out


static func get_daily_relic(seed_val: int) -> Dictionary:
	var ids: Array[String] = get_all_relic_ids()
	if ids.is_empty():
		return {}
	var pick: int = abs(seed_val) % ids.size()
	var bp: Dictionary = load_relic(ids[pick])
	bp["is_daily"] = true
	bp["coin_reward"] = int(bp.get("coin_reward", 100)) + 80
	return bp
