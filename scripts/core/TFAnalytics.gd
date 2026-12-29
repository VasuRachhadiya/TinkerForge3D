extends Node
## TFAnalytics: Privacy-safe local ring-buffer telemetry (zero PII transmitted).

const MAX_EVENTS: int = 256
const MAX_FPS_SAMPLES: int = 600

var _events: Array[Dictionary] = []
var _fps_samples: Array[float] = []


func log_event(event_name: String, props: Dictionary = {}) -> void:
	var clean_props: Dictionary = {}
	for k in props.keys():
		var ks: String = str(k)
		# Guard against accidental PII fields
		if ks.to_lower() in ["email", "phone", "name", "device_id", "advertising_id", "ip"]:
			continue
		clean_props[ks] = props[k]
	var entry := {
		"t": int(Time.get_unix_time_from_system()),
		"ev": event_name,
		"p": clean_props
	}
	_events.append(entry)
	if _events.size() > MAX_EVENTS:
		_events.pop_front()


func record_frame_ms(frame_ms: float) -> void:
	if frame_ms <= 0.0:
		return
	_fps_samples.append(1000.0 / frame_ms)
	if _fps_samples.size() > MAX_FPS_SAMPLES:
		_fps_samples.pop_front()


func get_fps_percentiles() -> Dictionary:
	if _fps_samples.is_empty():
		return {"p50": 60.0, "p95": 60.0, "p99": 60.0, "count": 0}
	var sorted: Array[float] = _fps_samples.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	return {
		"p50": sorted[clampi(int(n * 0.50), 0, n - 1)],
		"p95": sorted[clampi(int(n * 0.05), 0, n - 1)], # 5th percentile worst FPS
		"p99": sorted[clampi(int(n * 0.01), 0, n - 1)],
		"count": n
	}


func get_recent_events(limit: int = 25) -> Array[Dictionary]:
	var start: int = maxi(0, _events.size() - limit)
	var out: Array[Dictionary] = []
	for i in range(start, _events.size()):
		out.append(_events[i])
	return out


func clear_all() -> void:
	_events.clear()
	_fps_samples.clear()
