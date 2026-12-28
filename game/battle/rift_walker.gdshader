shader_type spatial;
// 틈의 문턱을 넘는 문지기 (night_rift.gd): 유리 조각보다 앞에 그린다. 몸이 되기 직전까지만 켠다
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/rift_walker.gdshaderinc"

uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float pull = 0.0;
varying vec2 here;

void vertex() {
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	base.xyz -= normalize(base.xyz) * pull;
	here = VERTEX.xy;
	POSITION = PROJECTION_MATRIX * (base + vec4(VERTEX.xy, 0.0, 0.0));
}

void fragment() {
	vec4 body = walker_at(here, LINEAR4(hue).rgb);
	ALBEDO = body.rgb;
	ALPHA = body.a * stepped_out();
	ALBEDO = TO_SCREEN(ALBEDO);
}
