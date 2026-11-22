shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The panels' small picture of the game (Ui.blurred_snapshot) made on the GPU: each of its pixels the average of
// the screen's pixels under it, by four bilinear taps `reach` screen pixels from its middle on the diagonals
// (1: the 4x4 box two 2x2 halvings gave, the same picture; 0.75: a 3x3 tent, the pause's third). Drawn once
// into a small SubViewport from the screen's own texture: nothing is read back to the CPU (on the iPhone a
// read back of the whole screen held its frame about 80 ms: the device run of 2026-11-22).

uniform float reach = 1.0;

void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * reach;
	COLOR = 0.25 * (texture(TEXTURE, UV - d) + texture(TEXTURE, UV + d)
			+ texture(TEXTURE, UV + vec2(d.x, -d.y)) + texture(TEXTURE, UV + vec2(-d.x, d.y)));
}
