shader_type canvas_item;
// DRAFT. The Void Realm layer, drawn over the stage picture and under the fighters.
// Each moment is a 0..1 value the director animates:
//   whiten   - the world outside the burst washes out to white
//   burst    - a black burst with torn edges blooms out from behind the caster, full of light
//              streaks shooting outward (violet, red, white)
//   warp     - the streaks stretch and speed up, like flying through space
//   space    - the void opens from the burst's centre while the streaks fade
//   collapse - the whole void shrinks into the black hole, light sucked inward, and the
//              normal stage shows again around it
// Inside the void the gas disc swirls slowly round the hole and the stars twinkle.

uniform float whiten : hint_range(0.0, 1.0) = 0.0;
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform float warp : hint_range(0.0, 1.0) = 0.0;
uniform float space : hint_range(0.0, 1.0) = 0.0;
uniform float collapse : hint_range(0.0, 1.0) = 0.0;
// Brightens the ring of light round the hole (the finisher).
uniform float flare : hint_range(0.0, 1.0) = 0.0;
// Where the burst starts (behind the caster), 0..1 across and down the layer.
uniform vec2 burst_center = vec2(0.33, 0.65);
uniform bool has_space = false;
uniform sampler2D space_picture : source_color, filter_linear, repeat_disable;
uniform vec2 hole_center = vec2(0.4967, 0.2206);
uniform float hole_radius = 168.0;
uniform float swirl_speed = 0.25;
uniform vec4 streak_violet : source_color = vec4(0.6, 0.35, 1.0, 1.0);
uniform vec4 streak_red : source_color = vec4(1.0, 0.25, 0.45, 1.0);
uniform vec4 streak_white : source_color = vec4(1.0);

const vec2 VIEW = vec2(1920.0, 1080.0);
// Farther than any screen corner from any point on screen.
const float MAX_R = 2300.0;
// The gas disc is a tilted, flattened circle seen from the side.
const float DISC_TILT = -0.14;
const float DISC_SQUASH = 0.42;
// Each swirl cycle lasts this long; two cycles overlap so the flow never winds up.
const float SWIRL_CYCLE = 2.0;
const vec3 VOID_BLACK = vec3(0.01, 0.0, 0.025);

// A hash without sin(), which loses precision on some laptop GPUs.
float hash(highp vec2 p) {
	p = 50.0 * fract(p * 0.3183099 + vec2(0.71, 0.113));
	return fract(p.x * p.y * (p.x + p.y));
}

float noise(highp vec2 p) {
	highp vec2 i = floor(p);
	highp vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return 0.55 * noise(p) + 0.3 * noise(p * 2.3 + 7.1) + 0.15 * noise(p * 5.1 + 3.7);
}

