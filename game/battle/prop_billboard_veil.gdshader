shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
#include "res://core/screen_color.gdshaderinc"

// 숲 소품 덮개 (아래 그리기의 next_pass, 반투명, Visuals.HERO_VEIL_PRIORITY = 용사 겹 다음): 창 안의 소품을 용사 위에 다시 덮는다.
// 용사가 소품 깊이를 넘은 만큼 0 → 창 불투명도 (prop_billboard.gdshaderinc 맨 위).
// 깊이를 쓴다: 한 MultiMesh 안의 소품은 앞뒤로 정렬되지 않아, 겹친 두 그루의 창이 쓰지 않으면 뒤 나무가 앞 나무 위에 타원으로 덮였다
#define VEIL
#include "res://game/battle/prop_billboard.gdshaderinc"
