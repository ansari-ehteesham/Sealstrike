shader_type canvas_item;
render_mode blend_add, unshaded;
// A flying bolt: a bright head on the right and a torn tail streaming to the left.
uniform vec4 inner : source_color = vec4(1.0);
uniform vec4 middle : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform vec4 outer : source_color = vec4(0.8, 0.1, 0.0, 1.0);
// 1 = ragged flames, lower = smoother water.
uniform float wildness = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float behind = clamp((0.44 - p.x) / 1.4, 0.0, 1.0);
	float n = noise(vec2(p.x * 3.0 + TIME * 13.0, p.y * 3.5)) * 0.65 + noise(vec2(p.x * 7.0 + TIME * 21.0, p.y * 8.0)) * 0.35;
	float sway = (n - 0.5) * behind * 0.9 * wildness;
	float width = mix(0.62, 0.1, pow(behind, 0.8));
	float ahead = clamp((p.x - 0.44) / 0.5, 0.0, 1.0);
	width *= sqrt(max(1.0 - ahead * ahead, 0.0));
	float body = 1.0 - smoothstep(0.0, max(width, 0.001), abs(p.y + sway));
	body *= mix(1.0, smoothstep(0.15, 0.75, n + 0.45 - behind * 0.6), behind);
	float core = pow(body, 2.6) * (1.0 - behind * 0.75);
	vec3 c = outer.rgb * smoothstep(0.0, 0.45, body);
	c = mix(c, middle.rgb, smoothstep(0.2, 0.7, body));
	c = mix(c, inner.rgb, smoothstep(0.35, 0.9, core));
	COLOR = vec4(c, body * COLOR.a);
}
