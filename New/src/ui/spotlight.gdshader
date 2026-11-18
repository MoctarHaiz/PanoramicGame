shader_type canvas_item;
// A lesson's shade (Tutorial): the vignette's alpha, and when `floor_dim` is over 0 a shade over the whole
// screen at least that deep, with soft lit ellipses on him (hole_a) and on what the lesson is about (hole_b),
// so the two read as the ones that matter. Holes: centre and radii in the rect's pixels (radii 0: none).

uniform vec2 rect = vec2(1.0);
uniform float floor_dim = 0.0;
uniform vec4 hole_a = vec4(0.0);
uniform vec4 hole_b = vec4(0.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;  // the modulate
}

float lit(vec2 p, vec4 h) {
	return h.z > 0.0 ? smoothstep(0.7, 1.15, length((p - h.xy) / h.zw)) : 1.0;
}

void fragment() {
	float a = texture(TEXTURE, UV).a;
	if (floor_dim > 0.0) {
		vec2 p = UV * rect;
		a = max(a, floor_dim) * min(lit(p, hole_a), lit(p, hole_b));
	}
	COLOR = vec4(tint.rgb, tint.a * a);
}
