shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 부품의 아래 그리기: 용사 둘레 창 안을 용사보다 먼저 채운다 (tower_body_under.gdshader 와 같다)
#define PART
#define UNDER
#include "res://game/entities/tower_body.gdshaderinc"
