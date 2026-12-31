shader_type canvas_item;
render_mode blend_mix, unshaded;
// A pillar of flame standing on the floor (bottom edge of the rectangle).
uniform vec4 inner : source_color = vec4(1.0);
uniform vec4 middle : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform vec4 outer : source_color = vec4(0.8, 0.1, 0.0, 1.0);
uniform float rise : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float n = noise(vec2(x * 2.5, up * 7.0 - TIME * 11.0)) * 0.6 + noise(vec2(x * 6.0, up * 15.0 - TIME * 19.0)) * 0.4;
	float width = 0.58 + 0.3 * exp(-up * 9.0) + 0.1 * up;
	width *= 1.0 - fade * 0.8;
	float body = 1.0 - smoothstep(0.0, width, abs(x + (n - 0.5) * 0.5 * (0.3 + up)));
	body *= smoothstep(0.0, 0.25, rise - up + n * 0.35);
	body *= smoothstep(fade * 1.4 - 0.4, fade * 1.4, n + 0.15 * (1.0 - fade));
	vec3 c = outer.rgb * smoothstep(0.0, 0.4, body);
	c = mix(c, middle.rgb, smoothstep(0.15, 0.6, body));
	c = mix(c, inner.rgb, smoothstep(0.55, 1.0, body));
	COLOR = vec4(c, body * (1.0 - fade));
}
