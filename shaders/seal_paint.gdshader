shader_type canvas_item;
render_mode unshaded;
// Brings a painted effect picture (fire, water, lightning, wind) to life:
//   sway - the painting ripples, more the further it is from still_point
//   rise - it grows from the bottom edge up (1 = all of it shows)
//   fade - it burns away in patches (1 = gone)
uniform vec2 still_point = vec2(0.5, 1.0);
uniform float sway = 0.03;
// Which way the ripples travel.
uniform vec2 flow = vec2(6.0, 0.0);
uniform float rise : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform float glow = 1.0;

const float SOFT = 0.2;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float a = noise(UV * 5.0 + flow * TIME);
	float b = noise(UV * 5.0 + flow * TIME + 37.0);
	vec2 at = UV + (vec2(a, b) - 0.5) * 2.0 * sway * smoothstep(0.05, 0.8, distance(UV, still_point));
	vec4 c = texture(TEXTURE, at);
	c.a *= step(0.0, at.x) * step(at.x, 1.0) * step(0.0, at.y) * step(at.y, 1.0);
	c.a *= smoothstep(0.0, SOFT, rise * (1.0 + SOFT * 2.0) - (1.0 - UV.y) - a * SOFT);
	c.a *= smoothstep(fade * (1.0 + SOFT) - SOFT, fade * (1.0 + SOFT), b + 0.001);
	COLOR = vec4(c.rgb * glow, c.a * COLOR.a);
}
