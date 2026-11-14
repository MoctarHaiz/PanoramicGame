shader_type canvas_item;
// (world 2) The Great Ghost (GhostView): its shroud's torn ribbons ripple in the wind of its glide (more toward their
// trailing ends, the left and the bottom); a flash of his light on it (flash), and its fade (opacity).

uniform float time;
uniform float ripple = 1.0;  // 0..1
uniform float flash = 0.0;  // 0..1: his light on it
uniform vec4 flash_color : source_color = vec4(1.0, 0.88, 0.66, 1.0);  // his light: warm
uniform float opacity = 1.0;
uniform float hold_x = 0.72;  // u from which it holds still (its hood, its mask)

void fragment() {
	vec2 uv = UV;
	float free = smoothstep(hold_x, 0.0, uv.x) * 0.8 + smoothstep(0.55, 1.0, uv.y) * 0.4;
	uv.y += sin(uv.x * 14.0 - time * 3.2) * 0.008 * free * ripple;
	uv.x += sin(uv.y * 11.0 - time * 2.6) * 0.006 * free * ripple;
	vec4 c = texture(TEXTURE, uv);
	c.rgb = mix(c.rgb, flash_color.rgb, flash * 0.6);
	COLOR = vec4(c.rgb, c.a * opacity);
}
