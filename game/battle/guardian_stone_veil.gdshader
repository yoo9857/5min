shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

// Guardian tree over the hero while the hero is behind it (blended, after the hero; same blending as guardian_stone.gdshader). Body in guardian_stone.gdshaderinc.
#define STONE_VEIL
#include "res://game/battle/guardian_stone.gdshaderinc"
