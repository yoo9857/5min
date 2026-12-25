shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/wing_kiss.gdshaderinc"

uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;

void vertex() {
	kiss_at = VERTEX.xy;
}

void fragment() {
	vec3 c = wing_kiss(sheet, UV, texture(sheet, UV));
	ALBEDO = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
	ALPHA = 1.0;
	ALBEDO = TO_SCREEN(ALBEDO);
}
