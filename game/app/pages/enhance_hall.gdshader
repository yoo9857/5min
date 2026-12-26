// 용사의 강화가 벌어지는 방 (enhance_rite.gd): 신의 축복과 같은 성소의 밤. 어두운 방을 마법진의 빛만이 비추고, 착지하면 그 충격이 바닥을 타고 기둥까지 훑는다.
// 그림은 세로 한 폭이라 좌우로는 뒤집어 이어 붙인다 (늘리지 않는다). 길이의 단위 = 용사의 키 (hall_unit px)
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

uniform sampler2D hall : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 hall_area = vec2(720.0, 1280.0); // 화면 (px)
uniform vec4 hall_box = vec4(0.0, 0.0, 720.0, 1280.0); // 가운데 한 폭의 자리 (px)
uniform vec2 hall_foot = vec2(360.0, 924.0); // 발밑 (px)
uniform float hall_unit = 400.0;
uniform vec3 hall_tone : source_color = vec3(1.0, 0.7, 0.3);
uniform float hall_dark = 0.0; // 뒤 화면을 가린 몫
uniform float hall_show = 0.0; // 방이 드러난 몫
uniform float hall_light = 0.0; // 마법진의 빛
uniform float hall_beat = 0.0; // 획이 닫힌 순간 1 → 0
uniform float hall_since = -1.0; // 착지한 뒤의 초 (아직이면 음수)
uniform float hall_lift = 0.0; // 떠 있는 높이
uniform float hall_glare = 1.0;
uniform vec3 hall_door = vec3(0.0, 0.0, -1.0); // 마법진의 문: 가운데 (px) · 열린 반지름 (px, 음수 = 닫힘)

const float TILT = 0.30;
const float WALL = 0.632; // 벽과 바닥이 만나는 높이 (그림의 몫)

