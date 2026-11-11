shader_type canvas_item;
#include "res://src/game/back_tone.gdshaderinc"  // (the scenery less saturated: the owner, 2026-11-14)
// 2026-11-13: the turf along the tops (grass_cap.png: 100 px tall, the walking line 24 px down), lit as ink.gdshader's
// `turf` lit it (round 23: a sunlit top a value lighter, the band in a sage light, its underside in the cool shade,
// inked), but: the blind judge, of the turf, "a neon yellow-lime turf line that reads as a light strip, not a pool of
// firelight", "the lime turf line … read as tiles": its lit top and the lip along the walking line are an olive-gold a
// value lower, broken and uneven along the ground (never one bright stripe), and all of it takes the colour it is drawn
// with (the home's dusk and fire: TerrainView._lit); ink.gdshader mixed its lip to a fixed colour, over that light.
// 2026-11-13, later (the owner: "we notice some flows in the mapping of the assest in the world"; the blind check of the
// ledges' mats in close-up: "a smudgy, blurry, semi-transparent green. It clashes with the crisp ink style", "a blurred
// sheen over smudgy grass"): the picture is a soft painting, and its light was laid on it in bands ruled along its rows,
// a pale strip across every mat that stopped short at its bent ends. It is drawn as the rock and the fighters are now:
// flat tones cut along the painting's own shapes (its light, a little smoothed, sorted into six tones of the same moss
// in the plain's evening shade), a silhouette cut at the middle of its soft edge, crisp at any size, and an ink line
// inside it. The tones come from the picture's colours alone, not from its rows, so the bent ends (grass_ends.png, the
// same turf round a corner) go through this shader too and are the strip's colours by construction (they were baked
// apart in tools/art/grass_ends_cap.py and drawn with ink.gdshader; the baked ones had gone yellow once already).

uniform vec4 ink_colour : source_color = vec4(0.14, 0.07, 0.07, 1.0);
uniform float width = 2.0;  // texels
uniform float fringe_trim = 0.0;  // narrow pillar caps: fade the long underside into the rock
uniform float end_piece = 0.0;  // grass_ends.png's two bent pieces: each melts into the strip drawn under it
uniform float tip = 0.0;  // ... or, on a pinnacle's cap, one cell wide: the two alone, the right one over the left one at its middle

// the tones, dark to light: the hanging fringe (three), the mat's face, its upper face, the top he runs on (and its
// lit patches)
const vec3 DEEP = vec3(0.10, 0.16, 0.19);
const vec3 FRINGE_LOW = vec3(0.15, 0.25, 0.27);
const vec3 FRINGE = vec3(0.21, 0.33, 0.32);
const vec3 FACE = vec3(0.29, 0.42, 0.36);
const vec3 UPPER = vec3(0.35, 0.47, 0.37);
const vec3 TOP = vec3(0.40, 0.52, 0.38);
const vec3 TOP_LIT = vec3(0.47, 0.58, 0.40);
const float MELT_FROM = 46.0;  // px from an end piece's outer side: its own turf to there, gone at MELT_TO
const float MELT_TO = 60.0;  // (tools/art/grass_ends_cap.py: the strip under it starts 44 px in)
const float TIP_MID = 56.0;  // px from an end piece's outer side to its cell's middle
const float TIP_LEAN = 0.5;  // px the right piece's cut leans out for each px up from the walking line (TIP_LINE): a blade's edge
const float TIP_LINE = 24.0;  // px from the picture's top to the line he walks on

varying vec2 at;
varying vec4 drawn;  // the colour it is drawn with (the home's light), applied after the turf's own light

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// A hard step at `t`, one pixel wide on the screen at any size.
float cut(float t, float x) {
	return clamp((x - t) / max(fwidth(x), 0.0001) + 0.5, 0.0, 1.0);
}

