shader_type canvas_item;
// Menu background: two worlds split by a glowing slanted seam, with ink smoke drifting through.
uniform vec4 left_color : source_color = vec4(0.42, 0.07, 0.06, 1.0);
uniform vec4 right_color : source_color = vec4(0.05, 0.16, 0.3, 1.0);
uniform vec4 seam_color : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform vec4 dark : source_color = vec4(0.02, 0.018, 0.035, 1.0);
// Where the seam crosses the middle (0..1); outside 0..1 leaves only one side.
uniform float split = 0.5;
uniform float lean = 0.16;
uniform float aspect = 1.78;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float smoke(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 1.7) * 0.15;
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	float s = smoke(p * 2.2 + vec2(TIME * 0.05, -TIME * 0.03));
	float s2 = smoke(p * 3.1 - vec2(TIME * 0.07, TIME * 0.02) + s);
	float edge = (UV.x - split) - (0.5 - UV.y) * lean + (s2 - 0.5) * 0.035;
	vec3 side = mix(left_color.rgb, right_color.rgb, step(0.0, edge));
	vec3 c = mix(dark.rgb, side, 0.25 + 0.75 * smoothstep(0.25, 0.85, s2));
	c *= 0.55 + 0.75 * s;
	float seam = exp(-abs(edge) * 95.0) + 0.35 * exp(-abs(edge) * 14.0);
	c += seam_color.rgb * seam * (0.55 + 0.45 * s);
	vec2 v = UV - 0.5;
	c *= 1.0 - dot(v, v) * 1.1;
	COLOR = vec4(c, 1.0);
}
