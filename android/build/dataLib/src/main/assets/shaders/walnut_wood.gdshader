shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec4 wood_light : source_color = vec4(0.46, 0.29, 0.16, 1.0);
uniform vec4 wood_dark : source_color = vec4(0.24, 0.14, 0.07, 1.0);
uniform float grain_scale : hint_range(2.0, 20.0) = 7.5;
uniform float roughness_val : hint_range(0.2, 0.95) = 0.52;

void fragment() {
	vec2 p = UV * vec2(grain_scale, grain_scale * 2.2);
	float warp = sin(p.x * 1.7 + sin(p.y * 0.9) * 1.4) * 0.35;
	float rings = sin((p.x + warp) * 8.0) * 0.5 + 0.5;
	float fine = sin(p.y * 42.0 + warp * 5.0) * 0.5 + 0.5;
	float mix_f = clamp(rings * 0.72 + fine * 0.28, 0.0, 1.0);
	ALBEDO = mix(wood_dark.rgb, wood_light.rgb, mix_f);
	METALLIC = 0.02;
	ROUGHNESS = roughness_val + (1.0 - mix_f) * 0.12;
}
