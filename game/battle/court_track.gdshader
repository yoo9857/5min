shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 돌길에 남은 작은 발자국 하나: 앞꿈치와 뒤꿈치 (court_dress.gd)
uniform vec4 soil : source_color = vec4(0.26, 0.15, 0.08, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float sole = length(p / vec2(0.62, 0.44) - vec2(0.0, -0.72));
	float heel = length(p / vec2(0.46, 0.27) - vec2(0.0, 2.30));
	ALBEDO = LINEAR4(soil).rgb;
	ALPHA = (1.0 - smoothstep(0.72, 1.04, min(sole, heel))) * 0.52;
	ALBEDO = TO_SCREEN(ALBEDO);
}
