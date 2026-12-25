shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D portrait : source_color, filter_linear, repeat_disable;

// Cover one display pixel with four rotated samples to keep the painted contours stable in motion.
void fragment() {
	vec2 x = dFdx(UV);
	vec2 y = dFdy(UV);
	vec2 a = (3.0 * x + y) * 0.125;
	vec2 b = (3.0 * y - x) * 0.125;
	vec4 ink = (LINEAR4(texture(portrait, UV + a)) + LINEAR4(texture(portrait, UV - a))
		+ LINEAR4(texture(portrait, UV + b)) + LINEAR4(texture(portrait, UV - b))) * 0.25;
	ALBEDO = ink.rgb * COLOR.rgb;
	ALPHA = ink.a * COLOR.a;
	ALBEDO = TO_SCREEN(ALBEDO);
}
