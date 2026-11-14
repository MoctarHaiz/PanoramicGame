shader_type canvas_item;
// The bandits (BanditView): a flash towards `tint` for a blow, and, as `vanish` goes 0..1, the 2017
// bandit's disappearance (Old/.../bandit/banditMort1-10.png): a glossy liquid-chrome glaze runs over him from
// his middle out, his colours draining to silver and white bands (his head last) while he keeps running, then
// he twirls into a ring of chrome and fades.
// The sprite is a region of the sheet: `region` is that frame (UV position, size), so the twirl turns the
// frame about its own middle and never samples its neighbours.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float vanish : hint_range(0.0, 1.0) = 0.0;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float aspect = 1.0;  // the frame's width over its height
uniform float seed = 0.0;  // each bandit's own ripples
uniform float blow = 0.0;  // the blow's light on it, 1 to 0 (BanditView: for the burst's time)
uniform vec3 blow_at = vec3(0.0, 0.0, 100.0);  // where the ring struck it and how far the blow's light reaches (its picture's px)
#include "res://src/game/character.gdshaderinc"
const float GLAZE_END = 0.6;  // the glaze covers him by then (banditMort6)
// the blow's light on it: its colours a step up, a little warmer (its ink stays ink). (The check of a hotter one,
// 1.75, 1.42, 1.02: "a flat yellow-orange wash that looks like a colour tint, not a lit surface")
const vec3 BLOW_LIGHT = vec3(1.55, 1.4, 1.18);
const float TWIRL_FROM = 0.55;  // the twirl starts (banditMort7)
// (round 20, the judges: "the bandits out-design him: as tall and flashier") their hues kept (the user's design), their
// loudest colours (the teal hair, the gold) quietened past BanditView's grade, and the form's shade a little deeper
// than his: they sit back in the scene's air, Panoramic the hottest, cleanest-lit figure on screen
const float LOUD_SAT = 0.5;  // the saturation over which a colour is pulled down
const float LOUD_KEEP = 0.8;  // how much of that excess stays (0.42 until 2026-11-12: their reds and golds came out khaki)
const float FORM = 0.5;  // the form's shade (Panoramic's: HeroView.FORM)
const vec3 AIR = vec3(0.93, 0.92, 1.0);  // the scene's air over them (the dusk's cool)
// (round 21, the judges: "the bandits read first: as big as him, higher, darker on the sky") their sizes are the user's
// (the strong one as tall as Panoramic): pushed back in value instead, as far things are, into the air between them and
// us: every colour drawn towards the sky's haze (the darks lifted most, the contrast lower, their ink softer), so he is
// the clearest, highest-contrast shape on screen; (round 22, "lighter and more detailed than him") the other way: the
// colour they are drawn towards is the scene's shade (BanditView.RECEDE), their whites pulled down most
uniform vec4 haze : source_color = vec4(0.4, 0.31, 0.38, 1.0);
uniform float haze_amount = 0.0;  // (BanditView.HAZE)
// (round 23, the judges: "ghosted, semi-transparent, a disabled state: plum-grey at the sky's value") a dark core instead:
// every colour's value pulled down (core_value) and its saturation (core_sat), well under the sky and the mesas behind,
// the form and the ink kept, so they read as solid figures; one costume accent of each kind (its head-wrap: the
// bandit's indigo, the strong one's rust) keeps its colour (accent_*), found by its hue round the frame's head
// (BanditView sets `head` with each frame); Panoramic stays the most saturated, highest-contrast figure
uniform float core_sat = 1.0;
uniform float core_value = 1.0;
uniform vec4 core_tint : source_color = vec4(1.0);  // the grey the colours are muted towards (a warm umber: skin, not ash)
uniform float core_floor = 0.0;  // the darkest value (their black cloth keeps its folds, under their ink: not a cut-out)
uniform vec2 head = vec2(0.0);  // this frame's head (sheet px from the pivot: bandit.json head)
uniform vec4 accent_hue = vec4(0.0, 0.0, 1.0, 1.0);  // its hues (degrees, from, to), the least saturation and value
uniform float accent_vmax = 1.0;  // the brightest it is (the skin of the same hue is brighter)
uniform vec4 accent_box = vec4(-80.0, -95.0, 95.0, 8.0);  // where round the head (sheet px: left, top, right, bottom)
uniform float accent_sat = 1.0;  // its saturation and value, times the drawing's
uniform float accent_value = 1.0;
varying vec4 vertex_colour;
varying vec2 local_pos;

void vertex() {
	vertex_colour = COLOR;  // the node's modulate: the picture is sampled again below
	local_pos = VERTEX;
}

