// 신의 축복 창의 타격 축복 (strike_target.gd). 모양은 전투와 같다. 창에서는 때리는 용사가 없으므로 휘두른 자국도 함께 그린다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/strike_bless.gdshaderinc"

uniform float blow_age = 1.0;
uniform float blow_heavy = 0.0;
uniform float blow_seed = 0.0;
uniform float blow_top = 1.0;

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, mix(blow_top, -1.0, UV.y));
	vec4 light = blow_age < 1.0 ? bless_strike(p, blow_top, blow_age, 0.7, blow_seed, grade, blow_heavy) : vec4(0.0);
	// 휘두른 자국: 맞은 자리를 비스듬히 스친 초승달
	vec2 d = p - vec2(0.0, BLESS_SEAT);
	float turn = 0.7 + 1.5 * floor(fract(blow_seed * 7.3) * 2.0);
	vec2 along = vec2(cos(turn), -sin(turn));
	vec2 across = vec2(-along.y, along.x);
	float way = dot(d, along);
	float bow = dot(d, across) - 0.16 * way * way * 2.4;
	float slash = exp(-bow * bow * mix(900.0, 2600.0, blow_age * 3.0)) * (1.0 - smoothstep(0.24, 0.52, abs(way))) * exp(-blow_age * blow_age * 90.0);
	COLOR = (light + vec4(vec3(1.0, 0.96, 0.86) * slash, slash * 0.3)) * gain;
}
