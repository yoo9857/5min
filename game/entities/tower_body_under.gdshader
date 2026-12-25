shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 타워 몸통 아래 그리기 (본 그리기의 next_pass, Visuals.HERO_UNDER_PRIORITY = 용사 겹보다 먼저): 용사 둘레 창 안을 같은 모양으로 채우되
// 깊이를 용사 바로 뒤로 밀어 용사가 그 위에 그려지게 한다 (tower_body.gdshaderinc 맨 위)
#define UNDER
#include "res://game/entities/tower_body.gdshaderinc"
