shader_type spatial;
// Poltergeist: durchscheinendes Laken mit leuchtendem Fresnel-Rand, wabbelndem Saum (GPU, keine CPU-Kosten).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_disabled;

uniform vec4 base : source_color = vec4(0.92, 0.96, 1.0, 0.8);
uniform vec4 rim : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float rim_power = 2.2;
uniform float wobble = 0.045;   // Saum-Wellen (m)
uniform float hem_y = -0.15;    // ab hier (nach unten) wabbelt der Saum

void vertex() {
	float k = clamp((hem_y - VERTEX.y) / 0.65, 0.0, 1.0);   // 0 oben .. 1 am Saum
	float ph = atan(VERTEX.z, VERTEX.x);
	VERTEX.xz += normalize(VERTEX.xz + vec2(0.0001)) * sin(TIME * 4.0 + ph * 5.0) * wobble * k;
	VERTEX.y += sin(TIME * 3.0 + ph * 3.0) * wobble * 0.6 * k;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float shade = 0.85 + 0.15 * smoothstep(-0.8, 0.6, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y);
	ALBEDO = base.rgb * shade;
	ALPHA = clamp(base.a * 0.82 + fres * 0.35, 0.0, 1.0);
	EMISSION = rim.rgb * fres * 1.4 + base.rgb * 0.12;
}
