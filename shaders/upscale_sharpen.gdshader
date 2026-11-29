shader_type canvas_item;
// Leichtes Nachschaerfen (CAS-artig) beim Hochskalieren der 3D-Ansicht, wenn die Render-Aufloesung
// unter der Fensteraufloesung liegt (Grafik NIEDRIG / automatische Aufloesung). 5 Texturzugriffe.
uniform float amount = 0.0;   // 0 = aus, ~0.25..0.5 je nach Skalierung

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(TEXTURE, UV).rgb;
	vec3 n = texture(TEXTURE, UV + vec2(0.0, -px.y)).rgb;
	vec3 s = texture(TEXTURE, UV + vec2(0.0, px.y)).rgb;
	vec3 e = texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb;
	vec3 w = texture(TEXTURE, UV + vec2(-px.x, 0.0)).rgb;
	vec3 mn = min(c, min(min(n, s), min(e, w)));
	vec3 mx = max(c, max(max(n, s), max(e, w)));
	// adaptiv: in kontrastreichen Bereichen weniger (keine Halos)
	vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(0.0001)), 0.0, 1.0));
	vec3 wgt = -amp * amount * 0.2;
	vec3 r = (c + (n + s + e + w) * wgt) / (1.0 + 4.0 * wgt);
	COLOR = vec4(clamp(r, 0.0, 1.0), 1.0);
}
