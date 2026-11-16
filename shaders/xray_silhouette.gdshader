shader_type spatial;
// Spieler-Silhouette hinter Geometrie: Billboard-Quad (1 Draw/Spieler), ohne Tiefentest gezeichnet,
// pro Pixel gegen die Szenen-Tiefe verglichen -> nur dort sichtbar, wo etwas deutlich VOR dem Spieler liegt.
// Im Freien (oder nur vom eigenen Koerper "verdeckt", Bias) wird verworfen -> keine Doppel-Outline.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 col : source_color = vec4(1.0, 0.4, 0.3, 1.0);
uniform vec2 half_size = vec2(0.55, 1.0);   // Quad-Halbgroesse (m), Mitte = Koerpermitte
uniform float bias = 0.75;                  // m: so viel naeher muss Geometrie sein (eigener Koerper zaehlt nicht)

varying float own_lin;

void vertex() {
	// Kamera-zugewandtes Billboard um die Node-Position
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec4 c = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	own_lin = -c.z;
}

void fragment() {
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, dz * 2.0 - 1.0);
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float scene_lin = -v.z / v.w;
	float occ = smoothstep(bias, bias + 0.35, own_lin - scene_lin);
	if (occ <= 0.001) discard;
	// Figur in UV: Kopf (Kreis) + Koerper (Kapsel), Rand hell + Ink-Saum aussen, Fuellung schraffiert
	vec2 p = (UV - 0.5) * 2.0 * half_size;
	p.y = -p.y;
	float hr = half_size.x * 0.48;
	float dh = length(p - vec2(0.0, half_size.y - hr - 0.06)) - hr;
	float br = half_size.x * 0.78;
	float by0 = -half_size.y + br + 0.04;
	float by1 = half_size.y - 2.0 * hr - 0.1 - br * 0.3;
	vec2 q = vec2(p.x, p.y - clamp(p.y, by0, max(by1, by0)));
	float db = length(q) - br;
	float d = min(dh, db);                   // <0 innen
	float aa = fwidth(d) * 1.2 + 0.005;
	float edge = 1.0 - smoothstep(0.07, 0.07 + aa, abs(d + 0.07));
	float ink = (1.0 - smoothstep(0.035, 0.035 + aa, abs(d - 0.035))) * (1.0 - edge);
	float inside = 1.0 - smoothstep(-aa, 0.0, d);
	float hatch = step(0.5, fract((p.x + p.y) * 3.5 + TIME * 0.8)) * 0.16;
	float pulse = 0.85 + 0.15 * sin(TIME * 4.0);
	float a = max(max(edge * pulse, ink * 0.9), inside * (0.3 + hatch));
	if (a <= 0.01) discard;
	vec3 rgb = mix(col.rgb, vec3(1.0), 0.3 * edge);
	rgb = mix(rgb, vec3(0.06, 0.03, 0.08), ink);
	ALBEDO = rgb;
	ALPHA = a * occ;
}
