shader_type canvas_item;
// World 2's moon (moon.png: a full moon painted) drawn at a phase (the owner, 2026-11-14: "something special that will be
// connected to the user": it is tonight's moon, SavannaView.moon_phase()): `phase` 0 new, 0.25 first quarter, 0.5 full,
// 0.75 last quarter. Lit from the right while it waxes and from the left as it wanes (as seen from the north); the part
// in the earth's shadow is not black but `earthshine` of itself, a faint ashen disc. The terminator a soft line.

uniform float phase : hint_range(0.0, 1.0) = 0.5;
uniform float earthshine = 0.08;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = UV * 2.0 - 1.0;
	float w = sqrt(max(1.0 - p.y * p.y, 0.0));
	float k = cos(6.2831853 * phase);
	float x = phase < 0.5 ? p.x : -p.x;  // the lit side: the right as it waxes, the left as it wanes
	float lit = smoothstep(k * w - 0.04, k * w + 0.04, x);
	c.rgb *= mix(earthshine * 3.0, 1.0, lit);
	c.a *= mix(earthshine, 1.0, lit);  // (the dark part a faint ghost of the disc over the sky, never a black hole in it)
	COLOR = c * COLOR;
}
