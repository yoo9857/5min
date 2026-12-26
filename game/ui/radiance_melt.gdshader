// 한 덩어리로 녹은 불에 색을 칠한다. 불길을 한 겹씩 칠해 겹치면 겹마다 테두리가 남아 이음매가 거미줄처럼 엉긴다 → 열만 먼저 한 장에 녹이고 (radiance_flame) 색은 여기서 한 번만 준다 (radiance_blaze.gd)
// 결은 둘레보다 뜨거운 만큼 더 밝게, 식은 만큼 더 붉게 살린다: 안 그러면 큰 불의 속이 한 가지 색으로 뭉개진다
// 붓은 배경 그림의 촛불이다: 가는 진한 테두리 · 호박색 몸통 · 크림색 심지. 옅은 불은 뒤의 그림이 비친다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D melt_heat : filter_linear, repeat_disable; // r = 녹은 열, g = 둘레의 더운 공기
uniform vec3 flame_rim : source_color = vec3(0.80, 0.35, 0.15);
uniform vec3 flame_body : source_color = vec3(1.0, 0.63, 0.24);
uniform vec3 flame_heart : source_color = vec3(1.0, 0.85, 0.46);
uniform vec3 flame_core : source_color = vec3(1.0, 0.98, 0.88);

void fragment() {
	vec2 seen = texture(melt_heat, UV).rg;
	float heat = seen.r;
	float cover = smoothstep(0.075, 0.175, heat);
	vec2 step_size = 8.0 / vec2(textureSize(melt_heat, 0));
	float around = 0.0;
	for (int i = 0; i < 8; i++) {
		float turn = float(i) * 0.7853982;
		around += texture(melt_heat, UV + vec2(cos(turn), sin(turn)) * step_size * (i % 2 == 0 ? 1.0 : 0.55)).r * 0.125;
	}
	float fold = heat + (heat - around) * 1.7;
	vec3 ink = mix(flame_rim, flame_body, smoothstep(0.12, 0.30, fold));
	ink = mix(ink, flame_heart, smoothstep(0.34, 0.62, fold));
	ink = mix(ink, flame_core, smoothstep(0.64, 0.88, fold));
	float solid = mix(0.58, 0.95, smoothstep(0.14, 0.50, heat));
	vec3 haze = mix(flame_rim, flame_body, 0.5) * seen.g * 0.42 * (1.0 - cover);
	COLOR = vec4(ink * cover * mix(0.86, 1.0, solid) + haze, cover * solid);
}
