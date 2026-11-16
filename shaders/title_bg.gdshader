shader_type spatial;
// Titel-Rueckwand: Sonnenstrahlen hinter dem Logo, Blasen, Kantinen-Kacheln unten. Unshaded, im Shader animiert.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 col_a : source_color = vec4(0.1, 0.06, 0.14, 1.0);
uniform vec4 col_b : source_color = vec4(0.34, 0.13, 0.36, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.54, 0.12, 1.0);
uniform vec4 tile_a : source_color = vec4(0.92, 0.9, 0.84, 1.0);
uniform vec4 tile_b : source_color = vec4(0.3, 0.62, 0.6, 1.0);
uniform vec2 center = vec2(0.5, 0.32);
uniform float aspect = 2.4;
uniform float rays = 18.0;
uniform float band_y = 0.62;
uniform float kick = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	vec2 p = uv - center;
	p.x *= aspect;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ray = smoothstep(0.42, 0.58, fract(a / 6.28318 * rays + TIME * 0.035));
	vec3 c = mix(col_b.rgb, col_a.rgb, smoothstep(0.0, 1.1, r));
	c = mix(c, c * 1.3 + accent.rgb * 0.06, ray * (1.0 - smoothstep(0.05, 1.3, r)) * (0.5 + 0.25 * kick));
	c += accent.rgb * (0.18 + 0.12 * kick) * (1.0 - smoothstep(0.0, 0.55, r));
	vec2 g = uv * vec2(aspect, 1.0) * 5.0 + vec2(0.0, TIME * 0.2);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(id);
	vec2 o = (vec2(h, hash(id + 3.1)) - 0.5) * 0.5;
	float br = 0.07 + 0.12 * h;
	float d = length(f - o);
	float bub = (1.0 - smoothstep(br - 0.015, br, d)) * smoothstep(br - 0.06, br - 0.01, d);
	c += accent.rgb * bub * 0.25 * step(0.5, h);
	// Kacheln unten (hinter der Bande)
	vec2 tc = floor(vec2(uv.x * aspect * 7.0, (uv.y - band_y) * 7.0));
	float chk = mod(tc.x + tc.y, 2.0);
	float band = smoothstep(band_y, band_y + 0.004, uv.y);
	c = mix(c, mix(tile_a.rgb, tile_b.rgb, chk) * 0.8, band);
	c = mix(c, vec3(0.07, 0.03, 0.1), smoothstep(band_y - 0.015, band_y, uv.y) * (1.0 - band));
	ALBEDO = c;
}
