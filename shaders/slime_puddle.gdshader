shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// Wabbelige Spuck-Pfuetze auf einem PlaneMesh (UV 0..1)
uniform vec4 col : source_color = vec4(0.65, 0.9, 0.45, 0.8);
uniform vec4 rim_col : source_color = vec4(0.35, 0.6, 0.2, 0.95);
uniform float seed = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float r = length(p);
	float t = TIME * 2.0;
	float edge = 0.78 + 0.08 * sin(a * 5.0 + seed + t * 0.7) + 0.05 * sin(a * 9.0 - seed * 2.0 - t);
	if (r > edge) discard;
	float k = r / edge;
	vec3 c = mix(col.rgb, rim_col.rgb, smoothstep(0.75, 0.95, k));
	// Glanzpunkte
	vec2 hp = p - vec2(-0.25, -0.25);
	float hl = smoothstep(0.18, 0.05, length(hp + 0.04 * vec2(sin(t), cos(t * 1.3))));
	c = mix(c, vec3(1.0), hl * 0.7);
	// kleine Blasenringe
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec2 bc = vec2(sin(seed + fi * 2.1), cos(seed * 1.7 + fi * 1.3)) * 0.45;
		float ph = fract(TIME * 0.7 + fi * 0.33);
		float br = abs(length(p - bc) - ph * 0.22);
		c = mix(c, vec3(0.9, 1.0, 0.8), smoothstep(0.025, 0.0, br) * (1.0 - ph));
	}
	ALBEDO = c;
	ALPHA = mix(col.a, rim_col.a, smoothstep(0.75, 0.95, k)) * fade;
}
