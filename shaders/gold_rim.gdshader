shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
// Gold-Elite-Rand: Outline-Pass mit pulsierender Breite + wandernder Glanzlinie
uniform float width = 0.07;
uniform vec4 gold : source_color = vec4(1.0, 0.78, 0.15, 1.0);
uniform vec4 shine : source_color = vec4(1.0, 1.0, 0.85, 1.0);
varying float wy;
void vertex() {
	float w = width * (1.0 + 0.25 * sin(TIME * 6.0));
	VERTEX += NORMAL * w;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y + (MODEL_MATRIX * vec4(VERTEX, 1.0)).x * 0.4;
}
void fragment() {
	float band = smoothstep(0.82, 1.0, sin(wy * 3.0 - TIME * 5.0));
	ALBEDO = mix(gold.rgb, shine.rgb, band);
}
