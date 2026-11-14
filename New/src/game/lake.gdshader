shader_type canvas_item;
// (world 2) The inside of the Moon Lake behind what swims in it (LakeView): its painting (assets/art/world2/lake_deep.png)
// from the surface to the bed, repeated left to right mirrored (no seam), its caustic light under the surface swaying.

uniform sampler2D deep_tex : source_color, filter_linear_mipmap;
uniform vec2 rect_size;  // units
uniform float x_offset;  // level x of the rect's left
uniform float top_pad;  // units the rect starts above the surface
uniform float tile_w;  // units one repeat of the painting spans
uniform float time;

void fragment() {
	vec2 u = UV * rect_size;
	float lx = x_offset + u.x;
	float depth = max(u.y - top_pad, 0.0);
	float span = lx / tile_w;
	float k = 1.0 - smoothstep(0.0, 0.24, depth / (rect_size.y - top_pad));
	span += k * 0.006 * sin(time * 1.4 + depth * 0.09 + lx * 0.012);  // the caustic light sways
	float f = mod(span, 2.0);
	float x = f < 1.0 ? f : 2.0 - f;  // mirrored: the painting's two ends meet themselves
	float dx = dFdx(span);
	vec2 uv = vec2(x, depth / (rect_size.y - top_pad));
	vec4 c = textureGrad(deep_tex, uv, vec2(abs(dx), 0.0), vec2(0.0, dFdy(uv.y)));
	COLOR = vec4(c.rgb, 1.0);
}
