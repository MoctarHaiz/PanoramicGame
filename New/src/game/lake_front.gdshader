shader_type canvas_item;
// (world 2) The Moon Lake over what swims in it (LakeView.front): the water's cold tint, deeper toward the bed, and its
// surface seen from the side, a crisp inked line with a silver edge, rocking in small waves.

uniform vec2 rect_size;  // units
uniform float x_offset;  // level x of the rect's left
uniform float top_pad;  // units the rect starts above the surface
uniform float time;
uniform vec4 tint : source_color = vec4(0.05, 0.13, 0.22, 1.0);
uniform float tint_top = 0.14;  // (the blind judge, 2026-11-14: "the hero is dark against dark navy water": lighter over him)
uniform float tint_bed = 0.42;
uniform vec4 silver : source_color = vec4(0.8, 0.9, 0.98, 1.0);
uniform vec4 ink : source_color = vec4(0.04, 0.07, 0.11, 1.0);
uniform bool line_on = true;  // its surface drawn (not over an island's rock: its tint only)
uniform float soft_top = 0.0;  // units its tint takes to come in from its top (with line_on: from the lake's light tint)

void fragment() {
	vec2 u = UV * rect_size;
	float lx = x_offset + u.x;
	float wave = sin(lx * 0.043 + time * 2.1) * 1.5 + sin(lx * 0.107 - time * 3.3) * 0.6;
	float d = u.y - top_pad - wave;  // units under the surface
	float px = fwidth(d);
	if (d < -1.6 - px) {
		COLOR = vec4(0.0);
	} else {
		float a = mix(tint_top, tint_bed, smoothstep(0.0, rect_size.y - top_pad, d));
		if (line_on && soft_top > 0.0) {  // (over an island's rock: the lake's light tint at first, its own deeper down)
			a = mix(0.14, a, smoothstep(0.0, soft_top, d));
		}
		vec4 col = vec4(tint.rgb, a);
		if (line_on) {
			// a lighter band just under the surface (the moon through it)
			col = mix(col, vec4(silver.rgb, 0.16), 1.0 - smoothstep(2.0, 16.0, d));
			// the surface: a silver line over an ink one
			float line = smoothstep(-1.6 - px, -1.6, d) * (1.0 - smoothstep(2.4, 2.4 + px, d));
			col = mix(col, vec4(silver.rgb, 0.92), line);
			float edge = smoothstep(-1.6 - px, -1.6, d) * (1.0 - smoothstep(-0.2, -0.2 + px, d));
			col = mix(col, vec4(ink.rgb, 0.85), edge);
		} else {
			col.a *= smoothstep(0.0, soft_top, u.y - top_pad);
		}
		COLOR = col;
	}
}
