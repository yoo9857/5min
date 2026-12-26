shader_type canvas_item;
render_mode unshaded;

#include "res://game/app/pages/summon_sample.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 around = card_steps(UV, TEXTURE_PIXEL_SIZE);
	vec4 art = textureLod(TEXTURE, UV, 0.0);
	if (dot(around, around) > 0.0) {
		art = card_mix(textureLod(TEXTURE, UV + around.xy, 0.0), textureLod(TEXTURE, UV - around.xy, 0.0),
				textureLod(TEXTURE, UV + around.zw, 0.0), textureLod(TEXTURE, UV - around.zw, 0.0));
	}
	COLOR = art * tint;
}
