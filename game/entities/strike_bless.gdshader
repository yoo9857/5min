// 전투의 타격 축복 (strike_bless.gd). COLOR.a = 크기의 절반, COLOR.r = 판의 위쪽 끝 ÷ 4, INSTANCE_CUSTOM = (화면으로 튀는 쪽 x, 마무리 0 · 1, 나이 0 ~ 1, 씨앗)
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/strike_bless.gdshaderinc"

varying flat vec4 blow;
varying flat float peak;
varying vec2 spot;

void vertex() {
	blow = INSTANCE_CUSTOM;
	peak = COLOR.r * 4.0;
	spot = vec2(VERTEX.x * 2.0, mix(-1.0, peak, VERTEX.y + 0.5));
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec2 corner = (spot - vec2(0.0, BLESS_SEAT)) * (blow.z < 1.0 ? COLOR.a * 2.0 : 0.0);
	POSITION = PROJECTION_MATRIX * vec4(center - normalize(center) * 2.2 + vec3(corner, 0.0), 1.0);
}

void fragment() {
	vec4 light = bless_strike(spot, peak, blow.z, blow.x, blow.w, grade, blow.y) * gain;
	ALBEDO = pow(light.rgb, vec3(1.7)) * 1.12; // 밝은 풀밭 위에서도 하얗게 타지 않고 금빛으로 남는 세기
	ALPHA = light.a;
	ALBEDO = TO_SCREEN(ALBEDO);
}
