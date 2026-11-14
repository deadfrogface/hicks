shader_type canvas_item;
// Vollbild-Overlay: Vignette + Hitze-Rand (rot pulsierend) + leichte Chromatik bei Shake.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float aberration : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float d = length(c);
	float ab = aberration * 0.006;
	float wob = heat * 0.003 * sin(uv.y * 40.0 + TIME * 6.0);
	vec3 col;
	col.r = texture(screen_tex, uv + c * ab + vec2(wob, 0.0)).r;
	col.g = texture(screen_tex, uv + vec2(wob, 0.0)).g;
	col.b = texture(screen_tex, uv - c * ab + vec2(wob, 0.0)).b;
	col *= 1.0 - smoothstep(0.35, 0.85, d) * vignette;
	float pulse = 0.6 + 0.4 * sin(TIME * (4.0 + heat * 10.0));
	float edge = smoothstep(0.3, 0.75, d) * heat * heat * pulse;
	col = mix(col, vec3(1.0, 0.15, 0.05), edge * 0.6);
	COLOR = vec4(col, 1.0);
}
