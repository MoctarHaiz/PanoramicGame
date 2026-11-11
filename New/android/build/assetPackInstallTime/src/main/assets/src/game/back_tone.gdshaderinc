// The world behind the play drawn less saturated (the owner, 2026-11-14: "the background elements, the sky, the grass,
// the floor are too saturated. Reduce them"): every shader of the scenery (the sky, the landforms, the plain, the river,
// the ground and its grass, the rock, the props, the home, the water, the leaves) ends with back_tone(); the fighters,
// the Red Bobs, the effects and the interface do not. One knob for all of them: project.godot's shader global
// back_saturation (1: their own colours; 0: grey).
global uniform float back_saturation;

vec3 back_tone(vec3 c) {
	return mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, back_saturation);
}