// (round 23) 0..1: how much this pixel (as drawn, at `local`) is the kind's costume accent
float accent(vec3 c, vec2 local) {
	float h = char_hue(c);
	float s = char_sat(c);
	float v = max(c.r, max(c.g, c.b));
	vec2 r = local - head;
	return smoothstep(accent_hue.x - 6.0, accent_hue.x + 2.0, h) * (1.0 - smoothstep(accent_hue.y - 2.0, accent_hue.y + 6.0, h))
			* smoothstep(accent_hue.z - 0.06, accent_hue.z + 0.04, s) * smoothstep(accent_hue.w - 0.06, accent_hue.w + 0.04, v)
			* (1.0 - smoothstep(accent_vmax - 0.04, accent_vmax + 0.04, v))
			* smoothstep(accent_box.x - 10.0, accent_box.x, r.x) * (1.0 - smoothstep(accent_box.z, accent_box.z + 10.0, r.x))
			* smoothstep(accent_box.y - 10.0, accent_box.y, r.y) * (1.0 - smoothstep(accent_box.w, accent_box.w + 10.0, r.y));
}

// 1 inside the frame's rectangle of the sheet (`region`, UV), 0 outside
float in_region(vec2 q) {
	return step(region.x, q.x) * step(region.y, q.y) * step(q.x, region.x + region.z) * step(q.y, region.y + region.w);
}

