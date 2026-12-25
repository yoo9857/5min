shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/field_wind.gdshaderinc"
// 전쟁터의 불과 연기 (WarField): 저마다 솟았다 찢어지는 혀들과 그 둘레의 빛무리 · 튀어 오르는 불티, 바람에 눕는 연기 기둥. 한 묶음(MultiMesh)이라 그리기 호출은 한 번.
// 미리 곱한 알파라 불꽃 몸은 덮고 빛무리와 불티는 더한다. 이 섞기에 엔진의 안개를 켜면 빈 판까지 안개 빛이 칠해지므로 끄고, 연기는 멀어질수록 스스로 옅어진다
// INSTANCE_CUSTOM: x = 자리마다 다른 시작, y = 0 불 · 1 연기, z = 선 그림에 붙은 불의 높이 (그림과 같은 면에서 같은 만큼 올라가 화면 어디서 봐도 어긋나지 않는다. 음수 = 그만큼 앞으로 당긴다), w = 불이 퍼진 몫 (0 횃불 → 1 장작더미)

uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float heat = 0.0;
varying float seed;
varying flat float kind;
varying flat float distant;
varying flat float breadth;
varying flat float gale;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	kind = INSTANCE_CUSTOM.y;
	breadth = INSTANCE_CUSTOM.w;
	gale = gust_at(MODEL_MATRIX[3].xz);
	vec2 grow = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	float up = 1.0 - UV.y;
	vec2 card = VERTEX.xy * grow;
	if (kind > 0.5) {
		card.x *= 0.55 + 0.75 * up;
		card.x += grow.y * (0.34 * up * up + 0.035 * sin(clock * 0.7 + seed * 9.0 + up * 3.0) * up + gale * 0.30 * up * (0.6 + 0.4 * up));
	} else {
		// 돌풍에는 불꽃이 누워 펄럭인다
		card.x += grow.x * (up * up * 0.10 * sin(clock * 2.3 + seed * 20.0) + gale * up * (0.30 + 0.05 * sin(clock * 17.0 + seed * 30.0)));
		card.y *= 1.0 + 0.06 * gale * sin(clock * 13.0 + seed * 50.0);
	}
	vec4 center = VIEW_MATRIX * MODEL_MATRIX[3];
	if (INSTANCE_CUSTOM.z > 0.0) {
		vec3 rise = (VIEW_MATRIX * vec4(0.0, INSTANCE_CUSTOM.z, 0.0, 0.0)).xyz;
		vec3 ground = center.xyz - rise;
		center.xyz = ground + vec3(0.0, rise.y / (1.0 - rise.z / max(1.0, -ground.z)), 0.0);
	}
	distant = -center.z;
	vec4 point = center + vec4(card, 0.0, 0.0);
	point.xyz *= 1.0 - (0.66 - min(INSTANCE_CUSTOM.z, 0.0) * INV_VIEW_MATRIX[2].y) / max(1.0, -center.z);
	POSITION = PROJECTION_MATRIX * point;
}

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return texture(noise_lattice, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = UV.x - 0.5;
	if (kind > 0.5) {
		vec2 p = vec2(x * 5.0 + seed * 37.0, up * 5.2 - clock * 0.42);
		float puff = lattice(p) * 0.58 + lattice(p * 2.3 + 7.0) * 0.30 + lattice(p * 5.1 + 3.0) * 0.12;
		float body = 1.0 - smoothstep(0.10 + 0.14 * up, 0.24 + 0.24 * up, abs(x + (puff - 0.5) * 0.22));
		float cover = body * smoothstep(0.30, 0.62, puff + 0.22 * (1.0 - up)) * smoothstep(0.0, 0.10, up) * (1.0 - smoothstep(0.45, 1.0, up));
		vec3 lit = mix(vec3(0.055, 0.050, 0.085), vec3(0.15, 0.125, 0.165), smoothstep(0.42, 0.72, puff));
		lit += vec3(0.42, 0.13, 0.03) * pow(1.0 - up, 4.0) * (0.8 + 0.5 * heat);
		cover *= (0.50 - 0.16 * gale) * (1.0 - smoothstep(38.0, 66.0, distant));
		ALBEDO = lit * cover;
		ALPHA = cover;
	} else {
		// 손그림 불꽃: 혀 다섯이 저마다 솟고 꺼지며 밑동에서 하나로 붙고, 끝에서는 불똥이 떨어져 나간다. 빛깔은 소품의 그림처럼 네 겹으로 또렷이 나뉜다
		float t = clock * 1.15 + seed * 31.0;
		vec2 warp = vec2(lattice(vec2(x * 5.0 + seed * 23.0, up * 3.6 - t * 2.3)), lattice(vec2(x * 11.0 + seed * 71.0, up * 7.5 - t * 3.9))) - 0.5;
		float px = x + (warp.x * 0.115 + warp.y * 0.050) * (0.25 + 1.25 * up) + up * up * 0.07 * sin(t * 1.7);
		float body = -1.0;
		float crest = 0.0;
		for (int k = 0; k < 5; k++) {
			float side = float(k) - 2.0;
			float own = seed * 13.0 + float(k) * 2.39;
			// 솟는 박자: 천천히 자라고 빨리 꺼진다
			float beat = fract(t * (0.42 + 0.07 * sin(own * 3.0)) + own);
			float surge = smoothstep(0.0, 0.55, beat) * (1.0 - 0.75 * smoothstep(0.72, 1.0, beat));
			float tall = (0.80 - abs(side) * mix(0.25, 0.135, breadth)) * (0.62 + 0.38 * surge);
			float v = clamp((up + 0.03) / tall, 0.0, 1.2);
			float root = side * mix(0.026, 0.098, breadth);
			float middle = root * (1.0 - 0.30 * v) + 0.035 * sin(v * 3.6 - t * 3.1 + own * 5.0) * v;
			// 아래는 통통하고 위는 바늘처럼 가는 혀
			float girth = mix(0.088, 0.080, breadth) * (1.0 - v) * (0.72 + 1.55 * v * exp(-2.6 * v)) * (1.75 - 0.95 * v);
			float tongue = (girth - abs(px - middle)) * 9.0;
			// 떨어져 나간 불똥: 혀가 꺼질 때 끝에서 끊겨 오른다
			float loose = smoothstep(0.70, 1.0, beat);
			vec2 drop = vec2(px - middle, (up - tall * (0.92 + 0.34 * loose)) * 0.52);
			float bead = (0.024 * (1.0 - 0.6 * gale) * (1.0 - loose) * step(0.70, beat) - length(drop)) * 9.0;
			float whole = max(tongue, bead);
			float near = max(0.16 - abs(body - whole), 0.0) / 0.16;
			body = max(body, whole) + near * near * 0.04;
			crest = max(crest, tall * step(-0.4, tongue));
		}
		float soft = clamp(fwidth(body) * 1.2, 0.02, 0.12);
		float foot = smoothstep(0.0, 0.10, up - 1.3 * px * px / mix(0.55, 1.0, breadth) + 0.05 * warp.x);
		float cover = smoothstep(0.0, soft, body) * foot;
		// 뜨거움: 혀의 속과 아래가 희고, 끝과 겉은 붉다
		float hot = body * 1.30 + 0.22 * (1.0 - up / max(crest, 0.2)) - 0.06 + warp.y * 0.18;
		// 밑동은 희게 뭉치지 않고 주황으로 잦아든다
		hot *= mix(0.42, 1.0, smoothstep(0.0, 0.20, up + 0.03 * warp.x));
		vec3 paint = mix(vec3(0.62, 0.050, 0.010), vec3(1.20, 0.235, 0.016), smoothstep(0.10, 0.10 + soft + 0.03, hot));
		paint = mix(paint, vec3(1.62, 0.66, 0.060), smoothstep(0.34, 0.40 + soft, hot));
		paint = mix(paint, vec3(1.90, 1.36, 0.46), smoothstep(0.62, 0.70 + soft, hot));
		paint = mix(paint, vec3(2.0, 1.80, 1.20), smoothstep(0.90, 1.05, hot));
		// 겉에는 그을린 붉은 테: 어두운 땅과 소품의 먹선 사이에서 모양이 선다
		paint *= mix(0.62, 1.0, smoothstep(soft * 0.8, 0.11 + soft, body));
		// 밑동은 비쳐서 장작이 보인다
		cover *= smoothstep(-0.02, 0.17, up - 0.9 * px * px + 0.05 * warp.y);
		// 둘레의 빛무리 (더하기만 한다)
		vec2 far = vec2(x * 1.25, up - 0.24);
		float halo = exp(-dot(far, far) * 17.0) * (0.86 + 0.14 * sin(clock * 9.0 + seed * 50.0));
		vec3 glow = vec3(0.62, 0.17, 0.028) * halo * (0.50 + 0.20 * heat) * (1.0 - smoothstep(0.38, 0.5, abs(x))) * smoothstep(0.0, 0.05, up) * smoothstep(1.0, 0.8, up);
		// 불티: 칸마다 하나씩, 흔들리며 오르다 식는다
		vec3 sparks = vec3(0.0);
		for (int k = 0; k < 2; k++) {
			float lane = float(k);
			vec2 p = vec2(x * (7.0 + 3.0 * lane) + 0.5 * sin(up * 7.0 + t * 1.3 + lane * 2.0), up * (3.0 + lane) - t * (0.85 + 0.35 * lane));
			vec2 id = floor(p);
			vec2 h = texture(noise_lattice, (id + vec2(seed * 91.0 + lane * 17.0, 7.0) + 0.5) / 256.0).rr;
			float pick = fract(h.x * 57.0);
			vec2 off = fract(p) - 0.5 - vec2(fract(h.x * 131.0) - 0.5, fract(h.x * 311.0) - 0.5) * 0.6;
			float dotted = 1.0 - smoothstep(0.02, 0.085, length(off * vec2(1.0, 0.55)));
			sparks += vec3(1.9, 0.85, 0.20) * dotted * step(0.66 - 0.30 * gale, pick) * smoothstep(0.10, 0.28, up) * (1.0 - smoothstep(0.55, 0.96, up)) * (1.0 - smoothstep(0.26, 0.42, abs(x)));
		}
		ALBEDO = paint * (0.92 + 0.16 * heat + 0.14 * gale) * cover + glow * (1.0 - cover) + sparks * (1.0 - 0.7 * cover);
		ALPHA = cover;
	}
	ALBEDO = TO_SCREEN(ALBEDO);
}
