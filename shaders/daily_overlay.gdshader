shader_type canvas_item;
// Tages-Mod Bildschirm-Overlay. mode: 0 eiszeit (Frostrand), 1 nachtschicht (Vignette),
// 2 turbo (Speedlines), 3 glaskanone (Glas-Glanz), 4 dauerhicks (Puls-Rand), 5 gurkenregen (gruener Rand)
uniform int mode = 0;
uniform float strength = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.0, 0.75));
	float edge = smoothstep(0.32, 0.62, r);
	vec4 o = vec4(0.0);
	if (mode == 0) {
		float n = noise(uv * 18.0) * 0.6 + noise(uv * 46.0) * 0.4;
		float f = smoothstep(0.55, 0.75, edge + n * 0.45);
		o = vec4(vec3(0.85, 0.95, 1.0), f * 0.55);
	} else if (mode == 1) {
		o = vec4(0.02, 0.0, 0.08, smoothstep(0.15, 0.7, r) * 0.82);
	} else if (mode == 2) {
		float a = atan(c.y, c.x);
		float s = step(0.82, hash(vec2(floor(a * 40.0), floor(TIME * 12.0))));
		o = vec4(1.0, 0.95, 0.6, s * edge * 0.35);
	} else if (mode == 3) {
		float band = smoothstep(0.03, 0.0, abs(fract(uv.x + uv.y * 0.6 - TIME * 0.12) - 0.5));
		o = vec4(0.75, 0.95, 1.0, band * 0.12 + edge * 0.12);
	} else if (mode == 4) {
		float p = 0.5 + 0.5 * sin(TIME * 5.0);
		o = vec4(0.7, 0.3, 1.0, edge * (0.12 + 0.18 * p));
	} else {
		o = vec4(0.35, 0.8, 0.25, edge * 0.22);
	}
	o.a *= strength;
	COLOR = o;
}
