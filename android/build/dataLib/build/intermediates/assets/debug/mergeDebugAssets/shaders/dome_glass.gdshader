shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec4 tint_color : source_color = vec4(0.84, 0.94, 0.98, 1.0);
uniform float base_alpha : hint_range(0.05, 0.65) = 0.18;
uniform float fresnel_power : hint_range(1.0, 6.0) = 2.8;
uniform float roughness_val : hint_range(0.02, 0.5) = 0.08;

void fragment() {
	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), fresnel_power);
	ALBEDO = mix(tint_color.rgb, vec3(1.0, 0.98, 0.92), fres * 0.55);
	METALLIC = 0.05;
	ROUGHNESS = roughness_val;
	ALPHA = clamp(base_alpha + fres * 0.55, 0.08, 0.85);
}
