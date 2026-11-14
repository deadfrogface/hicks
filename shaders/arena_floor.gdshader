shader_type spatial;
render_mode diffuse_toon, specular_disabled;
// Schachbrett-Boden mit Kruemeln, prozedural.
uniform vec2 tiles = vec2(10.0, 10.0);
uniform vec3 col_a : source_color = vec3(0.2, 0.13, 0.24);
uniform vec3 col_b : source_color = vec3(0.17, 0.11, 0.21);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 g = UV * tiles;
	vec2 cell = floor(g);
	float chk = mod(cell.x + cell.y, 2.0);
	vec3 c = mix(col_a, col_b, chk);
	vec2 f = fract(g * 3.0);
	float h = hash(floor(g * 3.0));
	float spot = step(0.93, h) * (1.0 - smoothstep(0.1, 0.25, length(f - 0.5)));
	c = mix(c, vec3(0.3, 0.2, 0.32), spot * 0.6);
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	c *= 0.7 + 0.3 * smoothstep(0.0, 0.08, edge);
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