vec2 turn(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

vec3 picture(vec2 uv) {
	// Mirrored past the edges: the collapse pulls space in from beyond the frame, and
	// stretched edge pixels would show as streaks.
	uv = 1.0 - abs(1.0 - mod(abs(uv), 2.0));
	if (has_space) {
		return texture(space_picture, uv).rgb;
	}
	// Placeholder: dark blue space with a few stars.
	float star = step(0.995, hash(floor(uv * VIEW / 3.0)));
	return mix(vec3(0.02, 0.02, 0.06), vec3(0.08, 0.06, 0.18), uv.y * 0.5) + vec3(star);
}

// The disc's details flow round the hole while its shape stays put: two copies of the
// picture, each turned a little and moving on, cross-fade so the turning never builds up.
vec3 space_at(vec2 uv) {
	vec2 hole = hole_center * VIEW;
	vec2 d = uv * VIEW - hole;
	vec2 q = turn(d, -DISC_TILT);
	q.y /= DISC_SQUASH;
	float r = length(q);
	float inner = hole_radius * 1.03;
	float round_r = length(d);
	// The hole and its thin ring of light stay perfectly still: only the gas beyond swirls.
	float amount = smoothstep(inner, inner * 1.3, r) * (1.0 - smoothstep(hole_radius * 3.0, hole_radius * 5.5, r))
			* smoothstep(hole_radius * 1.2, hole_radius * 1.7, round_r);
	vec3 col;
	if (amount > 0.0) {
		float spin = swirl_speed * 1.6 * hole_radius / max(r, inner) * amount;
		float phase0 = fract(TIME / SWIRL_CYCLE);
		float phase1 = fract(TIME / SWIRL_CYCLE + 0.5);
		vec2 q0 = turn(q, (phase0 - 0.5) * spin);
		vec2 q1 = turn(q, (phase1 - 0.5) * spin);
		q0.y *= DISC_SQUASH;
		q1.y *= DISC_SQUASH;
		vec3 a = picture((hole + turn(q0, DISC_TILT)) / VIEW);
		vec3 b = picture((hole + turn(q1, DISC_TILT)) / VIEW);
		col = mix(b, a, 1.0 - abs(2.0 * phase0 - 1.0));
	} else {
		col = picture(uv);
	}
	// Stars twinkle: only the brightest specks change.
	float lum = dot(col, vec3(0.333));
	float twinkle = noise(uv * vec2(260.0, 146.0) + vec2(TIME * 0.9, 0.0));
	col *= 1.0 + (twinkle - 0.5) * 0.7 * smoothstep(0.7, 0.95, lum) * smoothstep(hole_radius * 1.4, hole_radius * 2.4, round_r);
	// The ring of light flares for the finisher.
	float ring = exp(-abs(round_r - hole_radius * 1.02) / 14.0);
	col += vec3(0.85, 0.8, 1.0) * ring * flare * 1.5;
	return col;
}

// Hundreds of thin straight streaks shooting out from c (or falling in, inward = true).
vec3 streaks(vec2 p, vec2 c, float speed, float stretch, bool inward) {
	vec2 d = p - c;
	float r = length(d);
	float a = atan(d.y, d.x) / 6.2831853 + 0.5;
	vec3 sum = vec3(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float count = layer == 0 ? 220.0 : 131.0;
		float bin = floor(a * count);
		float lf = float(layer);
		float h = hash(vec2(bin, lf * 17.0 + 3.0));
		if (h > 0.6) {
			continue;
		}
		float h2 = hash(vec2(bin * 1.7, 9.1 + lf));
		float h3 = hash(vec2(bin * 0.37, 4.4 + lf));
		float middle = (bin + 0.25 + 0.5 * h2) / count;
		float across_px = abs(a - middle) * 6.2831853 * r;
		float across = 1.0 - smoothstep(0.0, 0.8 + 1.8 * h3, across_px);
		float travel = fract(h2 * 7.0 + TIME * (0.5 + h) * speed);
		float head = (inward ? 1.0 - travel : travel) * MAX_R * 0.8;
		float len = (120.0 + 380.0 * h3) * stretch;
		float along;
		if (inward) {
			along = smoothstep(head + len, head, r) * step(head, r);
		} else {
			along = smoothstep(head - len, head, r) * step(r, head);
		}
		vec3 tint = h3 < 0.45 ? streak_violet.rgb : (h3 < 0.75 ? streak_red.rgb : streak_white.rgb);
		sum += tint * across * along * 1.6;
	}
	// A white-hot core where they come from.
	sum += vec3(1.0, 0.95, 1.0) * exp(-r / 70.0);
	return sum;
}

// 1 inside the burst: a torn, splattered edge round c.
float burst_mask(vec2 p, vec2 c) {
	vec2 d = p - c;
	float r = length(d);
	vec2 dir = d / max(r, 0.001);
	float edge = burst * MAX_R * 0.75 * (0.75 + 0.4 * fbm(dir * 2.5 + 7.0) + 0.15 * noise(dir * 11.0));
	float inside = smoothstep(edge + 5.0, edge - 5.0, r);
	// Ink drops flung just past the edge.
	vec2 cell = floor(p / 26.0);
	vec2 in_cell = fract(p / 26.0) - 0.5;
	float drop = step(0.9, hash(cell)) * step(length(in_cell) * 26.0, 3.0 + 8.0 * hash(cell + 1.3));
	drop *= step(edge * 0.95, r) * step(r, edge * 1.2);
	return max(inside, drop);
}

void fragment() {
	vec2 uv = UV;
	vec2 p = uv * VIEW;
	vec3 col = vec3(1.0);
	float alpha = whiten;
	if (collapse > 0.0) {
		// Everything falls into the hole: the void closes in a ragged circle round it, the
		// space inside twists and is pulled inward, a bright rim runs along the closing edge,
		// light streaks pour in, and the normal stage shows again outside.
		vec2 hole = hole_center * VIEW;
		vec2 d = p - hole;
		float rr = length(d);
		float reach = (1.0 - collapse) * MAX_R;
		float edge = reach * (0.88 + 0.12 * noise(d / max(rr, 0.001) * 5.0 + vec2(TIME * 2.0, 0.0)));
		alpha = smoothstep(edge, edge - 30.0, rr);
		vec2 source = hole + turn(d, collapse * 1.4 * exp(-rr / 700.0)) * (1.0 + 0.35 * collapse);
		col = space_at(source / VIEW);
		col += streaks(p, hole, 3.0, 2.0, true) * collapse * alpha;
		float rim = exp(-abs(rr - edge) / 9.0) * step(1.0, reach);
		col = mix(col, mix(streak_violet.rgb, vec3(1.0), 0.6), rim);
		alpha = max(alpha, rim);
		// The last point of light where it all went, gone at the very end.
		float point = exp(-rr / (25.0 + 50.0 * collapse)) * smoothstep(0.55, 0.85, collapse)
				* (1.0 - smoothstep(0.93, 1.0, collapse));
		col = mix(col, vec3(1.0), point);
		alpha = max(alpha, point);
	} else if (burst > 0.0) {
		vec2 c = burst_center * VIEW;
		float inside = burst >= 1.0 ? 1.0 : burst_mask(p, c);
		vec3 deep = VOID_BLACK;
		if (space < 1.0) {
			deep += streaks(p, c, 1.0 + warp * 4.0, 1.0 + warp * 3.0, false) * (1.0 - space);
		}
		if (space > 0.0) {
			float open_r = space * MAX_R * 0.8;
			float ragged = (fbm(p / 260.0) - 0.5) * 260.0;
			float opened = smoothstep(open_r + 60.0, open_r - 60.0, length(p - c) + ragged);
			deep = mix(deep, space_at(uv) + (deep - VOID_BLACK) * 0.5, opened);
		}
		col = mix(col, deep, inside);
		alpha = max(alpha, inside);
	}
	COLOR = vec4(col, alpha);
}
