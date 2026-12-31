shader_type canvas_item;
// DRAFT 1. The Realm Seal layer, drawn over the stage picture and under the fighters.
// Three moments, each a 0..1 value the realm script animates:
//   ink    - black ink soaks in from the screen edges and from the caster's feet
//   reveal - the ink washes away from the caster, showing the scroll arena
//   clear  - the scroll burns away from the middle like paper on fire, showing the normal stage
// Until the painted arena exists, the arena is a placeholder painted here
// (paper, ink-wash mountains, a red sun, a grey floor).

uniform float ink : hint_range(0.0, 1.0) = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform float clear : hint_range(0.0, 1.0) = 0.0;
// Where the caster stands, 0..1 across the layer.
uniform vec2 center = vec2(0.5, 0.88);
// Height of the fighting floor, 0..1 down the layer.
uniform float floor_v = 0.88;
uniform bool has_arena = false;
uniform sampler2D arena : source_color, filter_linear;
uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.07, 1.0);
uniform vec4 paper_color : source_color = vec4(0.93, 0.89, 0.8, 1.0);
uniform vec4 paper_shadow : source_color = vec4(0.78, 0.72, 0.6, 1.0);
uniform vec4 seal_red : source_color = vec4(0.82, 0.13, 0.09, 1.0);
uniform vec4 burn_color : source_color = vec4(1.0, 0.55, 0.15, 1.0);

const float ASPECT = 1920.0 / 1080.0;
// Width of the soft, ragged edge of the spreading ink.
const float INK_EDGE = 0.05;
// The burnt hole: an oval from the screen centre, 1.0 = touching the middle of each screen
// edge. Keep BURN_START/BURN_END in step with ember_field.gd, which throws the embers.
const float BURN_START = -0.12;
const float BURN_END = 1.62;
// Behind the glowing edge the paper is scorched brown for this far.
const float CHAR_WIDTH = 0.13;
const vec3 CHAR_COLOR = vec3(0.12, 0.06, 0.02);
const vec3 SCORCH_COLOR = vec3(0.55, 0.36, 0.18);
// Flames flicker along the edge this fast.
const float FLAME_SPEED = 3.0;
const vec3 HOT_COLOR = vec3(1.0, 0.92, 0.6);

// A hash without sin(): sin() of big numbers loses precision on some laptop GPUs, which
// shows as blocky steps along the ink edge. highp keeps it smooth there too.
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

// Three layers of noise: big blots with smaller wiggles on their edges, like ink on paper.
float fbm(vec2 p) {
	return 0.55 * noise(p) + 0.3 * noise(p * 2.3 + 7.1) + 0.15 * noise(p * 5.1 + 3.7);
}

// The placeholder arena: an ink painting on an old scroll.
vec3 painted_arena(vec2 uv) {
	float grain = fbm(uv * vec2(9.0, 5.0));
	vec3 col = mix(paper_color.rgb, paper_shadow.rgb, clamp(uv.y * 0.5 + grain * 0.3 - 0.1, 0.0, 1.0));
	// The red sun, high above the fighters' heads, with a soft brushed edge.
	vec2 sun = (uv - vec2(0.5, 0.25)) * vec2(ASPECT, 1.0);
	float sun_edge = 0.17 + 0.012 * (fbm(uv * 30.0) - 0.5);
	col = mix(col, seal_red.rgb, smoothstep(sun_edge, sun_edge - 0.01, length(sun)) * 0.92);
	// Mountains: tall and dark at the left and right edges, low and faint in the middle,
	// so the fighters stay easy to see.
	float side = pow(abs(uv.x - 0.5) * 2.0, 1.6);
	float far_top = 0.6 - 0.1 * fbm(vec2(uv.x * 3.0, 1.0)) - 0.12 * side;
	col = mix(col, mix(col, ink_color.rgb, 0.22), smoothstep(far_top, far_top + 0.01, uv.y));
	float near_top = 0.72 - 0.38 * side * (0.6 + 0.5 * fbm(vec2(uv.x * 5.0, 4.0)));
	float near_ink = mix(0.35, 0.85, side);
	float wash = smoothstep(near_top, near_top + 0.012, uv.y) * (1.0 - smoothstep(near_top, floor_v, uv.y) * 0.5);
	col = mix(col, ink_color.rgb, wash * near_ink);
	// Mist band low behind the floor.
	col = mix(col, paper_color.rgb, smoothstep(floor_v - 0.14, floor_v - 0.02, uv.y) * 0.55);
	// The floor: a flat grey ink wash with sideways brush streaks, and a dark line at its top.
	if (uv.y > floor_v) {
		float streak = fbm(vec2(uv.x * 2.0, uv.y * 40.0));
		col = mix(vec3(0.42, 0.4, 0.38), vec3(0.24, 0.23, 0.22), streak);
		col = mix(col, ink_color.rgb, smoothstep(floor_v + 0.012, floor_v, uv.y) * 0.8);
	}
	return col;
}

