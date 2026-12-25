shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://core/screen_color.gdshaderinc"

// 소품 본 그리기 (불투명 · 깊이 씀). 내용은 prop_billboard.gdshaderinc, 용사 투시 창은 prop_billboard_veil.gdshader (next_pass)
#include "res://game/battle/prop_billboard.gdshaderinc"
