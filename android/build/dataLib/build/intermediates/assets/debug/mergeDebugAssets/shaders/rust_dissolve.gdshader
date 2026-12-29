shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Interactive Live Rust / Grime Dissolve Shader (mobile-safe GLES3 + Vulkan)
uniform vec4 clean_color : source_color = vec4(0.85, 0.67, 0.30, 1.0);
uniform vec4 rust_color : source_color = vec4(0.46, 0.22, 0.10, 1.0);
uniform vec4 patina_color : source_color = vec4(0.24, 0.42, 0.36, 1.0);
uniform float rust_amount : hint_range(0.0, 1.0) = 0.85;
uniform float clean_progress : hint_range(0.0, 1.0) = 0.0;
uniform float glint_pulse : hint_range(0.0, 1.0) = 0.0;
uniform bool use_mask_tex = false;
uniform sampler2D mask_tex : source_color, filter_linear;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	float n1 = vnoise(UV * 6.5);
	float n2 = vnoise(UV * 16.0 + vec2(4.2, 1.7));
	float pattern = n1 * 0.65 + n2 * 0.35;

	float mask_val = 1.0 - clean_progress;
	if (use_mask_tex) {
		mask_val = texture(mask_tex, UV).r;
	}

	float effective = clamp(mask_val * rust_amount * 0.62, 0.0, 1.0);
	float rust_edge = smoothstep(pattern - 0.08, pattern + 0.08, effective);
	vec3 oxide = mix(rust_color.rgb, patina_color.rgb, smoothstep(0.48, 0.82, n2) * 0.45);

	ALBEDO = mix(clean_color.rgb, oxide, rust_edge);
	METALLIC = mix(0.90, 0.08, rust_edge);
	ROUGHNESS = mix(0.22, 0.88, rust_edge);
	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	EMISSION = vec3(1.0, 0.92, 0.62) * (fres * glint_pulse * (1.0 - rust_edge));
}