void fragment() {
	vec2 p = UV * hall_area;
	float u = (p.x - hall_box.x) / hall_box.z;
	float v = clamp((p.y - hall_box.y) / hall_box.w, 0.0, 1.0);
	float turn = mod(u, 2.0);
	vec2 spot = vec2(turn > 1.0 ? 2.0 - turn : turn, v);
	vec3 rock = texture(hall, spot).rgb;
	float lum = dot(rock, vec3(0.32, 0.46, 0.22));
	float side = max(0.0, abs(u - 0.5) - 0.5);
	float near = 1.0 - 0.45 * smoothstep(0.0, 0.8, side);
	// 새겨진 청록 무늬: 바닥의 것은 식은 돌로 가라앉히고 (그 자리에 마법진이 선다), 기둥의 보석은 마법진의 빛깔로 켜진다
	float rune = smoothstep(0.05, 0.22, min(rock.g, rock.b) - rock.r);
	float ground = smoothstep(WALL - 0.012, WALL + 0.012, v);
	vec3 stone = mix(rock, lum * vec3(0.42, 0.38, 0.52), rune);
	vec3 pure = hall_tone / max(0.001, max(hall_tone.r, max(hall_tone.g, hall_tone.b)));

	vec2 off = (p - hall_foot) / hall_unit;
	float reach = length(vec2(off.x, off.y / TILT));
	float wall = length(vec2(off.x * 0.80, off.y + 0.35));
	// 달빛만 드는 밤
	vec3 scene = stone * vec3(0.30, 0.34, 0.62) * near * 0.62;
	// 촛불은 스스로 탄다
	float wick = smoothstep(0.22, 0.60, rock.r - rock.b) * (1.0 - ground);
	scene += rock * wick * near * (0.55 + 0.25 * aura_mist(vec2(clock * 4.0, floor(u * 6.0) + v * 3.0)));
	// 마법진이 방을 비춘다: 바닥은 가까울수록 환하고, 벽과 기둥은 빛을 바라보는 모서리가 켜진다
	float power = hall_light * (0.92 + 0.08 * aura_flicker()) + 0.55 * hall_beat;
	float pool = 1.0 / (1.0 + pow(reach / 1.75, 3.0));
	float wash = 1.0 / (1.0 + wall * wall * 0.85);
	vec2 toward = vec2(-off.x, -off.y - 0.2);
	toward = toward / max(0.4, length(toward)) * vec2(5.0, 5.0) / vec2(720.0, 1280.0) * vec2(turn > 1.0 ? -1.0 : 1.0, 1.0);
	float facing = clamp((lum - dot(texture(hall, spot + toward).rgb, vec3(0.32, 0.46, 0.22))) * 5.0, 0.0, 1.0);
	scene += stone * pure * power * mix(wash * (0.85 + 3.4 * facing), pool * (1.10 + 1.2 * facing), ground);
	scene += pure * power * 0.045 * mix(wash, pool, ground);
	scene += pure * rune * lum * power * (1.0 - ground) * 1.5 * near;
	// 충격: 바닥을 타고 퍼지는 빛의 마루가 기둥까지 훑고 지나간다
	if (hall_since >= 0.0 && hall_since < 1.8) {
		float gone = exp(-hall_since * 1.9) * hall_glare;
		float dist = mix(abs(off.x) * 1.05 + max(0.0, -off.y - 0.45) * 0.55 + 0.35, reach, ground);
		float first = (dist - 6.0 * (1.0 - exp(-hall_since * 2.5))) / (0.10 + 0.55 * hall_since);
		float second = (dist - 3.6 * (1.0 - exp(-max(0.0, hall_since - 0.10) * 2.2))) / (0.08 + 0.40 * hall_since);
		float crest = exp(-first * first) + 0.55 * exp(-second * second);
		scene += (stone * (1.0 + 2.0 * facing) * 2.3 + 0.10) * mix(pure, vec3(1.0, 0.97, 0.92), 0.25) * crest * gone * mix(0.75, 1.0, ground);
		scene += stone * pure * exp(-hall_since * 5.0) * 0.8 * hall_glare;
	}
	// 바닥에 깔린 안개: 방의 안쪽으로 갈수록 짙다
	float drift = aura_mist(vec2(p.x / hall_unit * 1.3 + clock * 0.10, off.y * 5.0 - clock * 0.05)) * 0.6 + aura_mist(vec2(p.x / hall_unit * 3.1 - clock * 0.16, off.y * 9.0)) * 0.4;
	float low = exp(-pow((v - WALL - 0.010) / 0.050, 2.0)) * smoothstep(0.30, 0.85, drift) * smoothstep(0.5, 1.5, abs(off.x));
	scene += (vec3(0.055, 0.060, 0.120) + pure * 0.16 * power * wash) * low;
	// 발밑의 그림자: 떠오르면 엷고 작아진다
	vec2 sole = off / (vec2(0.30, 0.070) * (1.0 - 0.45 * clamp(hall_lift, 0.0, 1.0)));
	scene *= 1.0 - (0.62 - 0.40 * clamp(hall_lift * 1.6, 0.0, 1.0)) * exp(-dot(sole, sole) * 1.4);
	// 가장자리로 갈수록 어둠
	vec2 rim = abs(UV - vec2(0.5)) * 2.0;
	scene *= (1.0 - 0.55 * pow(rim.x, 3.0)) * (1.0 - 0.62 * pow(rim.y, 2.4));
	float peak = max(scene.r, max(scene.g, scene.b));
	scene *= peak > 0.55 ? (0.55 + 0.35 * (1.0 - exp(-(peak - 0.55) * 1.6))) / peak : 1.0;

	float shut = hall_dark;
	vec3 room = mix(vec3(0.014, 0.015, 0.036), scene, hall_show) * hall_dark;
	if (hall_door.z >= 0.0) {
		// 문 안쪽은 말끔히 비운다: 두 화면이 비쳐 겹치는 때가 없다. 문턱에는 빛의 테
		float edge = length(p - hall_door.xy) - hall_door.z;
		shut = smoothstep(-1.5, 1.5, edge);
		float lip = exp(-abs(edge) / (0.03 * hall_unit + 0.03 * hall_door.z)) * smoothstep(0.0, 0.15 * hall_unit, hall_door.z);
		room = room * shut + mix(pure, vec3(1.0, 0.98, 0.92), 0.45) * lip * 0.85;
	}
	COLOR = vec4(room, shut);
}
