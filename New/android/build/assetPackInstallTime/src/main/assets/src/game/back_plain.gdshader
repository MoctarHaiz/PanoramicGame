shader_type canvas_item;
// A picture of the scenery drawn as it is, through back_tone() (back_tone.gdshaderinc): the sky and the clouds, the
// dust and the clouds' shadows over the plain, which have no shader of their own.
#include "res://src/game/back_tone.gdshaderinc"

void fragment() {
	COLOR.rgb = back_tone(COLOR.rgb);
}
