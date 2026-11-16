shader_type canvas_item;
// Spieler nimmt Schaden: roter Rand-Puls nur im eigenen Splitscreen-View, aussen Spielerfarbe. strength 1 -> 0.
uniform vec4 tint : source_color = vec4(1.0, 0.12, 0.08, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float strength = 0.0;
uniform float amount = 0.55;

void fragment() {
	vec2 d = UV - 0.5;
	d.x *= 1.2;
	float r = length(d);
	float v = smoothstep(0.3, 0.72, r);
	float edge = smoothstep(0.58, 0.74, r);
	vec3 col = mix(tint.rgb, rim.rgb, edge * 0.7);
	COLOR = vec4(col, clamp(v * strength * amount + edge * strength * 0.25, 0.0, 0.9));
}
