shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 벽면에 붙은 것 (등 · 방패 · 배수구 · 늘어진 뿌리): 카메라를 따라 돌지 않고 벽과 한 몸이라, 걸어도 벽과 어긋나지 않는다 (court_dress.gd)
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float power = 1.0;

void fragment() {
	vec4 src = LINEAR4(texture(atlas, UV, -0.4));
	if (src.a < 0.42) {
		discard;
	}
	ALBEDO = src.rgb * LINEAR4(tint).rgb * power * mix(1.06, 0.72, UV2.y);
	ALBEDO = TO_SCREEN(ALBEDO);
}
