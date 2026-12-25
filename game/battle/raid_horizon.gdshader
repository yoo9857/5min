shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D lattice : filter_linear, repeat_enable;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	float layer = UV.x;
	float height = smoothstep(0.0, 0.98, UV.y);
	vec2 uv = vec2(pos.x + pos.z * 0.63, pos.y);
	float grain = texture(lattice, (uv * 0.54 + 12.72)/256.0).r;
	float ash = texture(lattice, (uv * vec2(0.12,0.32) + 88.73)/256.0).r;
	vec3 rock = mix(vec3(0.028,0.013,0.035), vec3(0.23,0.049,0.068), layer * layer);
	vec3 glow = vec3(0.44,0.077,0.03) * layer * (0.44 + 0.72*ash + grain * 0.18);
	float tip = smoothstep(0.989, 1.0, UV.y);
	ALBEDO = rock + glow * (1.0 - height + tip * 0.29) + rock * smoothstep(0.28,0.69,grain)*0.072;
	ALBEDO = TO_SCREEN(ALBEDO);
}
