shader_type canvas_item;
#include "res://src/game/back_tone.gdshaderinc"  // (the scenery less saturated: the owner, 2026-11-14)
// Blind round 13 ("the rock pillars are plain smooth-gradient posts with a green cap, identical in profile, far cheaper
// than the richly drawn plain behind them"): a stack of rock standing in the river is a painted pinnacle (spires.png,
// three of them: TerrainView), drawn here: moss creeping down from under its grass mat and the mat's shade on its cap
// rock, the light falling off a little down it; its foot wet at the waterline, murky under it, then gone, foam
// lapping round it (as spire.gdshader does for the other stacks).

uniform float top = 0.0;  // level y of its top
uniform float height = 400.0;  // units: from its top to its picture's foot
uniform float mid_x = 0.0;  // level x of its cap's middle
uniform float water_y = -1.0;  // units from its top to the waterline (< 0: standing on the ground)
uniform float fade = 0.0;  // units over which its foot fades out (over a pit; 0: none)
uniform float seed = 1.0;
uniform float cap_wide = 1.0;  // how much wider its cap rock is drawn than its build draws it (TerrainView.SPIRE_TABLE)
uniform float half_w = 200.0;  // units: half its picture's cell as drawn
uniform float u_per_unit = 0.001;  // of the texture's width, for a unit across it
uniform bool painted = false;  // (world 2) its colours as painted: no turn toward world 1's sandstone and lilac

const float MOSS_HALF = 19.0;  // units each side of its cap's middle the moss reaches: under its mat, not beside it
const float CAP_DEEP = 15.0;  // units from its top its cap rock keeps the table's width; by CAP_BUILD its build's
const float CAP_BUILD = 64.0;
const float HEM = 6.5;  // units from its top the mat's hem lies on its cap rock (turf.gdshader's fringe_trim)
const float ROUND_FROM = 9.0;  // units from its cap's middle the table's upper corners start to fall away, under the mat's rounded ends
const float ROUND_FALL = 0.11;  // ... by this much of the square of the units past it (down to the hem at the table's ends)

varying vec2 at;  // where it is drawn (level units)
varying vec4 drawn;  // the colour it is drawn with (COLOR in fragment() has the texture in it)

