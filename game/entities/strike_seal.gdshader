// 타격 축복이 땅에 새기는 황금 십자 문장 (strike_seal.gd). INSTANCE_CUSTOM = (마무리 0 · 1, 안 씀, 나이 0 ~ 1, 씨앗)
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/strike_bless.gdshaderinc"

varying flat vec4 blow;

void vertex() {
	blow = INSTANCE_CUSTOM;
	VERTEX *= blow.z < 1.0 ? 1.0 : 0.0;
}

void fragment() {
	vec4 light = bless_seal(UV * 2.0 - 1.0, blow.z, blow.w, blow.x) * gain;
	ALBEDO = pow(light.rgb, vec3(1.6)) * 1.15;
	ALPHA = light.a;
	ALBEDO = TO_SCREEN(ALBEDO);
}
