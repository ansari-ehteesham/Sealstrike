shader_type canvas_item;
// Makes painted waterfalls flow: the painting's own strokes slide down, with light and dark
// streaks running over them. Only drawn where the mask is white.

uniform sampler2D mask : filter_linear, repeat_disable;
// How far a stroke slides before it fades out (part of the picture height), and slides per second.
uniform float slide = 0.045;
uniform float slides_per_second = 1.1;
uniform float streak_speed = 5.5;
uniform vec3 foam : source_color = vec3(0.93, 1.0, 0.98);
uniform vec3 deep : source_color = vec3(0.08, 0.36, 0.42);
varying vec4 tint;

// Whole-number maths: the usual sin() trick rounds differently per pixel on some graphics chips,
// which shows as hard edges.
float random(vec2 cell) {
	uint h = uint(int(cell.x)) * 1597334677u ^ uint(int(cell.y)) * 3812015801u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	return float((h ^ (h >> 13u)) & 65535u) / 65535.0;
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(random(cell), random(cell + vec2(1.0, 0.0)), f.x),
			mix(random(cell + vec2(0.0, 1.0)), random(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// The painting, a little higher up; leaves and rock next to the water never slide into it.
vec3 slid(sampler2D picture, vec2 uv, float phase, vec3 still) {
	vec2 from = uv - vec2(0.0, (phase - 0.5) * slide);
	return mix(still, texture(picture, from).rgb, smoothstep(0.3, 0.9, texture(mask, from).r));
}

void vertex() {
	tint = COLOR;
}

void fragment() {
	float water = texture(mask, UV).r;
	if (water < 0.01) {
		discard;
	}
	vec3 still = texture(TEXTURE, UV).rgb;
	float time = mod(TIME, 600.0);
	float phase = fract(time * slides_per_second);
	vec3 colour = mix(slid(TEXTURE, UV, phase, still), slid(TEXTURE, UV, fract(phase + 0.5), still),
			abs(phase - 0.5) * 2.0);
	// Tall thin cells: 9 pixels wide, 110 high (and a finer, faster layer).
	vec2 pixel = UV * vec2(1920.0, 1080.0);
	float wide = noise(vec2(pixel.x / 9.0, pixel.y / 110.0 - time * streak_speed));
	float thin = noise(vec2(pixel.x / 4.0 + 31.0, pixel.y / 70.0 - time * streak_speed * 2.0));
	colour = mix(colour, foam, smoothstep(0.58, 0.9, wide) * 0.42 + smoothstep(0.7, 0.95, thin) * 0.3);
	colour = mix(colour, deep, smoothstep(0.42, 0.1, wide) * 0.3);
	COLOR = vec4(colour, water) * tint;
}
