shader_type canvas_item;
#include "res://game/entities/frost_palette.gdshaderinc"

void fragment() {
	vec4 texel = texture(TEXTURE,UV);
	vec3 linear = pow(texel.rgb,vec3(2.2));
	COLOR = vec4(pow(frost_paint(linear),vec3(1.0/2.2)),texel.a);
}
