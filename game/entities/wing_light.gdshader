shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/wing_light.gdshaderinc"

void vertex() {
	vec2 at;
	vec4 id;
	vec2 fold;
	vec3 p = wing_place(UV, floor(COLOR.r * 255.0 + 0.5), floor(COLOR.g * 255.0 + 0.5), at, id, fold);
	wing_show = vec3(wing_clear(p.xy), p.z, length(p.xy));
	VERTEX = vec3(p.xy, 0.0);
	wing_at = at;
	wing_id = id;
	wing_fold = fold;
}

void fragment() {
	vec4 light = wing_light(wing_at, wing_id, wing_show, wing_fold);
	// 색은 화면 값으로 섞었다: 곱해 둔 투명도를 풀어 선형으로 바꾼 뒤 다시 곱한다
	float a = max(max(light.a, 0.001), 0.0);
	vec3 c = light.rgb / a;
	ALBEDO = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878) * a;
	ALPHA = light.a;
	ALBEDO = TO_SCREEN(ALBEDO);
}