void fragment() {
	vec2 uv = UV;
	// An if, not ?:, so the placeholder painting is not worked out when the picture is used.
	vec3 picture;
	if (has_arena) {
		picture = texture(arena, uv).rgb;
	} else {
		picture = painted_arena(uv);
	}
	vec3 col = picture;
	float alpha = 1.0;
	// Once the arena is fully open (the whole fight and the burn) the ink needs no work.
	if (reveal < 1.0) {
		float wiggle = fbm(uv * vec2(6.0, 3.4));
		// Ink comes from the nearest screen edge or from the caster, whichever is closer.
		float edge = min(min(uv.x, 1.0 - uv.x) * ASPECT, min(uv.y, 1.0 - uv.y));
		float from_caster = length((uv - center) * vec2(ASPECT, 1.0));
		float field = min(edge * 1.5, from_caster * 0.8) + (wiggle - 0.5) * 0.25;
		float reach = ink * 1.25 - 0.15;
		float inked = smoothstep(reach + INK_EDGE, reach - INK_EDGE, field);
		// The arena opens from the caster outwards, the same ragged way.
		float open_field = from_caster + (fbm(uv * vec2(5.0, 3.0) + 11.0) - 0.5) * 0.3;
		float open_reach = reveal * 2.4 - 0.15;
		float opened = smoothstep(open_reach + INK_EDGE, open_reach - INK_EDGE, open_field);
		// The fresh edge of the ink is a little lighter and browner, like wet ink soaking in.
		vec3 ink_rgb = mix(ink_color.rgb, vec3(0.25, 0.2, 0.17), smoothstep(0.6, 1.0, inked) * (1.0 - inked) * 4.0);
		col = mix(ink_rgb, picture, opened);
		alpha = max(inked, opened);
	}
	// The scroll burns away from the middle like paper caught by fire: a ragged hole with a
	// thin white-hot line, an orange glow, then a band of scorched brown paper.
	if (clear > 0.0) {
		// Big bites, smaller tears on their edges, and fine jagged fibres: torn, not round.
		float bites = noise(uv * vec2(4.0, 2.6) + 5.0);
		float torn = noise(uv * vec2(14.0, 8.0) + 3.0);
		float fibres = noise(uv * vec2(70.0, 40.0));
		float burn_field = length((uv - vec2(0.5)) * 2.0) + (bites - 0.5) * 0.45 + (torn - 0.5) * 0.16 + (fibres - 0.5) * 0.035;
		float d = burn_field - mix(BURN_START, BURN_END, clear);
		float paper = smoothstep(-0.004, 0.004, d);
		// Scorch: light brown far out, nearly black right at the edge.
		float char_width = CHAR_WIDTH * (0.5 + torn);
		float scorch = 1.0 - smoothstep(0.0, char_width, d);
		col = mix(col, SCORCH_COLOR * col, scorch * 0.8);
		col = mix(col, CHAR_COLOR, (1.0 - smoothstep(0.0, char_width * 0.35, d)) * 0.9);
		// Flickering flame along the edge, then the white-hot line itself.
		float flicker = noise(uv * vec2(40.0, 24.0) + vec2(0.0, TIME * FLAME_SPEED));
		col = mix(col, burn_color.rgb, (1.0 - smoothstep(0.0, 0.012 + 0.03 * flicker, d)));
		col = mix(col, HOT_COLOR, exp(-max(d, 0.0) / (0.004 + 0.006 * flicker)));
		// A soft orange glow spills a little way into the hole.
		float halo = exp(min(d, 0.0) / 0.012) * (1.0 - paper);
		col = mix(burn_color.rgb, col, paper);
		alpha = max(alpha * paper, alpha * halo * 0.6);
	}
	COLOR = vec4(col, alpha);
}
