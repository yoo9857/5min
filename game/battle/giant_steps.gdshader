shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
// 골렘의 발자국 (giant_steps.gd): 뭉툭한 발바닥과 세 발가락이 눌러 판 자리. 바닥은 어둡고, 밀려난 흙이 둘레에 도드라져 빛을 받는다. UV.y 0 = 앞
// INSTANCE_CUSTOM: x = 왼발 · 오른발(±1), y = 자리마다 다른 무늬

uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform vec4 trail : source_color = vec4(0.84, 0.7, 0.5, 1.0);
varying flat vec2 foot;

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return texture(noise_lattice, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

float pad(vec2 p, vec2 at, vec2 size) {
	return (length((p - at) / size) - 1.0) * min(size.x, size.y);
}

void vertex() {
	foot = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.x *= foot.x;
	p += (vec2(lattice(p * 3.1 + foot.y * 41.0), lattice(p * 3.1 + foot.y * 73.0)) - 0.5) * 0.13;
	float d = pad(p, vec2(0.02, 0.24), vec2(0.40, 0.46));
	d = min(d, pad(p, vec2(-0.36, -0.40), vec2(0.17, 0.22)));
	d = min(d, pad(p, vec2(0.02, -0.52), vec2(0.18, 0.24)));
	d = min(d, pad(p, vec2(0.38, -0.36), vec2(0.16, 0.20)));
	float worn = 0.55 + 0.45 * lattice(p * 2.0 + foot.y * 19.0);
	float hole = (1.0 - smoothstep(-0.05, 0.02, d)) * worn;
	float lip = (1.0 - smoothstep(0.03, 0.16, d)) * smoothstep(0.0, 0.04, d) * smoothstep(-0.2, 0.7, p.y + 0.4 * p.x);
	float wall = smoothstep(-0.16, -0.02, d) * smoothstep(0.3, -0.5, p.y + 0.3 * p.x);
	vec3 earth = LINEAR4(trail).rgb;
	vec3 deep = earth * vec3(0.16, 0.14, 0.17);
	vec3 bright = earth * 1.12;
	vec3 color = mix(deep * (1.25 - 0.55 * wall), bright, step(hole, 0.001) * 1.0);
	color = mix(color, bright, clamp(lip * 1.4, 0.0, 1.0) * (1.0 - hole));
	ALBEDO = color;
	ALPHA = clamp(max(hole * 0.56, lip * 0.46), 0.0, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