void vertex() {
	at = VERTEX;
	drawn = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 tx = TEXTURE_PIXEL_SIZE;
	vec2 px = tx * width;
	float around = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	float a = cut(0.5, tex.a);
	float edge = a * (1.0 - cut(0.5, around));  // inside, next to the outside
	// the painting's light, smoothed over a texel and a half: the tones' shapes without its grain
	vec3 soft = (tex.rgb + texture(TEXTURE, UV + tx * vec2(0.75, 0.75)).rgb + texture(TEXTURE, UV + tx * vec2(-0.75, 0.75)).rgb
			+ texture(TEXTURE, UV + tx * vec2(0.75, -0.75)).rgb + texture(TEXTURE, UV + tx * vec2(-0.75, -0.75)).rgb) / 5.0;
	float lum = dot(soft, vec3(0.3, 0.59, 0.11));
	vec3 c = DEEP;
	c = mix(c, FRINGE_LOW, cut(0.235, lum));
	c = mix(c, FRINGE, cut(0.315, lum));
	c = mix(c, FACE, cut(0.43, lum));
	c = mix(c, UPPER, cut(0.54, lum));
	c = mix(c, TOP, cut(0.66, lum));
	// the top's lit tone where the painting is lightest, more of it here and less there along the ground: spots of it,
	// never one bright stripe (blind round 23: "a neon yellow-lime turf line that reads as a light strip")
	float patchy = smoothstep(0.25, 0.75, noise(at.x * 0.06 + 3.0)) * (0.55 + 0.45 * noise(at.x * 0.23));
	c = mix(c, TOP_LIT, cut(0.765 - 0.03 * patchy, lum));
	// a narrow pillar's cap ends over its rock (the long fringe hung past its sides): a ragged cut along the mat's face,
	// inked as its silhouette is (it faded away there, the one soft edge of the mat)
	// (later that day, the blind check: the cap "sits on a hard straight underside line, which makes it look like a
	// hat": the cut is a hem of tufts, some of them hanging lower, never a line)
	if (fringe_trim > 0.5) {
		// (cut in the mat's face, above its fringe's strands: lower, each strand was an inked needle)
		float tuft = at.x * 0.14 + noise(at.x * 0.09 + 4.0) * 1.5;
		float foot = 0.46 + 0.06 * noise(at.x * 0.11 + 11.0) + (0.5 - abs(fract(tuft) - 0.5) * 2.0) * (0.02 + 0.05 * hash(floor(tuft) + 2.0));
		if (tip > 0.5) {  // (on a pinnacle, higher: its cap rock's lower half and lip are seen under it: spire_art.gdshader's HEM)
			foot = 0.37 + 0.03 * noise(at.x * 0.11 + 11.0) + (0.5 - abs(fract(tuft) - 0.5) * 2.0) * (0.02 + 0.04 * hash(floor(tuft) + 2.0));
		}
		float kept = foot - UV.y;  // (how far inside the mat, in the picture's height)
		float level = max(fwidth(UV.y), 0.0001);
		float across = kept / max(fwidth(kept) / level, 1.0);  // (the same, across the cut: its teeth are steep)
		a *= cut(0.0, kept);
		edge = max(edge, a * (1.0 - clamp((across - width * tx.y) / level + 0.5, 0.0, 1.0)));
	}
	if (end_piece > 0.5) {
		float from_side = min(UV.x, 1.0 - UV.x) / tx.x;
		if (tip > 0.5) {
			// (the check of round 5: a cap's inside "mottled and soft rather than cel-cut", one blade at its top half
			// see-through: on one cell its two pieces melted into each other over its whole middle. The left one runs
			// on under the right one, which ends at the cap's middle along a leaning cut, inked over the walking line as
			// one more blade's edge is)
			float row = UV.y / tx.y;
			float kept = UV.x < 0.5 ? TIP_MID + 16.0 - from_side : TIP_MID + (row - TIP_LINE) * TIP_LEAN - from_side;
			a *= cut(0.0, kept);
			if (UV.x >= 0.5) {
				edge = max(edge, a * (1.0 - cut(width, kept)) * (1.0 - smoothstep(TIP_LINE - 8.0, TIP_LINE + 2.0, row)));
			}
		} else {
			a *= 1.0 - smoothstep(MELT_FROM, MELT_TO, from_side);
		}
	}
	c = mix(c, ink_colour.rgb, edge * 0.9);
	COLOR = vec4(c * drawn.rgb, a * drawn.a);
	COLOR.rgb = back_tone(COLOR.rgb);
}
