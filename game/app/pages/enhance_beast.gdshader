// +11 부터의 강화 의식: 어둠 속에서 잿불룡이 몸을 일으켜 할퀴고, 무기에 불을 뿜는다 (enhance_rite.gd). 알파 = 용의 몸이 뒤의 빛을 가리는 몫
// 길이의 단위 = 무기 그림의 반지름. 용의 그림은 art/raid/portrait.png 의 왼쪽 칸
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

uniform sampler2D beast_pic : filter_linear_mipmap, repeat_disable;
uniform vec2 beast_ratio = vec2(720.0, 1280.0);
uniform vec2 beast_heart = vec2(360.0, 540.0);
uniform float beast_unit = 200.0;
uniform float beast_eyes = 0.0; // 눈이 먼저 뜬다
uniform float beast_show = 0.0; // 몸이 드러난 만큼
uniform float beast_lunge = 0.0; // 할퀴는 순간 1 → 0
uniform float beast_breath = 0.0; // 불을 뿜는 세기
uniform float beast_melt = 0.0; // 터진 뒤 재로 흩어진 만큼
uniform float beast_glare = 1.0;
uniform float beast_edge = 1.0; // 크게 그리면 테두리가 굵은 선으로 보인다 → 줄인다

const vec2 HEAD = vec2(0.503, 0.535); // 칸 안의 머리 자리
const vec2 MOUTH = vec2(0.503, 0.585);
const float SPAN = 7.6; // 칸 하나의 크기

vec2 cell_of(vec2 p, float grow) {
	vec2 c = (p - vec2(0.0, -1.60)) / (SPAN * grow) + HEAD;
	float wing = max(0.0, abs(c.x - HEAD.x) - 0.10);
	float beat = sin(clock * 2.7);
	c.y += wing * (0.16 * beat + 0.10) + wing * wing * 0.5 * beat;
	return c;
}

vec4 beast_at(vec2 c) {
	vec2 inside = step(vec2(0.01), c) * step(c, vec2(0.99));
	return textureLod(beast_pic, vec2(c.x * 0.5, c.y), 0.0) * inside.x * inside.y;
}

void fragment() {
	vec2 p = (UV * beast_ratio - beast_heart) / beast_unit;
	float grow = 1.0 + 0.10 * beast_lunge + 0.05 * beast_breath;
	vec2 c = cell_of(p - vec2(0.0, 0.10 * beast_lunge), grow);
	vec4 pic = beast_at(c);
	// 재가 되어 위로 날려 흩어진다: 잘게 부서지며 끝이 달아오른다
	vec2 dust = c * vec2(150.0, 120.0) + vec2(0.0, beast_melt * 26.0);
	float ash = aura_mist(dust) * 0.55 + aura_mist(dust * 2.3) * 0.25 + aura_mist(c * 14.0) * 0.20;
	float cut = beast_melt * 1.15;
	float left = smoothstep(cut - 0.10, cut + 0.06, ash + 0.02);
	float glowing = left * smoothstep(0.22, 0.0, ash - cut) * smoothstep(0.0, 0.12, beast_melt);
	// 다리는 어둠에 잠긴다: 머리 · 가슴 · 날개만 솟아 있다
	float body = pic.a * beast_show * left * (1.0 - smoothstep(-0.75, 0.35, p.y + 0.10 * aura_mist(p * 3.0 + clock * 0.4)));
	// 아래의 달군 무기가 턱과 가슴을 비추고, 나머지는 검은 윤곽으로 남는다
	float gap = length((p - vec2(0.0, -0.70)) * vec2(0.95, 1.0));
	float under = exp(-gap * gap * 0.95) * (0.42 + 0.75 * beast_lunge + 1.5 * beast_breath) * aura_flicker();
	float o = 0.006 * beast_edge;
	float brim = pic.a - min(min(beast_at(c - vec2(0.0, o)).a, beast_at(c + vec2(0.0, o)).a), min(beast_at(c - vec2(o, 0.0)).a, beast_at(c + vec2(o, 0.0)).a));
	vec3 skin = pow(pic.rgb, vec3(2.2));
	float shape = dot(skin, vec3(0.5, 0.4, 0.1));
	vec3 sum = mix(skin, vec3(shape), 0.35) * vec3(0.075, 0.045, 0.060) + skin * vec3(1.45, 0.80, 0.42) * under;
	sum += vec3(1.0, 0.34, 0.09) * max(brim, 0.0) * mix(0.45, 1.0, beast_edge) * (0.38 + 0.9 * beast_breath + 0.8 * beast_lunge) * (0.55 + 0.45 * aura_mist(c * 9.0 + clock * 0.8));
	sum *= body;
	sum += aura_heat(0.12 + 0.42 * glowing) * glowing * body * 0.75;
	// 눈: 어둠 속에서 먼저 켜진다
	float wide = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 eye = (c - vec2(i == 0 ? 0.4775 : 0.5285, 0.5465)) * vec2(1.0, 1.45);
		eye.y += (i == 0 ? -1.0 : 1.0) * eye.x * 0.55;
		float d = dot(eye, eye);
		wide += exp(-d * 26000.0) * 1.7 + exp(-d * 3200.0) * 0.55 + exp(-d * 420.0) * 0.12;
	}
	sum += mix(vec3(1.0, 0.52, 0.10), vec3(1.0, 0.92, 0.66), clamp(beast_breath + beast_lunge, 0.0, 1.0)) * wide * beast_eyes * (1.0 - beast_melt) * (1.0 + 0.6 * beast_lunge);
	// 불숨: 입에서 무기 쪽으로 쏟아진다
	vec2 mouth = vec2(0.0, -1.60 + (MOUTH.y - HEAD.y) * SPAN * grow + 0.10 * beast_lunge);
	float along = (p.y - mouth.y) / 1.95;
	if (beast_breath > 0.0 && along > -0.12) {
		float open = 0.15 + 0.95 * max(along, 0.0);
		float x = (p.x + 0.06 * sin(along * 7.0 - clock * 13.0) * along) / open;
		float n = aura_mist(vec2(x * 2.2, along * 3.1 - clock * 7.5)) * 0.58 + aura_mist(vec2(x * 6.4 + 9.0, along * 7.4 - clock * 12.5)) * 0.42;
		float reach = beast_breath * 1.30;
		float f = (1.0 - abs(x)) * 1.05 + n * 0.95 - 0.62 - smoothstep(reach - 0.35, reach, along) * 1.4;
		float fire = smoothstep(0.02, 0.50, f) * smoothstep(-0.12, 0.02, along);
		sum = mix(sum, aura_heat(clamp(f * 1.15, 0.0, 1.0)) * 1.25, fire * 0.92);
		body = max(body, fire * 0.92);
		float core = exp(-dot(p - mouth, p - mouth) * 26.0) * beast_breath;
		sum += vec3(1.0, 0.86, 0.55) * core * 1.2 * beast_glare;
	}
	COLOR = vec4(sum, body * 0.97);
}