// the loudest colours quietened: saturation above LOUD_SAT kept at LOUD_KEEP, the hue and the value kept
vec3 quieten(vec3 c) {
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.0001);
	if (sat <= LOUD_SAT) {
		return c;
	}
	float target = LOUD_SAT + (sat - LOUD_SAT) * LOUD_KEEP;
	return mix(vec3(mx), c, target / sat);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 c = COLOR;
	if (vanish <= 0.0 && c.a > 0.0) {  // (round 19) the characters' one line and light system, graded down
		// (character.gdshaderinc; BanditView sets its saturation and value under Panoramic's)
		vec2 px = TEXTURE_PIXEL_SIZE * line_px;
		float bright = 0.0;
		vec3 sum = vec3(0.0);
		float weight = 0.0;
		for (int i = 0; i < 8; i++) {
			float t = float(i) * 0.7853982;
			vec4 n = texture(TEXTURE, UV + vec2(cos(t), sin(t)) * px);
			bright = max(bright, mix(1.0, char_lum(n.rgb), n.a));
			sum += n.rgb * n.a;
			weight += n.a;
		}
		vec2 far = px * 2.4;
		float inside = min(min(texture(TEXTURE, UV + vec2(far.x, 0.0)).a, texture(TEXTURE, UV - vec2(far.x, 0.0)).a),
				min(texture(TEXTURE, UV + vec2(0.0, far.y)).a, texture(TEXTURE, UV - vec2(0.0, far.y)).a));
		float lit = 1.0 - texture(TEXTURE, UV + normalize(light_dir) * far).a;
		vec3 drawn = c.rgb;
		float acc = accent(drawn, local_pos);
		c.rgb = char_grade(mix(quieten(c.rgb), c.rgb, acc), bright, sum / max(weight, 0.001), 1.0 - smoothstep(0.2, 0.8, inside), lit);
		// (round 23) the dark core, the accent kept
		float lum = char_lum(c.rgb);
		vec3 core = mix(lum * core_tint.rgb, c.rgb, core_sat) * core_value + core_floor * core_tint.rgb;
		vec3 hot = clamp(mix(vec3(lum), c.rgb, accent_sat) * accent_value, 0.0, 1.0);
		c.rgb = mix(core, hot, acc);
		// (round 20) the form's shade, as Panoramic's (character.gdshaderinc), and the scene's air
		vec2 d = -normalize(light_dir) * TEXTURE_PIXEL_SIZE * form_px * 0.8;
		float away = 1.0 - 0.5 * (texture(TEXTURE, UV + d * 0.5).a + texture(TEXTURE, UV + d).a);
		c.rgb = mix(char_form(c.rgb, local_pos, away, FORM, char_cloth(drawn)) * AIR, haze.rgb, haze_amount * (1.0 - acc));
		// (blind round 24, of the blow: "throws no light on either body") the blow's light on it, for the burst's time:
		// what of it is near where the ring struck is in the burst's warm light, one flat step up, its edge a hard cut
		// that closes on the contact as it dies (never a fade; a band of light along its whole near edge read as a second
		// outline). On the bandit only: nothing is added to Panoramic's light (the user's rule)
		if (blow > 0.0) {
			float far_b = length(local_pos - blow_at.xy) / blow_at.z + (noise(local_pos * 0.09 + seed) - 0.5) * 0.16;
			c.rgb = mix(c.rgb, min(c.rgb * BLOW_LIGHT, vec3(1.0)), 1.0 - clamp((far_b - blow) / max(fwidth(far_b), 0.0001) + 0.5, 0.0, 1.0));
		}
		// (round 23) the silhouette's ink, as Panoramic's: its own edge
		if (sil_in_px > 0.0) {
			vec2 sp = TEXTURE_PIXEL_SIZE * sil_in_px;
			float amin = 1.0;
			for (int i = 0; i < 8; i++) {
				float t = float(i) * 0.7853982;
				vec2 q = UV + vec2(cos(t), sin(t)) * sp;
				amin = min(amin, texture(TEXTURE, q).a * in_region(q));
			}
			c.rgb = mix(c.rgb, sil_colour.rgb, smoothstep(0.1, 0.7, 1.0 - amin));
		}
	}
	if (vanish <= 0.0 && sil_out_px > 0.0 && c.a < 1.0) {  // (round 23) and round its outside, behind it
		vec2 px = TEXTURE_PIXEL_SIZE * sil_out_px;
		float a = 0.0;
		for (int i = 0; i < 8; i++) {
			float t = float(i) * 0.7853982;
			vec2 q = UV + vec2(cos(t), sin(t)) * px;
			vec2 q2 = UV + vec2(cos(t + 0.3927), sin(t + 0.3927)) * px * 0.6;
			a = max(a, max(texture(TEXTURE, q).a * in_region(q), texture(TEXTURE, q2).a * in_region(q2)));
		}
		float o = smoothstep(0.1, 0.55, a) * vertex_colour.a;  // (a crisp edge)
		float out_a = c.a + o * (1.0 - c.a);
		c = vec4((c.rgb * c.a + sil_colour.rgb * o * (1.0 - c.a)) / max(out_a, 0.001), out_a);
	}
	if (vanish > 0.0) {
		vec2 l = (UV - region.xy) / region.zw;  // 0..1 across the frame
		vec2 q = (l - vec2(0.5)) * vec2(aspect, 1.0);  // from its middle, in frame heights
		float glaze = smoothstep(0.0, GLAZE_END, vanish);
		float tw = smoothstep(TWIRL_FROM, 0.9, vanish);
		float ring = 0.48 * min(aspect, 1.0);  // the ring's outer radius: inside the frame
		float r = length(q);
		// the twirl: the whole of him wound round his middle into a ring of chrome, turned most at its inner
		// edge (the spiral inside it), the ring spinning as it closes
		float hole = 0.26 * ring * tw;  // the ring's inner radius
		float rs = max(r - hole, 0.0) / (ring - hole) * mix(ring, 0.62, tw);  // the radius it shows (all of him at the end)
		float turn = tw * (4.5 * pow(clamp(1.0 - (r - hole) / (ring - hole), 0.0, 1.0), 1.3) + 1.2 + vanish * 1.5);
		float s = sin(turn);
		float k = cos(turn);
		vec2 dir = r > 0.0001 ? q / r : vec2(0.0);
		vec2 sl = vec2(k * dir.x - s * dir.y, s * dir.x + k * dir.y) * rs / vec2(aspect, 1.0) + vec2(0.5);
		// the liquid: the surface wobbles while the glaze runs
		float n = noise(sl * vec2(aspect, 1.0) * 9.0 + vec2(seed, seed * 0.7));
		sl += vec2(sin(sl.y * 34.0 + vanish * 14.0 + seed), cos(sl.x * 30.0 + vanish * 12.0)) * 0.007 * glaze;
		bool inside = sl.x >= 0.0 && sl.y >= 0.0 && sl.x <= 1.0 && sl.y <= 1.0;
		c = inside ? texture(TEXTURE, region.xy + sl * region.zw) * vertex_colour : vec4(0.0);
		// the chrome, from his middle out (his head last): silver-white, white streaks, grey ripples, his ink
		// gone soft grey
		float from_mid = length((sl - vec2(0.55, 0.62)) * vec2(aspect, 1.0));
		float m = smoothstep(0.0, 0.16, glaze * 1.3 - from_mid + (n - 0.5) * 0.35) ;
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		float band = sin(sl.y * 22.0 + sl.x * 8.0 + n * 6.5 + vanish * 9.0);
		vec3 chrome = vec3(0.72 + 0.18 * lum) + smoothstep(0.5, 0.95, band) * 0.34 - smoothstep(-0.4, -0.95, band) * 0.26;
		chrome -= (1.0 - smoothstep(0.04, 0.3, lum)) * 0.26;
		chrome = mix(chrome, c.rgb, 0.26);  // a trace of his colours (the teal, the red) stays in it
		c.rgb = mix(c.rgb, clamp(chrome, 0.0, 1.0), m);
		c.a *= mix(1.0, 0.88, m);
		c.a *= 1.0 - smoothstep(ring * 0.94, ring * 1.04, r) * tw;  // once twirling, nothing outside the ring
		if (hole > 0.001) {
			c.a *= smoothstep(hole * 0.7, hole, r);  // nor in its middle
		}
		c.a *= 1.0 - smoothstep(0.8, 1.0, vanish);
		c.rgb = char_grade(c.rgb, 0.0, c.rgb, 0.0, 0.0);  // (the grade, no line)
		c.rgb = mix(c.rgb, haze.rgb, haze_amount * (1.0 - m));  // (the chrome bright in the air)
	}
	c.rgb = mix(c.rgb, tint.rgb, amount);
	COLOR = c;
}
