shader_type spatial;
// Boden-Warnmarke (Boss-Slam / Elite-Ring), ebenen-treu: ein Stueck pro Flaeche (Boden / Deck / Rampe).
// Vertex legt das Quad in Weltkoordinaten auf die Flaeche (flach: y = surf_h, Rampe: Ebene aus edge/axis/run),
// Fragment schneidet auf clip-Rechteck (xz) + Gefahren-Band (y). Kreisform in UV -> skaliert mit dem Marker-Node.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;

uniform vec4 col : source_color = vec4(1.0, 0.2, 0.28, 1.0);
uniform vec4 hi : source_color = vec4(1.0, 0.92, 0.55, 1.0);
uniform vec4 ink : source_color = vec4(0.12, 0.04, 0.08, 1.0);
uniform float k = 0.0;             // Ladung 0..1 (Countdown)
uniform float style = 0.0;         // 0 Boss (Fadenkreuz + Streifen), 1 Elite-Ring (schlicht)
uniform int surf = 0;              // 0 Node-Hoehe behalten, 1 flach auf surf_h, 2 Rampe
uniform float surf_h = 0.0;
uniform float lift = 0.05;
uniform vec2 r_edge = vec2(0.0);
uniform vec2 r_axis = vec2(1.0, 0.0);
uniform float r_run = 1.0;
uniform float r_top = 0.0;
uniform int use_clip = 0;
uniform vec4 clip = vec4(-1e5, -1e5, 1e5, 1e5);   // xmin, zmin, xmax, zmax
uniform vec2 band = vec2(-1e5, 1e5);              // erlaubte Flaechenhoehe

varying vec3 wpos;
varying float sh;

void vertex() {
	vec3 p = VERTEX;
	if (surf == 1) {
		p.y = surf_h + lift;
	} else if (surf == 2) {
		float d = dot(p.xz - r_edge, r_axis);
		p.y = r_top * (1.0 - d / max(r_run, 0.01)) + lift * 1.6;
	}
	sh = surf == 2 ? p.y - lift * 1.6 : (surf == 1 ? surf_h : p.y);
	VERTEX = p;
	wpos = p;
}

void fragment() {
	if (use_clip == 1 && (wpos.x < clip.x || wpos.z < clip.y || wpos.x > clip.z || wpos.z > clip.w)) discard;
	if (sh < band.x || sh > band.y) discard;
	vec2 c = (UV - 0.5) * 2.0 * 1.08;
	float d = length(c);
	if (d > 1.08) discard;
	float t = TIME;
	float kk = clamp(k, 0.0, 1.0);
	float blink = 0.55 + 0.45 * abs(sin(t * (6.0 + 14.0 * kk)));
	float aa = fwidth(d) * 1.5 + 0.004;
	// Rand: Ink-Saum aussen/innen + heller Ring (gegen Tier-3-Gold / Rampenpfeile)
	float rim = smoothstep(0.86 - aa, 0.86, d) * (1.0 - smoothstep(1.0, 1.0 + aa, d));
	float ink_o = smoothstep(1.0, 1.0 + aa, d) * (1.0 - smoothstep(1.07 - aa, 1.07, d));
	float ink_i = smoothstep(0.80 - aa, 0.80, d) * (1.0 - smoothstep(0.86 - aa, 0.86, d));
	float ang = atan(c.y, c.x);
	float dash = step(0.35, fract(ang * 12.0 / 6.2831853 + t * (0.4 + 0.7 * kk)));
	// Fuellung: Ladungs-Scheibe waechst + laufende Warnstreifen
	float inside = 1.0 - smoothstep(0.80 - aa, 0.80, d);
	float charge = 1.0 - smoothstep(kk * 0.8 - aa, kk * 0.8, d);
	float stripes = step(0.5, fract((c.x + c.y) * 3.0 - t * 1.2));
	float fill = inside * (0.16 + 0.12 * stripes * (1.0 - style)) + charge * inside * (0.22 + 0.2 * blink);
	// Boss: innerer Ring + Fadenkreuz-Ticks
	float inner = (smoothstep(0.26, 0.28, d) * (1.0 - smoothstep(0.38, 0.40, d))) * (1.0 - style);
	float tick = 0.0;
	if (style < 0.5) {
		vec2 a = abs(c);
		tick = step(min(a.x, a.y), 0.035) * step(0.5, max(a.x, a.y)) * step(max(a.x, a.y), 0.68);
	}
	vec3 rgb = col.rgb * (0.85 + 0.3 * blink);
	float a = fill;
	rgb = mix(rgb, mix(hi.rgb, col.rgb, 0.35 * dash), rim);
	a = max(a, rim * (0.55 + 0.45 * blink));
	rgb = mix(rgb, hi.rgb, max(inner, tick));
	a = max(a, max(inner, tick) * 0.85);
	float inkm = max(ink_o, ink_i);
	rgb = mix(rgb, ink.rgb, inkm);
	a = max(a, inkm * 0.75);
	ALBEDO = rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
