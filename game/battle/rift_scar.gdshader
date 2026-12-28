shader_type spatial;
// 틈 아래의 땅 (night_rift.gd): 가운데부터 터져 나온 손그림(rift_scar.png)의 어두운 골마다 그 시대의 빛이 구멍에서 흘러나와 옆의 바위를 물들이고, 남은 시간만큼 시계 방향으로 꺼져 간다. UV 는 가운데가 0 (±0.5 = 판의 끝).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/rift_hole.gdshaderinc"
#include "res://game/battle/rift_land.gdshaderinc"

uniform sampler2D scar : source_color, filter_linear_mipmap, repeat_disable;
// 값이 든 그림: R = 골까지의 거리, G = 구멍에서 골을 따라 온 거리, B = 골의 깊이 (tools/art/gen_rift.py veins)
uniform sampler2D veins : filter_linear_mipmap, repeat_disable;
uniform float crack = 0.0;
uniform float left = 1.0;
uniform float heat = 0.0;
uniform float wave = 0.0;
uniform float glow = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
// 이 판의 폭 / 번지는 땅의 폭
uniform float share = 0.65;

vec2 spun(vec2 q, float angle) {
	return mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * q;
}

// 그 겹의 바위: rgb = 벽의 색, a = 그 아래로 더 뚫린 몫. 금은 새어 나오는 빛이 된다
vec4 ledge(vec2 at, float dim, vec3 tone) {
	vec4 art = LINEAR4(textureLod(scar, at + 0.5, 0.6));
	float line = exp(-textureLod(veins, at + 0.5, 0.6).r * 14.0);
	float down = (1.0 - smoothstep(0.004, 0.030, dot(art.rgb, vec3(0.33)))) * smoothstep(0.21, 0.17, length(at));
	return vec4(art.rgb * dim * (0.70 + tone * (1.3 + 3.0 * line)) + tone * line * 0.30, down);
}

// 구멍 속: 같은 바위벽이 두 겹 더 깊이 이어지고, 바닥에서 그 시대의 빛이 올라온다
vec3 abyss(vec2 uv, vec3 tone, float surge) {
	vec4 upper = ledge(spun(uv + vec2(0.0, 0.012), 0.62) * 1.75, 1.10, tone);
	vec4 lower = ledge(spun(uv + vec2(0.0, 0.021), -0.95) * 3.10, 0.70, tone);
	float far = length(uv + vec2(0.0, 0.026)) * 10.0;
	// 바닥: 가운데만 뜨겁고 벽으로 갈수록 어둠에 잠긴다. 빛이 숨 쉬듯 일렁인다
	float churn = tear(atan(uv.y, uv.x) * 1.4 + TIME * 0.35, 3.0, 7.0) * 0.5 + tear(far * 2.0 - TIME * 0.6, 3.0, 3.0) * 0.5;
	float core = exp(-far * far * 7.0) * (1.05 + 0.12 * sin(TIME * 2.3) + 0.8 * churn + 0.9 * surge);
	vec3 bottom = tone * core + vec3(0.45) * pow(core, 3.0) * 0.6 + tone * 0.02;
	return mix(upper.rgb, mix(lower.rgb, bottom, lower.a), upper.a) * (1.0 + 1.5 * surge);
}

void fragment() {
	vec2 p = UV * 2.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	vec3 tone = LINEAR4(hue).rgb;
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	vec4 art = LINEAR4(texture(scar, UV + 0.5));
	// 터져 나가는 앞머리: 갈래마다 빠르기가 다르다
	float front = crack * 1.25 - 0.16 * tear(turn * 2.0, 11.0, seed);
	float shown = smoothstep(front, front - 0.10, r) * art.a;
	float pit = (1.0 - smoothstep(0.004, 0.030, dot(art.rgb, vec3(0.33)))) * smoothstep(0.42, 0.30, r) * art.a;
	// 남은 시간: 위에서 시작해 시계 방향으로 꺼진다. 꺼지는 자리에는 달아오른 심지
	float lit = mix(0.07, 1.0, smoothstep(-0.006, 0.006, turn - (1.0 - left))) * step(0.001, left);
	float fuse = exp(-abs(turn - (1.0 - left)) * 46.0) * step(0.001, left) * step(left, 0.999);
	vec3 urgent = mix(tone, vec3(1.0, 0.16, 0.06), heat * (0.55 + 0.3 * sin(TIME * 13.0)));
	// 골 속의 빛: 구멍에서 흘러나와 골을 따라 번지며, 멀수록 가늘게 식는다. 뜨거운 물결만 하얗다
	vec4 vein = texture(veins, UV + 0.5);
	float gap = vein.r * 48.0;
	float flow = tear(vein.g * 5.0 - TIME * 0.75, 4.0, seed) + 0.5;
	flow = 0.65 * flow + 0.35 * (tear(vein.g * 9.0 - TIME * 1.3, 5.0, seed + 40.0) + 0.5);
	float reached = smoothstep(front, front - 0.16, r);
	float temp = exp(-vein.g * 2.7) * (0.35 + 1.15 * flow * flow) * lit + 0.8 * fuse * lit + 0.55 * burst * exp(-vein.g * 1.4);
	temp *= reached;
	float px = fwidth(UV.x) * 768.0;
	float wide = (0.35 + 3.0 * vein.b * vein.b) * (0.45 + 0.7 * temp) + 0.25 * px;
	float melt = smoothstep(wide + 0.8 * px, max(0.0, wide - 0.9 * px), gap) * reached * smoothstep(0.02, 0.20, temp);
	vec3 light = (urgent * (0.35 + 1.9 * temp) + vec3(0.75) * smoothstep(0.75, 1.5, temp)) * melt;
	light += urgent * exp(-gap / 7.0) * temp * 0.16;
	float bounce = exp(-gap / (6.0 + 12.0 * vein.b)) * temp;
	// 구멍에서 새어 나와 카메라 쪽 땅을 적시는 빛, 닫힐 때 번지는 충격파
	float spill = exp(-length(vec2(p.x * 1.3, p.y - 0.22)) * 4.0) * (0.036 + 0.010 * sin(TIME * 2.1) + burst * 0.34) * step(0.001, crack);
	float ragged = tear(turn * 2.0, 23.0, seed + 3.0) * 0.05;
	float shock = wave * (exp(-abs(r - (1.0 - wave) * 0.95 - ragged) * 20.0) + 0.35 * exp(-abs(r - (1.0 - wave) * 0.80) * 7.0));
	light = light * glow + tone * spill * glow + (tone + 0.12) * shock * 1.1;
	// 들린 판에도 그 시대의 땅이 덮인다: 판의 명암은 남기고 겉만 바뀐다
	vec4 era = land(UV * share);
	float slab = clamp(dot(art.rgb, vec3(0.33)) * 9.0, 0.25, 1.5);
	vec3 ground = mix(art.rgb * (0.95 + tone * spill * 5.0), era.rgb * land_light(UV * share, tone) * slab, settled(era.a) * 0.80);
	// 골의 빛이 옆의 바위와 벽을 물들인다
	ground += (ground * 5.0 + 0.012) * urgent * bounce * glow;
	if (pit > 0.004) {
		ground = mix(ground, abyss(UV, tone * glow, burst * glow), pit);
	}
	float solid = shown * fade;
	float shine = clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0) * smoothstep(1.0, 0.92, r);
	ALPHA = clamp(solid + shine * (1.0 - solid), 0.0, 1.0);
	ALBEDO = (ground * solid + light) / max(ALPHA, 0.02);
	ALBEDO = TO_SCREEN(ALBEDO);
}
