shader_type spatial;
// 시공의 틈 너머 (night_rift.gd): 하늘이 깨진 구멍으로 다른 시대(rift_worlds.png 의 한 칸)가 보이고, 문지기의 그림자가 길을 걸어 나온다.
// 깨지기 전의 금은 rift_crack.gdshader 가 그린다. spread = 열린 시간의 몫: 가운데가 먼저 뚫리고 위아래로 찢어진다. rush = 풍경이 앞으로 당겨진 몫, walk = 문지기가 걸어온 몫(0 = 없음, 1 = 문턱). 카메라를 보는 세로 판이고 바닥에 발을 둔다.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/rift_hole.gdshaderinc"
#include "res://game/battle/rift_walker.gdshaderinc"

uniform sampler2D worlds : source_color, filter_linear_mipmap, repeat_disable;
uniform float view = 0.0;
uniform float views = 6.0;
uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float spread = 0.0;
uniform float heat = 0.0;
uniform float burst = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float rush = 0.0;
// 닫힐 때 조각이 빨려 드는 한 점의 빛 (0 ~ 1.6)
uniform float ball = 0.0;
// 판의 크기 · 가운데 높이(칸)
uniform vec2 pane = vec2(6.1, 7.2);
uniform float middle = 3.384;
// 카메라 쪽으로 당기는 거리: 소품 · 용사 · 몬스터와 같아야 밑동 자리대로 가려진다 (prop_billboard.gdshaderinc)
uniform float pull = 0.0;
varying vec2 look;

void vertex() {
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	base.xyz -= normalize(base.xyz) * pull;
	look = clamp((INV_VIEW_MATRIX[3].xz - MODEL_MATRIX[3].xz) * 0.03, vec2(-0.6), vec2(0.6));
	POSITION = PROJECTION_MATRIX * (base + vec4(VERTEX.xy, 0.0, 0.0));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float jag = (tear(p.y, 7.0, seed) * 0.17 + tear(p.y, 19.0, seed + 5.0) * 0.075) * (0.45 + 0.55 * spread);
	float open = torn(spread, p.y, 0.0);
	float half_w = hole_width(p.y) * open + jag * step(abs(p.y), HOLE.y) * min(1.0, open * 3.0) - 0.3 * step(open, 0.001);
	float d = abs(p.x + tear(p.y, 4.0, seed + 11.0) * 0.05) - half_w;
	float end = smoothstep(HOLE.y, HOLE.y - 0.10, abs(p.y));
	float inside = smoothstep(0.014, -0.008, d) * end;
	vec3 glow = LINEAR4(hue).rgb;
	// 너머의 풍경: 먼 것(소실점 둘레)은 카메라를 따라오고 가까운 것은 거꾸로 밀려, 창 너머에 진짜 거리가 있는 것처럼 보인다
	const vec2 FOCUS = vec2(0.5, 0.60);
	vec2 at = vec2(0.5 + p.x * 0.60, 0.5 - p.y * 0.47);
	float far = 1.0 - smoothstep(0.02, 0.52, length((at - FOCUS) * vec2(1.35, 1.0)));
	at += look * vec2(-0.42, 0.10) * mix(-0.45, 1.0, far);
	at = FOCUS + (at - FOCUS) * (1.0 - 0.42 * rush);
	at += (0.003 + 0.004 * heat) * vec2(sin(TIME * 1.1 + p.y * 9.0), cos(TIME * 0.9 + p.x * 11.0));
	at = clamp(at, vec2(0.02), vec2(0.98));
	vec3 scene = LINEAR4(textureLod(worlds, vec2((view + at.x) / views, at.y), 0.4)).rgb;
	float depth = clamp(-d / max(0.03, half_w), 0.0, 1.0);
	// 소실점에서 새어 나오는 빛줄기와 숨 쉬는 빛
	vec2 ray = (at - FOCUS) * vec2(1.2, 1.0);
	float turn = atan(ray.x, -ray.y);
	float beam = pow(0.5 + 0.5 * sin(turn * 9.0 + TIME * 0.35 + 1.6 * sin(turn * 4.0 - TIME * 0.27)), 3.0);
	float halo = exp(-length(ray) * 3.4);
	scene *= 0.55 + 0.70 * smoothstep(0.0, 0.45, depth);
	scene += glow * (beam * halo * 0.20 + halo * (0.03 + 0.03 * sin(TIME * 1.7)) + 0.24 * pow(1.0 - depth, 5.0));
	if (walk > 0.001) {
		vec4 body = walker_at(vec2(p.x * pane.x * 0.5, p.y * pane.y * 0.5 + middle), glow);
		scene = mix(scene, body.rgb, body.a);
	}
	// 막 찢긴 가장자리만 하얗게 달아오른다: 가운데는 처음부터 너머가 보인다
	scene += (glow * 1.2 + 0.4) * burst * pow(1.0 - depth, 2.5) * 0.9 + glow * burst * 0.12;
	float beat = 1.0 + heat * 0.6 * sin(TIME * 13.0);
	float gone = smoothstep(0.0, 0.06, open);
	// 가장자리의 빛은 고른 선이 아니라 끊기고 흐른다. 열리는 순간 · 시간이 다해 갈 때만 온통 달아오른다
	float along = p.y * 1.7 - TIME * 0.16 * sign(p.x);
	float flow = smoothstep(-0.30, 0.42, tear(along, 4.0, seed + 31.0) + 0.6 * tear(along, 11.0, seed + 37.0));
	flow = mix(0.12 + 0.75 * flow, 1.0, clamp(burst * 0.8 + heat * 0.6, 0.0, 1.0));
	float core = exp(-abs(d) * mix(150.0, 80.0, flow)) * end * gone * flow;
	float bloom = exp(-abs(d) * 17.0) * end * gone * flow * 0.8;
	float air = exp(-max(d, 0.0) * 5.5) * end * (0.07 + 0.16 * spread + 0.7 * burst) * (1.0 - inside) * gone;
	vec3 rim = glow * (bloom * 1.25 * beat + air * 1.2) + (vec3(0.75) + glow * 0.5) * core * 1.25;
	ALBEDO = mix(rim, scene + rim * 0.40, inside);
	float cover = clamp(max(inside, core + bloom * 0.55 + air), 0.0, 1.0);
	if (ball > 0.001) {
		vec2 to = (p - vec2(0.0, HEART)) * vec2(0.85, 1.0);
		float rays = 0.55 + 0.45 * sin(atan(to.y, to.x) * 7.0 + TIME * 9.0) * sin(atan(to.y, to.x) * 4.0 - TIME * 5.0);
		float sun = exp(-dot(to, to) / (0.004 + 0.030 * ball * ball)) * 1.6 + exp(-length(to) * mix(16.0, 5.0, min(ball, 1.0))) * rays * ball;
		sun = clamp(sun, 0.0, 1.6) * end * smoothstep(1.0, 0.7, abs(p.x));
		ALBEDO = mix(ALBEDO, glow * 1.3 + 0.75 * sun, clamp(sun, 0.0, 1.0));
		cover = max(cover, clamp(sun, 0.0, 1.0));
	}
	ALPHA = cover * fade;
	ALBEDO = TO_SCREEN(ALBEDO);
}
