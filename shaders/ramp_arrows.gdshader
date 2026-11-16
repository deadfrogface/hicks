shader_type spatial;
// Rampen-Decal (Turm): Chevron-Pfeile laufen bergauf (-X lokal), im Shader animiert.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float count = 5.0;
uniform float speed = 0.9;
uniform float alpha = 0.85;
uniform vec4 ink : source_color = vec4(0.16, 0.09, 0.12, 1.0);

void fragment() {
	float y = abs(UV.y - 0.5) * 2.0;
	float f = fract(UV.x * count - y * 0.6 + TIME * speed);
	float chev = smoothstep(0.0, 0.05, f) * (1.0 - smoothstep(0.24, 0.3, f));
	float edge = 1.0 - smoothstep(0.78, 0.95, y);
	// Rand-Streifen (Fahrspur) links/rechts
	float lane = smoothstep(0.86, 0.9, y) * (1.0 - smoothstep(0.97, 1.0, y));
	// dunkler Rand um Chevron/Spur -> lesbar auch auf hellen Rampen (Eisdiele/Kueche)
	float rim = smoothstep(-0.06, 0.0, f - 1.0) + (1.0 - smoothstep(0.3, 0.37, f));
	float lane_r = smoothstep(0.82, 0.86, y) * (1.0 - smoothstep(0.99, 1.0, y));
	float inner = max(chev * edge, lane);
	float outer = max(clamp(rim, 0.0, 1.0) * edge, lane_r);
	float a = max(inner, outer * 0.75) * alpha;
	ALBEDO = mix(ink.rgb, col.rgb, inner);
	ALPHA = a;
}
