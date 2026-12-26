shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://game/entities/wing_kiss.gdshaderinc"

void vertex() {
	kiss_at = VERTEX;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float bright = dot(ink.rgb, vec3(0.30, 0.59, 0.11));
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		vec4 spots = kiss_spots(i, UV);
		sum += kiss_light(i, ink, spots, texture(TEXTURE, spots.xy).a, texture(TEXTURE, spots.zw).a);
	}
	COLOR = vec4(sum * mix(0.16, 1.0, smoothstep(0.10, 0.42, bright)), 1.0); // 어두운 외곽선에 빛을 얹으면 탁한 띠가 된다
}
