shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform vec4 glow_color : source_color = vec4(0.32, 0.86, 0.92, 1.0);
uniform float alpha_val : hint_range(0.0, 1.0) = 0.28;
uniform float pulse_speed : hint_range(0.5, 8.0) = 3.2;

void fragment() {
	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 2.2);
	float pulse = 0.72 + 0.28 * sin(TIME * pulse_speed);
	ALBEDO = glow_color.rgb * (0.9 + fres * 0.8) * pulse;
	ALPHA = clamp((alpha_val * 0.35 + fres * alpha_val * 1.15) * pulse, 0.05, 0.9);
}
