shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.84, 0.65, 0.28, 1.0);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.90;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.26;
uniform float brush_strength : hint_range(0.0, 0.35) = 0.08;
uniform float brush_scale : hint_range(5.0, 120.0) = 42.0;
uniform float rim_highlight : hint_range(0.0, 2.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float grain = hash12(vec2(floor(UV.y * brush_scale), floor(UV.x * 6.0)));
	float micro = sin(UV.y * brush_scale * 3.14159 + grain * 4.0) * 0.5 + 0.5;
	float shift = (micro - 0.5) * brush_strength;
	ALBEDO = clamp(base_color.rgb + vec3(shift, shift * 0.9, shift * 0.6), 0.0, 1.0);
	METALLIC = metallic_val;
	ROUGHNESS = clamp(roughness_val + (grain - 0.5) * brush_strength * 1.4, 0.08, 0.95);
	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	EMISSION = rim_color.rgb * (fres * rim_highlight);
}
