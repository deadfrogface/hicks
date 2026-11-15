shader_type spatial;
// Boss-Wut (Fx boss phase): rote Rand-Gluehen-Pulse als material_overlay (faerbt auch helle Modelle), billig (unshaded).
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 rage_color : source_color = vec4(1.0, 0.18, 0.05, 1.0);
uniform float intensity = 1.0;
uniform float speed = 5.0;

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float pulse = 0.65 + 0.35 * sin(TIME * speed);
	float veins = smoothstep(0.75, 1.0, sin(VERTEX.y * 9.0 + TIME * 3.0) * 0.5 + 0.5) * 0.25;
	ALBEDO = rage_color.rgb;
	ALPHA = clamp((fres * 1.1 + 0.42 + veins) * pulse * intensity, 0.0, 0.85);
}