void vertex() {
	at = VERTEX;
	drawn = COLOR;
}

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float y = at.y - top;
	// (blind round 25's kit, the check of round 5: a cap "is perched on the rock rather than growing from it": its cap
	// rock, the painted stone table at its top, was as wide as its build made it, 29 to 48 units under a mat of 37, and
	// cut away from under the mat's ends, so the mat stood on its neck; the table is the mat's width on every one, its
	// lower half and its lip drawn under the mat's hem)
	float out_x = (at.x - mid_x) * mix(1.0 / cap_wide, 1.0, smoothstep(CAP_DEEP, CAP_BUILD, y));
	vec4 t = texture(TEXTURE, vec2(UV.x + (out_x - (at.x - mid_x)) * u_per_unit, UV.y));
	vec3 c = t.rgb;
	float a = t.a * step(abs(out_x), half_w);
	float down = clamp(y / max(height, 1.0), 0.0, 1.0);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	// each its own stone: a little redder, paler or rosier than the next
	float st = hash(seed * 13.3);
	if (!painted) {
		c *= st < 0.33 ? vec3(1.04, 0.95, 0.9) : (st < 0.66 ? vec3(0.97, 0.96, 1.0) : vec3(1.02, 0.93, 0.95));
	}
	// one palette with the landforms behind it (blind round 16: "hard-faceted, saturated, chunky orange pinnacles"
	// against "soft pale pastel mesas"): its orange a step toward their rose sandstone, its darkest lines lifted
	// into the dusk's violet air
	if (!painted) {
		c = mix(c, lum * vec3(1.14, 0.9, 0.86), 0.5);  // (2026-11-13, the judge: "a saturated orange": a step further)
		// (2026-11-13, the next judge: "saturated orange, hard-inked rock … a cut-out from another palette": graded into the
		// backdrop's dusk: toward the mesas' rose, its shadows toward their violet, and its ink lines lifted to a warm
		// violet-brown, lighter than a character's)
		c = mix(c, lum * vec3(1.1, 0.9, 0.92) + vec3(0.04, 0.02, 0.05), 0.35);
		// (and "soft-airbrushed": its values gathered into a few painted planes, as the inked mesas' are)
		float q = (floor(lum * 5.0) + smoothstep(0.35, 0.65, fract(lum * 5.0))) / 5.0;
		c *= mix(1.0, q / max(lum, 0.02), 0.45);
		c = mix(c, vec3(0.5, 0.38, 0.56), (1.0 - smoothstep(0.0, 0.42, lum)) * 0.34);
		c = mix(c, vec3(0.44, 0.32, 0.4), (1.0 - smoothstep(0.06, 0.24, lum)) * 0.6);  // (the ink, lifted)
		c *= vec3(0.85, 0.83, 0.92);  // (blind round 21: "pinker and paler than the rest of the palette": a value down, toward the mesas' lilac)
		// moss: a short hem of leaves hanging from under the grass mat
		// (2026-11-13: two of the turf's own tones, turf.gdshader's FRINGE and FACE, cut flat: it was a yellow olive under a
		// mat that is a moss green in the plain's shade. Later that day, the blind check: "the two green drip tongues down
		// the pinnacle's sides are flat untextured triangles with a soft, non-inked edge": drawn as the mat's fringe is: a
		// hem of blade tips, an ink line along it, its tips a tone down)
		// (no thin tongue down its side: inked, it was a black needle; and none on the rock's shoulders beside the mat, where
		// it was a soft dark blob outside the mat's ink line)
		// (the blind check of that hem, on the second pinnacle: "a dense curtain of long dark-green vertical strands ... It
		// reads as hairy and noisy": a few broad leaves, each to a point, short under the mat)
	}
	float blade = at.x * 0.11 + noise(at.x * 0.05 + seed * 2.0) * 0.6;
	float leaf = pow(1.0 - abs(fract(blade) - 0.5) * 2.0, 1.5);
	// (its leaves hang over the table's face from under the mat's hem, the stone seen between them)
	float tongue = HEM - 1.0 + 2.0 * noise(at.x * 0.13 + seed * 7.0) + leaf * (4.0 + 5.0 * hash(floor(blade) + seed * 5.0));
	tongue = min(tongue, (MOSS_HALF - abs(at.x - mid_x)) * 4.0);
	float into = tongue - y;  // (units inside the moss, down its fall)
	float per_unit = max(length(vec2(dFdx(into), dFdy(into))) / max(length(vec2(dFdx(at.x), dFdy(at.x))), 0.0001), 1.0);
	float moss_d = into / per_unit;  // (units inside it, across its hem)
	float moss = clamp(moss_d / max(fwidth(moss_d), 0.0001) + 0.5, 0.0, 1.0);
	vec3 moss_c = mix(vec3(0.21, 0.33, 0.32), vec3(0.29, 0.42, 0.36),
			clamp((moss_d - 3.2 - 2.0 * noise(at.x * 0.4 + seed)) / max(fwidth(moss_d), 0.0001) + 0.5, 0.0, 1.0));
	moss_c = mix(vec3(0.14, 0.07, 0.07), moss_c, clamp((moss_d - 1.0) / max(fwidth(moss_d), 0.0001) + 0.5, 0.0, 1.0) * 0.9 + 0.1);
	c = mix(c, moss_c, moss);
	// the mat's shade on the cap rock, under its hem: one flat step, a cut edge (it was a soft pool in its middle)
	float shade_d = HEM + 1.4 + 1.2 * noise(at.x * 0.3 + seed * 5.0) - y;
	c *= mix(1.0, mix(0.72, 1.0, moss), clamp(shade_d / max(fwidth(shade_d), 0.0001) + 0.5, 0.0, 1.0));
	// one key (blind round 14: "one directional sunset key across the whole frame: lit and shadow sides on the
	// pinnacles"): its side toward the low sun (left) a step warmer and lighter, its side away from it in the dusk's
	// violet shade, the turn between them a painter's soft edge wandering down it
	float side = (at.x - mid_x) / (15.0 + y * 0.2) + (noise(y * 0.06 + seed * 3.0) - 0.5) * 0.5;
	c *= painted ? vec3(1.0) : mix(vec3(1.09, 1.03, 0.94), vec3(0.66, 0.62, 0.86), smoothstep(0.02, 0.5, side));
	// the light falls off down it, cooler toward its foot
	// (2026-11-13, the judge: "its foot dissolves into the fog": the foot keeps its value down to the water)
	c *= mix(1.04, 0.93, smoothstep(0.1, 1.0, down));
	c = mix(c, c * vec3(0.94, 0.92, 1.0), smoothstep(0.4, 1.0, down) * 0.25);
	// (its shoulders beside the mat, at the mat's own height, were a dark blob outside the mat's ink line on the broadest
	// one, a soft trim of them "soft un-inked smudges at both ends of the cap", a hard cut a neck under a hat: the table
	// is the mat's width now, cap_wide, and only its upper corners fall away, round under the mat's ends, inked)
	float past = max(abs(at.x - mid_x) - ROUND_FROM, 0.0);
	float under = y - min(past * past * ROUND_FALL, HEM + 1.0);  // (the table's corners only: nothing of its flanks lower down)
	float under_px = max(fwidth(under), 0.0001);
	c = mix(c, vec3(0.2, 0.11, 0.13), (1.0 - clamp((under - 1.2) / under_px + 0.5, 0.0, 1.0)) * step(0.001, past));
	a *= clamp(under / under_px + 0.5, 0.0, 1.0);
	if (fade > 0.0) {
		a *= 1.0 - smoothstep(height - fade, height, y);
	}
	if (water_y > 0.0) {
		float surface = water_y + sin(at.x * 0.045 + TIME * 1.7) * 2.2 + sin(at.x * 0.13 - TIME * 2.6) * 1.1;
		float d = y - surface;
		c *= mix(1.0, 0.66, smoothstep(-9.0, -1.0, d));  // (wet at the waterline)
		// (the water's own colours, as water_front.gdshader tints the cell it stands in: the two agree)
		vec3 murk = mix(vec3(0.1, 0.36, 0.4), vec3(0.02, 0.1, 0.24), clamp((d - 3.0) / 46.0, 0.0, 1.0));
		c = mix(c, murk, smoothstep(0.0, 5.0, d) * 0.92);
		a *= 1.0 - smoothstep(3.0, 20.0, d);
		// foam where the water breaks on it: clumps of unlike thickness, gaps between them (it was a row of dots on a
		// ruled line: blind round 14)
		float clump = smoothstep(0.3, 0.7, noise(at.x * 0.11 + seed * 9.0 + TIME * 0.35));
		float thick = 1.4 + 3.4 * noise(at.x * 0.29 + seed * 4.0 - TIME * 0.5);
		float lap = (1.0 - smoothstep(thick * 0.35, thick, abs(d - 0.4 - thick * 0.3))) * clump;
		c = mix(c, vec3(0.95, 0.99, 1.0), lap * 0.88);
	}
	COLOR = vec4(c * drawn.rgb, a * drawn.a);
	COLOR.rgb = back_tone(COLOR.rgb);
}
