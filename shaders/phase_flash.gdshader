shader_type canvas_item;
// Boss-Phasenwechsel: kurzer Bildschirm-Blitz mit chromatischer Verschiebung + rotem Rand. strength 1 -> 0.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.15, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = (uv - 0.5);
	float r = length(d);
	vec2 off = d * 0.035 * strength;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	float flash = strength * strength * 0.55;
	float edge = smoothstep(0.25, 0.75, r) * strength * 0.6;
	col = mix(col, tint.rgb, clamp(edge, 0.0, 1.0));
	col += tint.rgb * flash;
	COLOR = vec4(col, 1.0);
}
