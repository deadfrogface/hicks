shader_type spatial;
// Poltergeist: durchscheinendes Laken mit leuchtendem Fresnel-Rand, wabbelndem Saum (GPU, keine CPU-Kosten).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_disabled;

uniform vec4 base : source_color = vec4(0.92, 0.96, 1.0, 0.8);
uniform vec4 rim : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float rim_power = 2.2;
uniform float wobble = 0.045;   // Saum-Wellen (m)
uniform float hem_y = -0.15;    // ab hier (nach unten) wabbelt der Saum
uniform float stripes = 0.0;    // >0: Bonbon-Spiralstreifen (Minz-Geist), drehen sich langsam
uniform vec4 stripe_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
varying vec3 opos;

void vertex() {
	opos = VERTEX;
	float k = clamp((hem_y - VERTEX.y) / 0.65, 0.0, 1.0);   // 0 oben .. 1 am Saum
	float ph = atan(VERTEX.z, VERTEX.x);
	VERTEX.xz += normalize(VERTEX.xz + vec2(0.0001)) * sin(TIME * 4.0 + ph * 5.0) * wobble * k;
	VERTEX.y += sin(TIME * 3.0 + ph * 3.0) * wobble * 0.6 * k;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float shade = 0.85 + 0.15 * smoothstep(-0.8, 0.6, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y);
	vec3 alb = base.rgb;
	if (stripes > 0.0) {
		float u = atan(opos.z, opos.x) / 6.2831853 * 5.0 + opos.y * 0.9 - TIME * 0.25;
		float d = abs(fract(u) - 0.5);
		float w = fwidth(u) * 1.5 + 0.01;
		float band = 1.0 - smoothstep(0.13, 0.13 + w, d);
		alb = mix(alb, stripe_col.rgb, band * stripes);
	}
	ALBEDO = alb * shade;
	ALPHA = clamp(base.a * 0.82 + fres * 0.35, 0.0, 1.0);
	EMISSION = rim.rgb * fres * 1.4 + base.rgb * 0.12;
}
