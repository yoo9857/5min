shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, blend_add, fog_disabled;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/field_wind.gdshaderinc"
// 불이 땅을 비추는 빛 웅덩이 (WarField). 깊이를 보지 않아 비탈에서도 네모나게 잘리지 않고, 웅덩이 안에 선 물건 · 마물도 함께 물든다. INSTANCE_CUSTOM: x = 자리마다 다른 흔들림, y = 덜어 내는 몫 (높이 걸린 불은 그 아래 물건을 하얗게 덮지 않게)
// blast = 떨어진 불덩이 하나: 0 → 1 로 번쩍이고 테가 퍼진다 (혼자 쓰는 재질에서만)

uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float heat = 0.0;
uniform float blast = -1.0;
uniform float calm = 1.0;
varying float seed;
varying float less;
varying flat float gale;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	less = INSTANCE_CUSTOM.y;
	gale = gust_at(MODEL_MATRIX[3].xz);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	if (d > 1.0) { discard; }
	float strength;
	vec3 paint = vec3(1.0, 0.30, 0.055);
	if (blast >= 0.0) {
		float ring = 1.0 - smoothstep(0.0, 0.13, abs(d - mix(0.12, 0.92, sqrt(blast))));
		float core = pow(1.0 - d, 1.6) * (1.0 - smoothstep(0.0, 0.42, blast));
		strength = (ring * 0.20 * (1.0 - blast) + core * 1.5) * calm;
		paint = mix(paint, vec3(1.0, 0.72, 0.34), core);
	} else {
		float wave = 0.74 + 0.13 * sin(clock * 7.3 + seed * 40.0) + 0.13 * sin(clock * 11.7 + seed * 91.0);
		float grain = texture(noise_lattice, q * 0.012 + seed).r;
		strength = pow(1.0 - d, 1.9) * wave * (0.66 + 0.34 * grain) * (0.62 + 0.30 * heat) * (1.0 - less) * (1.0 + gale * (0.24 + 0.12 * sin(clock * 23.0 + seed * 17.0)));
	}
	// 먼 불빛은 스스로 옅어진다 (더하는 빛에 엔진의 안개를 켜면 빈 원까지 안개 빛이 칠해진다)
	ALBEDO = paint * strength * (1.0 - 0.85 * smoothstep(32.0, 66.0, -VERTEX.z));
	ALBEDO = TO_SCREEN(ALBEDO);
}
