// 마법진에서 솟는 연기의 용 (art/fx/rite_serpent.png, 자리는 enhance_serpent.gd): 먹으로 그린 결을 살린 채 단계의 빛으로 물들고, 밑에서 마법진의 빛을 받고, 등에서는 연기가 갈기처럼 날린다.
// 몸통 = 곧게 편 비늘 한 바퀴를 둥근 통에 두른다 (UV.x = 몸을 따라 잰 바퀴 수, UV.y = 폭의 어디 -1 ~ 1, 색 rg = 배가 보는 쪽 · b = 바닥 밑에 잠긴 몫 · a = 보이는 몫). 머리 · 발 · 꼬리 = 그림 그대로 (UV.x 에 100 을 더해 보낸다)
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

uniform vec3 serpent_tone : source_color = vec3(1.0, 0.7, 0.3);
uniform float serpent_flare = 0.0; // 포효하는 순간의 빛

const vec2 SHEET = vec2(1024.0, 848.0);
const float FUR = 1.55; // 몸의 폭 밖으로 갈기가 날리는 데까지 (몸의 반지름 = 1)

varying vec4 dose;

void vertex() {
	dose = COLOR;
}

// 등의 비늘: 줄마다 반 칸씩 어긋나 겹친 둥근 비늘. 앞쪽 끝이 밝고 밑동이 어둡다
float serpent_scale(vec2 at) {
	float row = floor(at.y);
	vec2 cell = vec2(fract(at.x + 0.5 * mod(row, 2.0)) - 0.5, fract(at.y));
	float arc = length(vec2(cell.x * 1.15, cell.y - 0.05));
	float over = step(arc, 0.56);
	float inner = over > 0.5 ? arc / 0.56 : (length(vec2((abs(cell.x) - 0.5) * 1.15, cell.y - 1.05 + 0.55)) / 0.56);
	return clamp(0.20 + 0.42 * pow(clamp(inner, 0.0, 1.0), 2.2) - 0.24 * smoothstep(0.90, 1.0, inner), 0.05, 1.0);
}

vec3 serpent_ink(float shade, float lit) {
	vec3 pure = serpent_tone / max(0.001, max(serpent_tone.r, max(serpent_tone.g, serpent_tone.b)));
	vec3 deep = pure * vec3(0.30, 0.19, 0.20) + vec3(0.045, 0.035, 0.075);
	vec3 mid = pure * vec3(0.86, 0.72, 0.62);
	vec3 pale = mix(pure, vec3(1.0, 0.985, 0.94), 0.66);
	vec3 ink = mix(mix(deep, mid, smoothstep(0.10, 0.46, shade)), pale, smoothstep(0.44, 0.86, shade));
	return ink * (0.58 + 0.55 * lit) + pure * (0.10 * lit + 0.35 * serpent_flare * smoothstep(0.3, 0.9, shade));
}

void fragment() {
	vec4 sum = vec4(0.0);
	if (UV.x > 50.0) {
		vec4 pic = texture(TEXTURE, vec2(UV.x - 100.0, UV.y));
		sum = vec4(serpent_ink(pic.r, dose.b), 1.0) * pic.a * dose.a;
	} else {
		float y = UV.y * FUR;
		vec2 belly = dose.rg * 2.0 - 1.0;
		float faces = atan(belly.y, belly.x);
		float inside = 1.0 - smoothstep(0.94, 1.0, abs(y));
		float round_at = asin(clamp(y, -0.999, 0.999));
		float around = abs(mod(round_at - faces + 3.14159265, 6.2831853) - 3.14159265) / 3.14159265;
		vec2 at = (vec2(8.0 + 480.0 * fract(UV.x), 436.0 + 78.5 * around)) / SHEET;
		vec2 slope = vec2(480.0, 0.0) / SHEET;
		float shade = textureGrad(TEXTURE, at, dFdx(UV.x) * slope, dFdy(UV.x) * slope + vec2(0.0, 1.0 / SHEET.y)).r;
		float hide = serpent_scale(vec2(UV.x * 7.0, around * 9.0));
		shade = mix(shade, mix(hide, shade, 0.22), smoothstep(0.45, 0.52, around));
		// 둥근 몸: 가장자리로 갈수록 그늘지고, 바닥 쪽 (y > 0) 은 마법진의 빛을 받는다
		float turned = cos(round_at);
		float lit = clamp(0.35 + 0.65 * turned, 0.0, 1.0);
		vec3 ink = serpent_ink(shade, lit) * mix(0.42, 1.0, pow(turned, 0.6));
		sum = vec4(ink, 1.0) * inside * (1.0 - dose.b);
		// 등의 갈기: 뒤로 눕는 연기의 가닥
		float back = cos(asin(clamp(sign(y), -1.0, 1.0)) - faces); // 이 가장자리가 배면 1, 등이면 -1
		float out_by = (abs(y) - 0.86) / (FUR - 0.86);
		if (out_by > 0.0) {
			float slant = UV.x * 5.0 + out_by * 0.95;
			float tuft = 1.0 - abs(fract(slant) - 0.5) * 2.0;
			float grain = aura_mist(vec2(UV.x * 14.0 + out_by * 3.0 + clock * 1.2, out_by * 2.0 + clock * 0.5));
			float fur = smoothstep(out_by * 0.95, out_by * 0.95 + 0.28, tuft * (0.50 + 0.75 * grain)) * (1.0 - smoothstep(0.55, 1.0, out_by));
			fur *= smoothstep(0.25, -0.35, back) * (1.0 - dose.b);
			sum = sum + vec4(serpent_ink(0.30 + 0.30 * grain, 0.7), 1.0) * fur * 0.80 * (1.0 - sum.a);
		}
		// 바닥 밑을 헤엄칠 때: 돌 사이로 비치는 빛의 그림자
		float sunk = exp(-y * y * 2.6) * (0.55 + 0.45 * shade);
		sum += vec4(serpent_tone * sunk * dose.b * 0.62, 0.0);
		sum *= dose.a;
	}
	COLOR = sum;
}
