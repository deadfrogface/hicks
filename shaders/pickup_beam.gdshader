shader_type spatial;
// Drop-Beam: additive Lichtsaeule, Animation komplett im Shader (kein Tween/Script).
// depth_test_disabled: bleibt hinter Plattformkanten/ueber Ebenen hinweg sichtbar.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform vec4 col : source_color = vec4(1.0, 0.3, 0.1, 1.0);
uniform float strength = 0.95;
uniform float height = 6.0;

varying float vy;

void vertex() {
	vy = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
}

void fragment() {
	float ph = NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z * 1.3;
	// unten am Modell kaum Deckung (Modell bleibt lesbar), oben sanft auslaufen
	float body = smoothstep(0.06, 0.24, vy) * (1.0 - smoothstep(0.7, 1.0, vy) * 0.75);
	float stripes = 0.7 + 0.3 * sin(vy * 26.0 - TIME * 4.0 + ph);
	float core = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.5);
	float pulse = 0.82 + 0.18 * sin(TIME * 5.2 + ph);
	// heller Kopf-Ring: Marker-Spitze ueber Plattformen hinweg
	float head = smoothstep(0.80, 0.86, vy) * (1.0 - smoothstep(0.90, 0.95, vy));
	float a = strength * pulse * (body * stripes * (0.35 + 0.65 * core) + head * 1.4);
	ALBEDO = mix(col.rgb, vec3(1.0), 0.2 + 0.3 * core);
	ALPHA = clamp(a, 0.0, 1.0);
}
