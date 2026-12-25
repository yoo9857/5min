// 3D 셰이더의 색 공간 맞추기. Mobile · Forward+ 렌더러는 그림과 색 유니폼(source_color)을 선형으로 바꿔 주고 화면에 낼 때 되돌리지만,
// 호환 렌더러(OpenGL — Vulkan 이 없는 옛 폰 · 옛 PC)는 둘 다 하지 않는다 (Godot 4.7, 2026-12-22 확인: ALBEDO 0.2 가 0.032 로 보임).
// 그림을 그대로 붙이는 셰이더는 티가 안 나지만, 색을 곱하고 섞는 셰이더는 밝고 진하게 틀어진다.
// 그래서 읽은 색은 LINEAR4 로, 마지막 ALBEDO · EMISSION 은 TO_SCREEN 으로 감싼다. 요즘 기기에서는 아무 일도 하지 않는다 (린트 compat-color)
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 screen_color_in(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec4 screen_color_in(vec4 c) {
	return vec4(screen_color_in(c.rgb), c.a);
}

vec3 screen_color_out(vec3 c) {
	return max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0));
}
#define LINEAR4(c) screen_color_in(c)
#define TO_SCREEN(c) screen_color_out(c)
#else
#define LINEAR4(c) (c)
#define TO_SCREEN(c) (c)
#endif
