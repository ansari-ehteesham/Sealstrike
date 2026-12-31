shader_type canvas_item;
// Fighter colour effects in one cheap pass:
//   stage light  - a mood tint, and a coloured rim of light on the top and side edges
//   palette swap - turns two colour ranges of the painting ("cloth" and "scarf", e.g. Fighter A's
//                  blue-purple cloth and gold scarf) to other colours by rotating their hue,
//                  and can colour dark grey cloth (shade_tint); skin and white parts are untouched
//   grey         - greys the picture out (the practice dummy)
//   flash        - the white hit flash

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float grey : hint_range(0.0, 1.0) = 0.0;
// Hue turns, 0..1 = a full turn round the colour wheel. 0 = colours as painted.
uniform float cloth_hue_shift : hint_range(0.0, 1.0) = 0.0;
uniform float scarf_hue_shift : hint_range(0.0, 1.0) = 0.0;
// Colour strength multipliers for the same parts (1 = as painted, 0 = grey).
uniform float cloth_saturation : hint_range(0.0, 3.0) = 1.0;
uniform float scarf_saturation : hint_range(0.0, 3.0) = 1.0;
// Stage light. rim_light.a is the rim strength; 0 skips the extra texture reads.
uniform vec4 light_tint : source_color = vec4(1.0);
uniform vec4 rim_light : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// How far in from the outline the rim reaches, in picture pixels.
uniform float rim_width = 4.0;
// Side edges catch less light than the top edge.
const float RIM_SIDE_SHARE = 0.6;

// Hue ranges (0..1) of the two recolourable parts; defaults fit Fighter A.
uniform vec2 cloth_hues = vec2(0.58, 0.86);
uniform vec2 scarf_hues = vec2(0.08, 0.18);
// Colours dark, colourless cloth (a black robe) with this colour; a = strength, 0 = off.
uniform vec4 shade_tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// What counts as dark grey cloth: saturation below, brightness below (soft edges).
const vec2 SHADE_MAX_SATURATION = vec2(0.12, 0.3);
const vec2 SHADE_MAX_BRIGHTNESS = vec2(0.45, 0.7);
// Tinted cloth is lifted a little so the colour shows on near-black.
const float SHADE_LIFT = 1.35;
// Skin is close to the scarf's hue but much less saturated.
const float SCARF_MIN_SATURATION = 0.55;
const float CLOTH_MIN_SATURATION = 0.12;

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	if (cloth_hue_shift > 0.0 || scarf_hue_shift > 0.0 || cloth_saturation != 1.0 || scarf_saturation != 1.0
			|| shade_tint.a > 0.0) {
		vec3 hsv = rgb_to_hsv(COLOR.rgb);
		bool cloth = hsv.x > cloth_hues.x && hsv.x < cloth_hues.y && hsv.y > CLOTH_MIN_SATURATION;
		bool scarf = hsv.x > scarf_hues.x && hsv.x < scarf_hues.y && hsv.y > SCARF_MIN_SATURATION;
		float turn = cloth ? cloth_hue_shift : (scarf ? scarf_hue_shift : 0.0);
		float strength = cloth ? cloth_saturation : (scarf ? scarf_saturation : 1.0);
		COLOR.rgb = hsv_to_rgb(vec3(fract(hsv.x + turn), clamp(hsv.y * strength, 0.0, 1.0), hsv.z));
		if (shade_tint.a > 0.0) {
			float dark_cloth = (1.0 - smoothstep(SHADE_MAX_SATURATION.x, SHADE_MAX_SATURATION.y, hsv.y))
					* (1.0 - smoothstep(SHADE_MAX_BRIGHTNESS.x, SHADE_MAX_BRIGHTNESS.y, hsv.z));
			vec3 tint = rgb_to_hsv(shade_tint.rgb);
			vec3 tinted = hsv_to_rgb(vec3(tint.x, tint.y, min(hsv.z * SHADE_LIFT, 1.0)));
			COLOR.rgb = mix(COLOR.rgb, tinted, dark_cloth * shade_tint.a);
		}
	}
	COLOR.rgb *= light_tint.rgb;
	if (rim_light.a > 0.0 && COLOR.a > 0.5) {
		// A pixel is on a lit edge if the pixel a little above it (or beside it) is empty.
		vec2 step_size = TEXTURE_PIXEL_SIZE * rim_width;
		float above = texture(TEXTURE, UV - vec2(0.0, step_size.y)).a;
		float left = texture(TEXTURE, UV - vec2(step_size.x, 0.0)).a;
		float right = texture(TEXTURE, UV + vec2(step_size.x, 0.0)).a;
		float edge = max(1.0 - above, RIM_SIDE_SHARE * (1.0 - min(left, right)));
		COLOR.rgb += rim_light.rgb * rim_light.a * edge;
	}
	float brightness = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(brightness), grey);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash);
}
