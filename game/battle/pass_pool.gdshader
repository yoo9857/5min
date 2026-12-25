shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

void fragment() {
	vec2 offset = 2.0*UV-1.0;
	float weight = max(0.0,1.0-dot(offset,offset));
	float pulse = COLOR.r > 0.35 ? 0.95 + 0.05*sin(TIME*8.6) : 1.0;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a*weight*weight*pulse;
	ALBEDO = TO_SCREEN(ALBEDO);
}
