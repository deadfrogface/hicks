shader_type spatial;
// Plattform-/Rampen-Deck mit Arena-Muster in Weltkoordinaten (nahtlos), kantengeglaettet.
// style 0 Kueche: Arbeitsplatten-Fliesen | 1 Nachtmarkt: Holzdielen | 2 Eisdiele: Eisfliesen mit Frost
render_mode diffuse_toon, specular_disabled;
uniform vec3 col : source_color = vec3(0.6, 0.55, 0.45);
uniform int style = 0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// weiche Fuge (0 = Fuge, 1 = Flaeche), Breite w in Zelleneinheiten, AA ueber fwidth
float seam(vec2 g, float w) {
	vec2 f = fract(g);
	vec2 d = min(f, 1.0 - f);
	vec2 aa = fwidth(g) * 1.2;
	vec2 s = smoothstep(vec2(w), vec2(w) + aa, d);
	return s.x * s.y;
}

void fragment() {
	vec3 c = col;
	vec2 p = wp.xz;
	if (style == 1) {
		// Dielen entlang x, 0.32 m breit, versetzte Stoesse alle 1.6 m, Maserung
		vec2 g = vec2(p.x / 1.6, p.y / 0.32);
		float row = floor(g.y);
		g.x += hash(vec2(row, 3.0)) ;
		vec2 cell = floor(g);
		c *= 0.88 + 0.2 * hash(cell);
		float grain = sin(p.x * 9.0 + sin(p.y * 13.0 + cell.x) * 1.5) * 0.5 + 0.5;
		c *= 0.93 + 0.08 * grain;
		float sx = seam(vec2(g.x, 0.5), 0.012);
		float sy = seam(vec2(0.5, g.y), 0.05);
		c *= mix(0.55, 1.0, sx * sy);
	} else if (style == 2) {
		vec2 g = p / 0.8;
		vec2 cell = floor(g);
		c *= 0.95 + 0.07 * hash(cell);
		float spk = step(0.985, hash(floor(p * 18.0)));
		c = mix(c, vec3(1.0), spk * 0.5);
		c *= mix(0.78, 1.0, seam(g, 0.025));
		EMISSION = vec3(0.6, 0.8, 1.0) * spk * 0.25;
	} else {
		vec2 g = p / 0.5;
		vec2 cell = floor(g);
		c *= 0.94 + 0.08 * hash(cell);
		vec2 f = fract(g);
		// leichte Fliesen-Woelbung: oben links hell, unten rechts dunkel
		c *= 1.0 + 0.05 * (1.0 - smoothstep(0.0, 0.12, f.x)) - 0.05 * (1.0 - smoothstep(0.0, 0.12, 1.0 - f.y));
		c *= mix(0.7, 1.0, seam(g, 0.03));
	}
	ALBEDO = c;
	ROUGHNESS = 0.85;
}
