// 달린 자리에 남는 불길 한 송이 (aura_trail.gd). INSTANCE_CUSTOM.x = 나이 0 ~ 1, y = 저마다의 씨앗, z = 크기
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/aura_light.gdshaderinc"

varying flat vec2 mark;

void vertex() {
	mark = INSTANCE_CUSTOM.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= mark.x < 1.0 ? INSTANCE_CUSTOM.z : 0.0;
}

float clock_of(float age) {
	return age * 0.9 + mark.y * 9.0;
}

void fragment() {
	float age = mark.x;
	vec2 p = vec2(UV.x - 0.5, 0.86 - UV.y);
	float t = clock_of(age);
	// 바닥은 둥근 자리에서 타오른다 (앞쪽 테두리가 아래로 불룩하다)
	float round_x = clamp(p.x / 0.30, -1.0, 1.0);
	float dome = sqrt(max(0.0, 1.0 - round_x * round_x));
	float y = p.y + 0.075 * dome;
	float bend = p.x + 0.05 * sin(y * 13.0 - t * 9.0 + mark.y * 20.0) * smoothstep(0.0, 0.3, y);
	float torn = aura_mist(vec2(bend * 11.0 + mark.y * 40.0, y * 5.0 - t * 5.0)) * 0.6 + aura_mist(vec2(bend * 25.0 - mark.y * 17.0, y * 11.0 - t * 8.5)) * 0.4;
	float tall = 0.10 + 0.40 * dome * smoothstep(0.0, 0.10, age);
	// 스러질 때는 줄어들지 않고 위에서부터 찢겨 사라진다
	float f = torn * 1.05 + 0.62 * (1.0 - y / tall) - 0.40 - 0.75 * age * age;
	float fire = smoothstep(0.10, 0.42, f) * dome * smoothstep(0.0, 0.055, y);
	float heat = clamp(f * 1.05 - 0.45 * age, 0.0, 0.95);
	vec2 g = p / vec2(0.40, 0.115);
	float seat = exp(-dot(g, g) * 1.4) * smoothstep(0.0, 0.08, age) * (1.0 - age);
	// 밝은 낮의 땅에서도 불로 보이게: 더하기만 하지 않고 제 색으로 덮으며, 그 밑은 그을린다
	vec3 sum = pow(aura_heat(heat), vec3(1.5)) * fire * 1.25 + pow(aura_heat(0.30), vec3(1.4)) * seat * 0.55;
	ALBEDO = sum * gain * 1.5;
	ALPHA = max(fire * 0.88, seat * 0.42);
	ALBEDO = TO_SCREEN(ALBEDO);
}
