shader_type canvas_item;
// Menue-/Lobby-Hintergrund (Fx.build_menu_bg / Fx.menu_bg_set): Sonnenstrahlen, Blasen, Vignette,
// Kachel-Band unten. Palette per Arena (Fx.ui_palette). Alles im Shader animiert (laeuft auch pausiert).
uniform vec4 col_a : source_color = vec4(0.10, 0.06, 0.14, 1.0);
uniform vec4 col_b : source_color = vec4(0.32, 0.12, 0.36, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.54, 0.12, 1.0);
uniform vec4 tile_a : source_color = vec4(0.92, 0.9, 0.84, 1.0);
uniform vec4 tile_b : source_color = vec4(0.3, 0.62, 0.6, 1.0);
uniform vec2 center = vec2(0.5, 0.4);
uniform float rays = 16.0;
uniform float speed = 0.04;
uniform float band_y = 0.84;
uniform float alpha = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 uv = UV;
	vec2 p = uv - center;
	p.x *= aspect;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ray = smoothstep(0.45, 0.55, fract(a / 6.28318 * rays + TIME * speed));
	vec3 c = mix(col_b.rgb, col_a.rgb, smoothstep(0.0, 0.95, r));
	c = mix(c, c * 1.22 + accent.rgb * 0.05, ray * (1.0 - smoothstep(0.05, 1.1, r)) * 0.55);
	// Kern-Glow hinter dem Logo
	c += accent.rgb * 0.16 * (1.0 - smoothstep(0.0, 0.45, r));
	// Blasen (Schluckauf) steigen auf
	vec2 g = uv * vec2(aspect, 1.0) * 6.0 + vec2(0.0, TIME * 0.18);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(id);
	vec2 o = (vec2(h, hash(id + 3.1)) - 0.5) * 0.5;
	float br = 0.07 + 0.12 * h;
	float d = length(f - o);
	float bub = (1.0 - smoothstep(br - 0.015, br, d)) * smoothstep(br - 0.06, br - 0.01, d);
	c += accent.rgb * bub * 0.22 * step(0.5, h);
	// Kachel-Band unten (Kantinen-Boden), mit Tinten-Kante
	vec2 tc = floor(vec2(uv.x * aspect * 14.0 + TIME * 0.25, (uv.y - band_y) * 14.0));
	float chk = mod(tc.x + tc.y, 2.0);
	float band = smoothstep(band_y, band_y + 0.004, uv.y);
	vec3 tile = mix(tile_a.rgb, tile_b.rgb, chk) * mix(0.55, 0.85, smoothstep(band_y, 1.0, uv.y));
	c = mix(c, tile, band);
	c = mix(c, vec3(0.07, 0.03, 0.1), smoothstep(band_y - 0.012, band_y, uv.y) * (1.0 - band));
	// Vignette
	c *= 1.0 - 0.5 * smoothstep(0.4, 1.05, length((uv - 0.5) * vec2(1.25, 1.0)));
	COLOR = vec4(c, alpha);
}
