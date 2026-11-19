shader_type spatial;
// Hicks-Ring am Boden unter dem Spieler: fuellt sich mit der Hicks-Ladung (prog 0..1).
// Ab zone (PERFEKT-Fenster) goldener Abschnitt; steht die Ladung im Fenster, leuchtet der Ring ruhig gold.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.5, 0.3, 1.0);
uniform float prog = 0.0;
uniform float zone = 0.8;
uniform float vis = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float aa = fwidth(r) * 1.5;
	float band = smoothstep(0.74 - aa, 0.74, r) * (1.0 - smoothstep(0.93, 0.93 + aa, r));
	if (band <= 0.001) discard;
	float a = fract(atan(p.x, p.y) / 6.2831853 + 0.5);   // 0 = hinten, laeuft im Uhrzeigersinn
	float fill = step(a, prog);
	vec3 gold = vec3(1.0, 0.86, 0.3);
	bool in_zone = prog >= zone;
	vec3 c = mix(col.rgb * 0.6, col.rgb, fill);
	float al = mix(0.16, 0.6, fill);
	if (a >= zone) { c = mix(c, gold, 0.75); al = max(al, 0.32); }
	if (in_zone) { c = gold; al = 0.8; }
	ALBEDO = c;
	ALPHA = al * band * vis;
}
