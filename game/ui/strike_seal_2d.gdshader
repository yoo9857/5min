// 신의 축복 창의 땅 문장 (strike_target.gd). 모양은 전투와 같고, 바닥에 눕도록 세로로 눌러 놓는다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/strike_bless.gdshaderinc"

uniform float blow_age = 1.0;
uniform float blow_heavy = 0.0;
uniform float blow_seed = 0.0;

void fragment() {
	COLOR = (blow_age < 1.0 ? bless_seal(UV * 2.0 - 1.0, blow_age, blow_seed, blow_heavy) : vec4(0.0)) * gain;
}
