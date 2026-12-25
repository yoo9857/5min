shader_type spatial;
// depth_draw_always: 반투명이지만 깊이를 써서 뒤에 선 용사 · 몬스터를 가린다 (빈 여백은 DEPTH_CUT 에서 버려 깊이를 쓰지 않는다)
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 타워 몸통 본 그리기. 내용은 tower_body.gdshaderinc, 용사 투시 창은 tower_body_veil.gdshader (next_pass)
#include "res://game/entities/tower_body.gdshaderinc"
