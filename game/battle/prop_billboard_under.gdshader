shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
#include "res://core/screen_color.gdshaderinc"

// 숲 소품 아래 그리기 (본 그리기의 next_pass, Visuals.HERO_UNDER_PRIORITY = 용사 겹보다 먼저): 용사 둘레 창 안의 소품을 온전히 그리되
// 깊이를 용사 바로 뒤로 밀어, 용사가 그 위에 그려지게 한다 (prop_billboard.gdshaderinc 맨 위)
#define UNDER
#include "res://game/battle/prop_billboard.gdshaderinc"
