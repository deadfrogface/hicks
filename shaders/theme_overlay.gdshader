shader_type canvas_item;
// Themen-Wellen Overlay (Fx.theme_wave). mode 0 ZOMBIE-HORDE: kraenklich gruener Bodennebel von unten + Rand-Schleier,
// mode 1 GEISTERSTUNDE: kaltes Blau-Lila-Dimmen, Vignette, langsam ziehende Schleier. strength 0..1 (Ein-/Ausblenden).
uniform int mode = 0;
uniform float strength = 1.0;
uniform float pulse = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 9.1) * 0.15; }

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.0, 0.75));
	float edge = smoothstep(0.3, 0.65, r);
	vec4 o;
	if (mode == 0) {
		float n = fbm(vec2(uv.x * 5.0 + TIME * 0.12, uv.y * 3.0 - TIME * 0.05));
		float low = smoothstep(0.45, 1.0, uv.y);           // Nebel sammelt sich unten
		float fog = clamp(low * 0.7 + edge * 0.6, 0.0, 1.0) * (0.55 + 0.45 * n);
		vec3 col = mix(vec3(0.32, 0.55, 0.12), vec3(0.6, 0.85, 0.25), n);
		o = vec4(col, 0.06 + fog * (0.32 + 0.1 * pulse));
	} else {
		float n = fbm(vec2(uv.x * 3.0 - TIME * 0.06, uv.y * 4.0 + TIME * 0.03));
		float veil = smoothstep(0.5, 0.8, n) * 0.22;
		float dim = 0.26 + smoothstep(0.2, 0.7, r) * 0.5;
		vec3 col = mix(vec3(0.08, 0.05, 0.26), vec3(0.6, 0.65, 1.0), veil * 3.0);
		o = vec4(col, dim + veil - 0.08 * pulse);
	}
	o.a = clamp(o.a, 0.0, 1.0) * strength;
	COLOR = o;
}
