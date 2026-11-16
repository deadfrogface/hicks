shader_type canvas_item;
// Ergebnis-/Pause-Overlay (Fx.ui_overlay): Spielbild entsaettigen, abdunkeln, Vignette,
// pulsierender Rand in Gewinnerfarbe. Laeuft auch bei pausiertem Baum (TIME).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float desat = 0.65;
uniform float darken = 0.25;
uniform float vignette = 0.65;
uniform vec4 tint : source_color = vec4(0.32, 0.12, 0.4, 1.0);
uniform float tint_amt = 0.22;
uniform vec4 rim : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float blur = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec3 s = textureLod(screen_tex, SCREEN_UV, blur).rgb;
	float l = dot(s, vec3(0.299, 0.587, 0.114));
	vec3 c = mix(s, vec3(l), desat * fade);
	c = mix(c, c * tint.rgb * 2.2, tint_amt * fade);
	c *= 1.0 - darken * fade;
	float v = smoothstep(0.3, 0.95, length((UV - 0.5) * vec2(1.25, 1.0)));
	c *= 1.0 - vignette * fade * v;
	c += rim.rgb * rim.a * fade * v * (0.65 + 0.35 * sin(TIME * 3.2));
	COLOR = vec4(c, 1.0);
}
