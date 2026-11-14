shader_type canvas_item;
// Optional als Material: flash 0..1 faerbt das Sprite weiss.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);

void fragment() {
	vec4 t = COLOR;
	COLOR = vec4(mix(t.rgb, flash_color.rgb, flash), t.a);
}
