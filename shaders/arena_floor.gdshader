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
varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 g = UV * tiles;
	vec2 cell = floor(g);
	float chk = mod(cell.x + cell.y, 2.0);
	vec3 c = mix(col_a, col_b, chk);
	vec2 f = fract(g * 3.0);
	float h = hash(floor(g * 3.0));
	float spot = step(0.93, h) * (1.0 - smoothstep(0.1, 0.25, length(f - 0.5)));
	c = mix(c, vec3(0.3, 0.2, 0.32), spot * 0.6);
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	c *= 0.7 + 0.3 * smoothstep(0.0, 0.08, edge);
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
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
