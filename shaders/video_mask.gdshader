shader_type canvas_item;
// Shows a moving-background video only where its mask is white, so the sharp still painting
// underneath stays visible everywhere else.

uniform sampler2D mask : filter_linear, repeat_disable;

void fragment() {
	// COLOR already holds the video picture times the node's modulate colour.
	COLOR.a *= texture(mask, UV).r;
}
