extends Node
## TFQualityManager: Adaptive Low/Medium/High dynamic tier switching for all Android phones.

signal tier_changed(tier_name: String)

enum Tier { LOW, MEDIUM, HIGH }

const TIER_PROFILES := {
	Tier.LOW: {
		"name": "low",
		"label": "Battery / Low",
		"render_scale": 0.75,
		"msaa": Viewport.MSAA_DISABLED,
		"shadow_size": 512,
		"shadows_enabled": false,
		"glow_enabled": false,
		"particle_ratio": 0.4,
		"max_draw_calls": 85,
		"max_triangles": 85000,
		"target_fps": 30
	},
	Tier.MEDIUM: {
		"name": "medium",
		"label": "Balanced / Medium",
		"render_scale": 0.90,
		"msaa": Viewport.MSAA_2X,
		"shadow_size": 1024,
		"shadows_enabled": true,
		"glow_enabled": false,
		"particle_ratio": 0.75,
		"max_draw_calls": 130,
		"max_triangles": 85000,
		"target_fps": 60
	},
	Tier.HIGH: {
		"name": "high",
		"label": "Ultra / High",
		"render_scale": 1.0,
		"msaa": Viewport.MSAA_4X,
		"shadow_size": 2048,
		"shadows_enabled": true,
		"glow_enabled": true,
		"particle_ratio": 1.0,
		"max_draw_calls": 180,
		"max_triangles": 85000,
		"target_fps": 120
	}
}

var current_tier: int = Tier.MEDIUM
var detected_tier: int = Tier.MEDIUM
var _warmup_samples: Array[float] = []
var _is_benchmarking: bool = false


func _ready() -> void:
	detected_tier = detect_hardware_tier()
	current_tier = detected_tier


func detect_hardware_tier() -> int:
	var renderer: String = RenderingServer.get_current_rendering_method()
	var is_mobile: bool = OS.has_feature("mobile") or OS.get_name() == "Android"
	var mem_info: Dictionary = OS.get_memory_info()
	var phys_bytes: int = int(mem_info.get("physical", 0))
	var ram_mb: int = int(phys_bytes / (1024 * 1024)) if phys_bytes > 0 else 4096
	return choose_tier_for_specs(renderer, ram_mb, is_mobile, -1.0)


static func choose_tier_for_specs(renderer_name: String, ram_mb: int, is_mobile: bool, avg_frame_ms: float) -> int:
	var r: String = renderer_name.to_lower()
	# Budget 2-3 GB RAM or Compatibility GLES3 fallback -> LOW
	if r.contains("gl_compatibility") or r.contains("compatibility") or (ram_mb > 0 and ram_mb <= 3200):
		return Tier.LOW
	if avg_frame_ms > 28.0:
		return Tier.LOW
	if avg_frame_ms > 18.5:
		return Tier.MEDIUM
	if is_mobile and ram_mb > 0 and ram_mb < 6000:
		return Tier.MEDIUM
	if avg_frame_ms > 0.0 and avg_frame_ms <= 11.0 and ram_mb >= 6000:
		return Tier.HIGH
	return Tier.HIGH if (not is_mobile and ram_mb >= 6000) else Tier.MEDIUM


func start_warmup_benchmark() -> void:
	_warmup_samples.clear()
	_is_benchmarking = true


func _process(delta: float) -> void:
	if not _is_benchmarking:
		return
	_warmup_samples.append(delta * 1000.0)
	if _warmup_samples.size() >= 30:
		_is_benchmarking = false
		var sum: float = 0.0
		for v in _warmup_samples:
			sum += v
		var avg_ms: float = sum / float(_warmup_samples.size())
		var mem_info: Dictionary = OS.get_memory_info()
		var ram_mb: int = int(int(mem_info.get("physical", 0)) / (1024 * 1024))
		if ram_mb <= 0:
			ram_mb = 4096
		detected_tier = choose_tier_for_specs(
			RenderingServer.get_current_rendering_method(),
			ram_mb,
			OS.get_name() == "Android",
			avg_ms
		)
		if has_node("/root/TFGameState") and str(get_node("/root/TFGameState").get_setting("quality_tier", "auto")) == "auto":
			set_tier(detected_tier)


func apply_settings_tier() -> void:
	if not has_node("/root/TFGameState"):
		set_tier(detected_tier)
		return
	var pref: String = str(get_node("/root/TFGameState").get_setting("quality_tier", "auto")).to_lower()
	match pref:
		"low":
			set_tier(Tier.LOW)
		"medium":
			set_tier(Tier.MEDIUM)
		"high":
			set_tier(Tier.HIGH)
		_:
			set_tier(detected_tier)


func set_tier(tier: int) -> void:
	current_tier = clampi(tier, Tier.LOW, Tier.HIGH)
	var prof: Dictionary = get_active_profile()

	var vp: Viewport = get_viewport()
	if vp != null and DisplayServer.get_name() != "headless":
		vp.scaling_3d_scale = float(prof["render_scale"])
		vp.msaa_3d = int(prof["msaa"])

	if DisplayServer.get_name() != "headless":
		RenderingServer.directional_shadow_atlas_set_size(int(prof["shadow_size"]), false)

	var desired_fps: int = int(prof["target_fps"])
	if has_node("/root/TFGameState"):
		var user_cap: int = int(get_node("/root/TFGameState").get_setting("fps_cap", desired_fps))
		if current_tier == Tier.LOW:
			Engine.max_fps = clampi(user_cap, 30, 45)
		elif current_tier == Tier.MEDIUM:
			Engine.max_fps = clampi(user_cap, 30, 60)
		else:
			Engine.max_fps = clampi(user_cap, 60, 120)
	else:
		Engine.max_fps = desired_fps

	tier_changed.emit(str(prof["name"]))


func get_active_profile() -> Dictionary:
	return TIER_PROFILES.get(current_tier, TIER_PROFILES[Tier.MEDIUM])


func get_tier_name() -> String:
	return str(get_active_profile()["name"])


func get_particle_count(base_count: int) -> int:
	return maxi(2, int(round(float(base_count) * float(get_active_profile()["particle_ratio"]))))


func get_quality_budget_report() -> Dictionary:
	var prof: Dictionary = get_active_profile()
	return {
		"tier": prof["name"],
		"render_scale": prof["render_scale"],
		"shadow_size": prof["shadow_size"],
		"max_draw_calls": prof["max_draw_calls"],
		"max_triangles": prof["max_triangles"],
		"target_fps": Engine.max_fps
	}
