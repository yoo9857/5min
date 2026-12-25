shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D frame : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 center; // 그림판 가운데 (몸 기준점에서의 거리)
uniform float strength;
uniform vec4 edge_color : source_color = vec4(0.68,0.986,1.0,1.0);

// Leave room for the rim even on the tightly cropped head sprites.
void vertex() {
	VERTEX.xy += (VERTEX.xy - center) * 0.16;
	UV += (UV - cell.xy - cell.zw * 0.5) * 0.16;
}

float opacity(vec2 p) {
	vec2 inset = min(p - cell.xy, cell.xy + cell.zw - p);
	return LINEAR4(texture(frame, p)).a * step(0.0, min(inset.x, inset.y));
}

void fragment() {
	// A wide viewport can contain several heroes side by side.
	float span = max(1.0, min(VIEWPORT_SIZE.x, VIEWPORT_SIZE.y) / 360.0);
	vec2 x = dFdx(UV) * span;
	vec2 y = dFdy(UV) * span;
	float edge = max(max(opacity(UV + x), opacity(UV - x)), max(opacity(UV + y), opacity(UV - y)));
	// 전투 중 몸보다 먼저 그리는 윤곽만 가림을 통과한다. 실제 캐릭터의 깊이 순서는 유지한다.
	vec2 inset = min(UV - cell.xy, cell.xy + cell.zw - UV);
	vec4 body = LINEAR4(texture(frame, UV));
	float inside = smoothstep(.15, .90, body.a * step(0.,min(inset.x,inset.y)));
	ALBEDO = mix(LINEAR4(edge_color).rgb, body.rgb * 1.10 + LINEAR4(edge_color).rgb * .055, inside);
	ALPHA = max(smoothstep(.12, .87, edge),inside) * strength * (1.0 - .32 * inside);
	ALBEDO = TO_SCREEN(ALBEDO);
}
