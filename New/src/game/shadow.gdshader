shader_type canvas_item;
render_mode blend_mul;
// (round 24) A fighter's shadow cast on the painted ground (HeroView.lay_cast): its picture's shape alone, laid over to
// its right along the ground, flat and hard-edged as the fighters' own shade is, in the colour it is drawn with.
// (blind round 25: "the fighters read as floating on it with a weak contact shadow": it was that colour laid half
// see-through over the ground, a grey-violet veil on the grass and the track alike; it is the ground's own drawing
// now, darkened by that colour: the grass under it a deep green, the track a plum brown)

// The picture's own rectangle on its page, in UV (x, y, width, height): HeroView draws his quad past his frame while
// he is bent, and the frames beside his on the page were laid on the ground with him, stray dark dashes at his feet.
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);

varying vec4 drawn;

void vertex() {
	drawn = COLOR;
}

void fragment() {
	vec2 inside = step(frame.xy, UV) * step(UV, frame.xy + frame.zw);
	COLOR = vec4(mix(vec3(1.0), drawn.rgb, smoothstep(0.35, 0.65, texture(TEXTURE, UV).a) * inside.x * inside.y * drawn.a), 1.0);
}
