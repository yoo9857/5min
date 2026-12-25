shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/frost_palette.gdshaderinc"

uniform sampler2D pose : source_color,filter_linear_mipmap,repeat_disable;

void vertex(){
	vec4 at = VIEW_MATRIX * MODEL_MATRIX[3];
	MODELVIEW_MATRIX = mat4(vec4(length(MODEL_MATRIX[0].xyz),0.0,0.0,0.0),
		vec4(0.0,length(MODEL_MATRIX[1].xyz),0.0,0.0),vec4(0.0,0.0,1.0,0.0),at);
}

void fragment() {
	vec4 src = LINEAR4(texture(pose,UV));
	ALBEDO = frost_paint(src.rgb)*COLOR.rgb;
	ALPHA = src.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = COLOR.a >= 0.999 ? 0.47 : 0.0;
	ALBEDO = TO_SCREEN(ALBEDO);
}
