shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 부품의 덮개: 타워 뒤에 선 용사 위에 창 안의 부품을 옅게 다시 덮는다 (tower_body_veil.gdshader 와 같다)
#define PART
#define VEIL
#include "res://game/entities/tower_body.gdshaderinc"
