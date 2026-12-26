// 「신의 축복」이 터지는 순간의 공기: 충격파가 지나는 자리의 그림이 휘고 색이 갈라진다. 불이 거셀 때는 아지랑이가 인다 (radiance_rite.gd)
shader_type canvas_item;
render_mode unshaded;
#include "res://game/entities/aura_light.gdshaderinc"

uniform sampler2D warp_view : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 warp_area = vec2(720.0, 1280.0); // 이 판의 크기 (px)
uniform vec2 warp_heart = vec2(360.0, 500.0); // 터진 자리 (px)
uniform float warp_unit = 280.0; // 용사의 키 (px)
uniform float warp_since = 9.0; // 터진 뒤의 초
uniform float warp_power = 1.0; // 충격파의 세기
uniform float warp_heat = 0.0; // 아지랑이

void fragment() {
	vec2 off = (UV * warp_area - warp_heart) / warp_unit;
	float far = length(vec2(off.x, off.y * 1.15));
	float run = (1.0 - exp(-warp_since * 3.4)) * 4.2;
	float band = (far - run) / (0.13 + warp_since * 0.42);
	float push = band * exp(-band * band) * exp(-warp_since * 2.7) * warp_power;
	vec2 way = off / max(far, 0.001);
	vec2 haze = vec2(aura_mist(off * vec2(7.0, 5.0) + vec2(0.0, clock * 3.2)), aura_mist(off * vec2(6.0, 6.0) + vec2(9.0, clock * 3.8))) - 0.5;
	haze *= warp_heat * exp(-off.x * off.x * 0.9) * smoothstep(0.9, -1.4, off.y);
	vec2 pull = way * push * 0.085 + haze * 0.022;
	pull.x *= SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y;
	vec3 seen;
	seen.r = textureLod(warp_view, SCREEN_UV - pull * 1.16, 0.0).r;
	seen.g = textureLod(warp_view, SCREEN_UV - pull, 0.0).g;
	seen.b = textureLod(warp_view, SCREEN_UV - pull * 0.84, 0.0).b;
	COLOR = vec4(seen + vec3(1.0, 0.82, 0.55) * exp(-band * band * 5.0) * exp(-warp_since * 5.0) * 0.20 * warp_power, 1.0);
}
