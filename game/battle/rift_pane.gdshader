shader_type spatial;
// 깨지고 터지는 유리 조각: 뒤의 전장이 조각마다 어긋나 비친다 (rift_pane.gdshaderinc)
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#define REFRACT
#include "res://game/battle/rift_pane.gdshaderinc"
