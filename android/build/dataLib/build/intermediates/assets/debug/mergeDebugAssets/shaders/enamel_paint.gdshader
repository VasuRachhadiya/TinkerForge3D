shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec4 paint_color : source_color = vec4(0.18, 0.48, 0.50, 1.0);
uniform vec4 wear_color : source_color = vec4(0.86, 0.78, 0.62, 1.0);
uniform float roughness_val : hint_range(0.15, 0.95) = 0.42;
uniform float speckle_amount : hint_range(0.0, 0.15) = 0.014;
uniform float rim_highlight : hint_range(0.0, 2.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.90, 0.55, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	float n = hash(floor(UV * 120.0));
	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.2);
	float edge_wear = smoothstep(0.55, 0.92, fres) * 0.18;
	vec3 col = mix(paint_color.rgb + (n - 0.5) * speckle_amount, wear_color.rgb, edge_wear);
	ALBEDO = clamp(col, 0.0, 1.0);
	METALLIC = 0.08;
	ROUGHNESS = clamp(roughness_val + (n - 0.5) * 0.08, 0.15, 0.95);
	EMISSION = rim_color.rgb * (fres * rim_highlight);
}
