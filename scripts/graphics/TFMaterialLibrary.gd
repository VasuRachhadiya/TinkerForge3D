class_name TFMaterialLibrary
extends RefCounted
## Cached mobile-safe procedural PBR ShaderMaterials for Sunlit Artisan Watchmaker Studio.

var _shaders: Dictionary = {}
var _mat_cache: Dictionary = {}


func _get_shader(name: String) -> Shader:
	if not _shaders.has(name):
		var path: String = "res://shaders/%s.gdshader" % name
		if ResourceLoader.exists(path):
			_shaders[name] = load(path)
		else:
			_shaders[name] = null
	return _shaders[name]


func _is_headless_dummy() -> bool:
	return DisplayServer.get_name() == "headless"


func make_brushed_metal(key: String, col: Color, metallic: float = 0.90, roughness: float = 0.26) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sh: Shader = _get_shader("brushed_metal")
	if sh != null and not _is_headless_dummy():
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("base_color", col)
		m.set_shader_parameter("metallic_val", metallic)
		m.set_shader_parameter("roughness_val", roughness)
		_mat_cache[key] = m
		return m
	var sm := StandardMaterial3D.new()
	sm.albedo_color = col
	sm.metallic = metallic
	sm.roughness = roughness
	_mat_cache[key] = sm
	return sm


func make_enamel(key: String, col: Color) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sh: Shader = _get_shader("enamel_paint")
	if sh != null and not _is_headless_dummy():
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("paint_color", col)
		_mat_cache[key] = m
		return m
	var sm := StandardMaterial3D.new()
	sm.albedo_color = col
	sm.metallic = 0.08
	sm.roughness = 0.42
	_mat_cache[key] = sm
	return sm


func make_walnut(skin_id: String = "walnut") -> Material:
	var key: String = "bench_" + skin_id
	if _mat_cache.has(key):
		return _mat_cache[key]
	var light_col := Color(0.47, 0.30, 0.17)
	var dark_col := Color(0.24, 0.14, 0.07)
	var rough: float = 0.52
	match skin_id:
		"marble":
			light_col = Color(0.92, 0.90, 0.87)
			dark_col = Color(0.71, 0.72, 0.75)
			rough = 0.24
		"blueprint_slate":
			light_col = Color(0.18, 0.34, 0.48)
			dark_col = Color(0.10, 0.21, 0.32)
			rough = 0.58
		"copper_forge":
			light_col = Color(0.58, 0.30, 0.18)
			dark_col = Color(0.30, 0.14, 0.08)
			rough = 0.36
	var sh: Shader = _get_shader("walnut_wood")
	if sh != null and not _is_headless_dummy():
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("wood_light", light_col)
		m.set_shader_parameter("wood_dark", dark_col)
		m.set_shader_parameter("roughness_val", rough)
		_mat_cache[key] = m
		return m
	var sm := StandardMaterial3D.new()
	sm.albedo_color = light_col
	sm.roughness = rough
	_mat_cache[key] = sm
	return sm


func make_glass() -> Material:
	if _mat_cache.has("dome_glass"):
		return _mat_cache["dome_glass"]
	var sh: Shader = _get_shader("dome_glass")
	if sh != null and not _is_headless_dummy():
		var m := ShaderMaterial.new()
		m.shader = sh
		_mat_cache["dome_glass"] = m
		return m
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.84, 0.94, 0.98, 0.26)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.08
	_mat_cache["dome_glass"] = sm
	return sm


func make_rust_material(clean_col: Color, rust_amount: float) -> Material:
	# Unique per-part material so scrubbing dissolves only the targeted part!
	var sh: Shader = _get_shader("rust_dissolve")
	if sh != null and not _is_headless_dummy():
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("clean_color", clean_col)
		m.set_shader_parameter("rust_amount", rust_amount)
		m.set_shader_parameter("clean_progress", 0.0)
		return m
	var sm := StandardMaterial3D.new()
	sm.albedo_color = clean_col.lerp(Color(0.46, 0.22, 0.10), rust_amount * 0.6)
	sm.metallic = 0.85 * (1.0 - rust_amount * 0.6)
	sm.roughness = 0.25 + rust_amount * 0.55
	return sm


func make_xray_hint(col: Color = Color(0.32, 0.88, 0.92, 1.0)) -> Material:
	var sh: Shader = _get_shader("hint_xray")
	if sh != null and not _is_headless_dummy():
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("glow_color", col)
		return m
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(col.r, col.g, col.b, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return sm


func make_part_material(kind_mat: String, accent: Color, enamel: Color, rust_level: float) -> Material:
	var clean_col := Color(0.84, 0.65, 0.28)
	match kind_mat:
		"brass":
			clean_col = Color(0.85, 0.66, 0.29).lerp(accent, 0.25)
		"copper":
			clean_col = Color(0.80, 0.45, 0.26)
		"steel":
			clean_col = Color(0.70, 0.74, 0.78)
		"enamel":
			if rust_level > 0.2:
				return make_rust_material(enamel, rust_level)
			return make_enamel("enamel_" + enamel.to_html(false), enamel)
		"glass":
			return make_glass()
	if rust_level > 0.15:
		return make_rust_material(clean_col, rust_level)
	return make_brushed_metal("metal_" + kind_mat + "_" + clean_col.to_html(false), clean_col)
