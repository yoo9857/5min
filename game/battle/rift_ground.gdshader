shader_type spatial;
// 틈에서 번져 나오는 그 시대의 땅 (night_rift.gd): 눈밭 · 이끼 · 용암 바위 · 수풀 · 대리석 · 성의 포석이 전장의 흙을 덮으며 넓어진다.
// 골을 따라 먼저 스미고 뭉치마다 다르게 번진다 (tools/art/gen_rift.py grounds). grow = 지금까지 번진 몫. UV 는 가운데가 0
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/rift_land.gdshaderinc"

uniform float heat = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec4 art = land(UV);
	vec3 tone = LINEAR4(hue).rgb;
	float ahead = grow - art.a;
	float turned = settled(art.a);
	// 번지는 앞머리: 막 바뀌는 순간과 시간이 다해 갈 때만 그 시대의 빛으로 달아오른다 (늘 켜 두면 형광 테두리가 된다)
	float front = exp(-abs(ahead) * 26.0) * smoothstep(0.02, 0.10, grow) * step(length(UV), 0.49);
	front *= 0.06 + 0.8 * burst + 0.7 * heat;
	vec3 ember = tone * front;
	float shine = clamp(front * 0.7, 0.0, 1.0);
	ALPHA = clamp(max(turned, shine), 0.0, 1.0) * fade;
	ALBEDO = (art.rgb * land_light(UV, tone) * turned + ember) / max(max(turned, shine), 0.02);
	ALBEDO = TO_SCREEN(ALBEDO);
}
