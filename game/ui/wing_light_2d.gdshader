shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/wing_light.gdshaderinc"

// 로비에는 화면 빛 번짐이 없어 그만큼 빛을 더한다
const float GLOW = 1.4;

void vertex() {
	vec2 at;
	vec4 id;
	vec2 fold;
	vec3 p = wing_place(UV, floor(COLOR.r * 255.0 + 0.5), floor(COLOR.g * 255.0 + 0.5), at, id, fold);
	wing_at = at;
	wing_id = id;
	wing_fold = fold;
	wing_show = vec3(wing_clear(p.xy), p.z, length(p.xy));
	VERTEX = vec2(p.x, -p.y);
}

void fragment() {
	COLOR = wing_light(wing_at, wing_id, wing_show, wing_fold);
	COLOR.rgb *= GLOW;
}
