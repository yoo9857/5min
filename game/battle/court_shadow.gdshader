shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// COLOR.r = 1 이면 발치 그늘: 물건 그림의 아랫도리를 제자리의 땅에 그대로 눕혀 흐린 것. 다리 사이 · 받침 밑이 어두워져 땅에 붙어 보인다
// 큰 물건이 풀밭에 눕히는 그림자: 물건 그림의 윤곽을 땅에 비스듬히 펴서, 뿌리는 또렷하고 끝으로 갈수록 흐려진다 (court_dress.gd)
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 shade : source_color = vec4(0.05, 0.10, 0.16, 1.0);
uniform float power = 0.5;

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	at.xyz *= 1.0 - 0.22 / max(1.0, -at.z);
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	// UV2.y = 0 뿌리 → 1 꼭대기의 그림자
	float a = LINEAR4(textureLod(atlas, UV, mix(2.0, 4.6, UV2.y))).a;
	float dark = smoothstep(0.12, 0.92, a) * mix(1.0, 0.42, UV2.y);
	if (COLOR.r > 0.5) {
		vec2 step_at = 14.0 / vec2(textureSize(atlas, 0));
		float near = LINEAR4(textureLod(atlas, UV - vec2(0.0, step_at.y), 2.4)).a;
		float wide = 0.25 * (LINEAR4(textureLod(atlas, UV + step_at * vec2(1.3, -2.2), 3.6)).a + LINEAR4(textureLod(atlas, UV + step_at * vec2(-1.3, -2.2), 3.6)).a
				+ LINEAR4(textureLod(atlas, UV + step_at * vec2(2.4, -0.6), 3.6)).a + LINEAR4(textureLod(atlas, UV + step_at * vec2(-2.4, -0.6), 3.6)).a);
		dark = max(0.95 * smoothstep(0.05, 0.85, near), 1.05 * smoothstep(0.02, 0.95, wide)) * (1.0 - smoothstep(0.34, 0.58, UV2.y));
	}
	ALBEDO = LINEAR4(shade).rgb;
	ALPHA = min(dark * power * (COLOR.r > 0.5 ? 1.25 : 1.0), 0.94);
	ALBEDO = TO_SCREEN(ALBEDO);
}
