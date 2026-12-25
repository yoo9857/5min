// 오로라의 불빛을 받은 마물 (AuraLight 가 닿는 거리 안의 마물에만 덧씌운다): 제 색을 데우고, 불 쪽 테두리가 빛난다
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/hero_lamp.gdshaderinc"

uniform sampler2D pose : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec4 torch_lit;
varying float facing;

void vertex() {
	torch_lit = lamp_at(MODEL_MATRIX[3].xyz, VIEW_MATRIX);
	MODELVIEW_MATRIX = mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), VIEW_MATRIX * MODEL_MATRIX[3]);
	facing = clamp(VERTEX.x * torch_lit.a * 1.5, -1.0, 1.0);
	VERTEX.z += 0.03;
}

void fragment() {
	vec4 src = LINEAR4(texture(pose, UV));
	float span = max(1.0, min(VIEWPORT_SIZE.x, VIEWPORT_SIZE.y) / 720.0) * 3.5;
	float open = 1.0 - LINEAR4(texture(pose, UV + dFdx(UV) * torch_lit.a * span + dFdy(UV) * span * 0.45)).a;
	float rim = smoothstep(0.25, 0.9, open);
	float lit = 0.10 + 0.46 * smoothstep(-0.35, 0.95, facing);
	ALBEDO = (src.rgb * lit + (0.10 + src.rgb * 0.8) * rim * 1.35) * torch_lit.rgb * COLOR.a;
	ALPHA = smoothstep(0.40, 0.60, src.a);
	ALBEDO = TO_SCREEN(ALBEDO);
}
