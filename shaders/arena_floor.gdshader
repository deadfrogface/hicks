shader_type spatial;
render_mode diffuse_toon, specular_disabled;
// Schachbrett-Boden mit Kruemeln, prozedural.
uniform vec2 tiles = vec2(10.0, 10.0);
uniform vec3 col_a : source_color = vec3(0.2, 0.13, 0.24);
uniform vec3 col_b : source_color = vec3(0.17, 0.11, 0.21);

// Boss-Modus: 0..1, Boss-Position in Welt-xz, Radius des Zwerchfells
uniform float boss = 0.0;
uniform vec2 boss_pos = vec2(0.0);
uniform float boss_r = 3.0;
// Eisdiele: 0..1 Frost-Glanz (Eisschimmer, Funkel-Glints, Haarrisse)
uniform float frost = 0.0;
varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Kantengeglaettetes Schachbrett (box-gefiltert ueber die Pixelgroesse): MSAA glaettet nur Geometrie-Kanten,
// nicht die im Shader berechneten Kachelkanten -> ohne Filter flimmert/treppt der Boden in der Ferne.
float checker_aa(vec2 g) {
	vec2 w = max(fwidth(g), vec2(0.0001));
	vec2 i = 2.0 * (abs(fract((g - 0.5 * w) * 0.5) - 0.5) - abs(fract((g + 0.5 * w) * 0.5) - 0.5)) / w;
	return 0.5 - 0.5 * i.x * i.y;
}

void fragment() {
	vec2 g = UV * tiles;
	vec2 cell = floor(g);
	float chk = 1.0 - checker_aa(g);
	vec3 c = mix(col_a, col_b, chk);
	// leichte Farbvariation pro Fliese (lebendiger, weniger "flach")
	c *= 0.96 + 0.08 * hash(cell * 1.37 + 3.1);
	vec2 f = fract(g * 3.0);
	float h = hash(floor(g * 3.0));
	float spot = step(0.93, h) * (1.0 - smoothstep(0.1, 0.25, length(f - 0.5)));
	c = mix(c, vec3(0.3, 0.2, 0.32), spot * 0.6);
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	c *= 0.52 + 0.48 * smoothstep(0.0, 0.16, edge);
	// Fake-AO: weiche Flecken + Kachel-Fugen
	float ao = 0.88 + 0.12 * hash(cell * 0.41);
	vec2 gf = fract(g);
	float grout = min(min(gf.x, 1.0 - gf.x), min(gf.y, 1.0 - gf.y));
	float gw = max(fwidth(g.x), fwidth(g.y));
	ao *= 0.82 + 0.18 * smoothstep(0.0, 0.06 + gw, grout);
	// Fliesen-Fase: Kante oben links hell, unten rechts dunkel (wirkt wie leicht gewoelbte Kacheln)
	float bev = 0.09 + gw;
	float hi = (1.0 - smoothstep(0.0, bev, gf.x)) + (1.0 - smoothstep(0.0, bev, gf.y));
	float lo = (1.0 - smoothstep(0.0, bev, 1.0 - gf.x)) + (1.0 - smoothstep(0.0, bev, 1.0 - gf.y));
	float fade = 1.0 - smoothstep(0.15, 0.45, gw);   // in der Ferne ausblenden (sonst Moire)
	c *= 1.0 + (0.07 * min(hi, 1.0) - 0.08 * min(lo, 1.0)) * fade;
	c *= ao;
	if (boss > 0.001) {
		vec2 d = wpos - boss_pos;
		float dist = length(d);
		float ang = atan(d.y, d.x);
		// rote Toenung, nach aussen schwaecher
		vec3 red = mix(c, c * vec3(1.25, 0.55, 0.6), 0.85);
		c = mix(c, red, boss * (0.35 + 0.5 * smoothstep(30.0, 4.0, dist)));
		// pulsierende Schockringe vom Boss weg
		float wave = fract(dist * 0.12 - TIME * 0.6);
		float ringl = smoothstep(0.0, 0.04, wave) * (1.0 - smoothstep(0.04, 0.12, wave));
		c += vec3(0.6, 0.12, 0.15) * ringl * boss * smoothstep(34.0, boss_r + 1.0, dist) * 0.5;
		// Risse strahlenfoermig
		float rays = abs(sin(ang * 7.0 + sin(dist * 0.7) * 0.6));
		float crack = (1.0 - smoothstep(0.0, 0.05, rays)) * smoothstep(boss_r + 6.0, boss_r, dist);
		c = mix(c, vec3(0.25, 0.02, 0.05), crack * boss);
		EMISSION = vec3(1.0, 0.15, 0.1) * crack * boss * (0.6 + 0.4 * sin(TIME * 5.0));
	}
	if (frost > 0.001) {
		vec3 icy = mix(c, vec3(0.78, 0.9, 1.0), 0.3);
		float streak = 0.5 + 0.5 * sin((wpos.x + wpos.y) * 0.35 + TIME * 0.4);
		c = mix(c, icy, frost * (0.3 + 0.3 * streak));
		vec2 sg = wpos * 2.2;
		float sh = hash(floor(sg));
		float tw = pow(max(0.0, sin(TIME * (1.5 + sh * 3.0) + sh * 40.0)), 24.0);
		float glint = step(0.88, sh) * (1.0 - smoothstep(0.05, 0.2, length(fract(sg) - 0.5))) * tw;
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		float cr = abs(sin(wpos.x * 1.7 + sin(wpos.y * 0.9) * 2.0) * sin(wpos.y * 1.3 + wpos.x * 0.4));
		c = mix(c, vec3(1.0), (1.0 - smoothstep(0.0, 0.03, cr)) * frost * 0.35);
		EMISSION += (vec3(0.8, 0.95, 1.0) * glint * 1.6 + vec3(0.5, 0.7, 0.9) * fres * 0.12 * streak) * frost;
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
