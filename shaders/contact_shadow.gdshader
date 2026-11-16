shader_type spatial;
// Kontaktschatten (+ optional Pickup-Bodenring) in einem Quad. Mesh + Material geteilt:
// Radius = Node-Skalierung x/z, Hoehe ueber Flaeche ("air") = scale.y / scale.x - 1 (flaches Quad -> y-Skalierung unsichtbar).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float shade = 0.5;                       // Kern-Deckkraft am Boden
uniform float core = 0.9;                        // Schattenradius relativ zum Quad
uniform vec4 ring_col : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // a = 0 -> nur Schatten
uniform float ring_r = 0.82;

varying float air;

void vertex() {
	float sx = max(length(MODEL_MATRIX[0].xyz), 1e-4);
	air = max(length(MODEL_MATRIX[1].xyz) / sx - 1.0, 0.0);
}

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float d = length(c);
	if (d > 1.0) discard;
	// Hoeher ueber der Flaeche -> groesser, weicher, heller
	float rs = core * (0.8 + 0.45 * air);
	float sa = shade * (1.0 - smoothstep(rs * (0.25 - 0.15 * min(air, 1.0)), rs, d)) / (1.0 + air * 1.6);
	vec3 rgb = vec3(0.02, 0.01, 0.03);
	float a = sa;
	if (ring_col.a > 0.0) {
		float pulse = 0.88 + 0.12 * sin(TIME * 5.2);
		float rr = ring_r * pulse;
		float aa = fwidth(d) * 1.5 + 0.01;
		float ring = smoothstep(rr - 0.13 - aa, rr - 0.13, d) * (1.0 - smoothstep(rr, rr + aa, d));
		float fill = (1.0 - smoothstep(rr - 0.2, rr, d)) * 0.28;
		float ca = clamp(max(ring * 0.95, fill) * ring_col.a, 0.0, 1.0);
		vec3 cc = mix(ring_col.rgb, vec3(1.0), 0.25 * ring);
		float ao = ca + a * (1.0 - ca);
		rgb = (cc * ca + rgb * a * (1.0 - ca)) / max(ao, 1e-4);
		a = ao;
	}
	ALBEDO = rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
