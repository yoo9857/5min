shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 타워 몸통 덮개 (아래 그리기의 next_pass, 반투명, Visuals.HERO_VEIL_PRIORITY = 용사 겹 다음): 창 안의 타워를 용사 위에 다시 덮는다 — 용사가 타워 깊이를 넘은 만큼 0 → keep
#define VEIL
#include "res://game/entities/tower_body.gdshaderinc"
