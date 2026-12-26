shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 3장의 물: 섬 둘레의 넓은 물 · 던전의 수로. 물가까지의 거리는 court_plan.gd 가 잰 그림에서 읽는다 (바닥 셰이더와 같은 그림).
uniform sampler2D ground_map : hint_default_black, filter_linear, repeat_disable;
uniform vec4 map_frame = vec4(-50.0, -50.0, 100.0, 100.0);
uniform float reach = 4.0;
uniform vec4 shallow_color : source_color = vec4(0.13, 0.62, 0.62, 1.0);
uniform vec4 deep_color : source_color = vec4(0.02, 0.23, 0.33, 1.0);
uniform vec4 light_color : source_color = vec4(0.62, 1.0, 0.93, 1.0);
// 1 = 스스로 빛나는 던전의 물
uniform float glow = 0.0;
// 물결 무늬의 촘촘함 (좁은 수로는 잘게)
uniform float grain = 1.0;
// 물빛 그물 (tools/art/bake_water_net.py): R 굵은 그물 · G 잔 그물
uniform sampler2D net_map : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
varying vec2 surface;

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return texture(noise_lattice, (i + u + 0.5) / vec2(textureSize(noise_lattice, 0))).r;
}

void vertex() {
	surface = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float t = TIME;
	vec2 at = clamp((surface - map_frame.xy) / map_frame.zw, vec2(0.003), vec2(0.997));
	float swell = noise(surface * 0.33 + vec2(t * 0.05, t * 0.03));
	float gap = (1.0 - texture(ground_map, at).r * 2.0) * reach + (swell - 0.5) * 0.16;
	float depth = smoothstep(0.0, 2.6, gap);
	float broad = noise(surface * 0.21 + 7.0);
	vec3 c = mix(LINEAR4(shallow_color).rgb, LINEAR4(deep_color).rgb, clamp(depth * 0.86 + (broad - 0.5) * 0.34, 0.0, 1.0));
	// 굵은 그물 하나와 잔 그물 하나가 서로 다른 쪽으로 흐른다. 물가일수록 또렷하다
	vec2 net = surface * grain;
	float a = noise(net * vec2(0.66, 0.84) + vec2(t * 0.10, -t * 0.045));
	vec2 sway = 0.022 * vec2(sin(net.y * 0.9 + t * 0.55), cos(net.x * 0.8 - t * 0.47));
	float web = texture(net_map, net * vec2(0.094, 0.118) + sway + vec2(t * 0.0070, t * 0.0040)).r;
	float fine = texture(net_map, net * vec2(0.121, 0.152) - sway * 0.7 + vec2(-t * 0.0085, t * 0.0050)).g;
	web = smoothstep(0.10, 0.85, web) * (0.55 + 0.45 * a);
	float calm = mix(smoothstep(0.30, 0.68, broad + 0.35 * (swell - 0.5)), 1.0, glow * 0.7);
	c *= 0.80 + 0.36 * noise(surface * 0.55 - vec2(t * 0.04, 0.0));
	c += LINEAR4(light_color).rgb * (web * 0.34 * (0.30 + 0.70 * calm) + fine * 0.13 * calm) * mix(1.0, 0.66, depth) * (1.0 + 0.5 * glow);
	// 햇빛 조각
	float spark = smoothstep(0.80, 0.90, noise(surface * vec2(2.9, 6.3) + vec2(t * 0.31, t * 0.12))) * smoothstep(0.55, 0.75, a);
	c += vec3(1.0, 0.90, 0.62) * spark * mix(0.95, 0.35, glow) * calm;
	// 바위와 석축에 닿는 자리: 어두운 물그늘 바로 바깥에 끊긴 물거품
	c *= mix(0.40, 1.0, smoothstep(0.02, mix(0.42, 0.75, glow), gap));
	float lap = gap - 0.34 - 0.10 * sin(t * 0.9 + surface.x * 0.7 + surface.y * 0.5) - 0.16 * (a - 0.5);
	float foam = (1.0 - smoothstep(0.015, 0.075, abs(lap))) * smoothstep(0.42, 0.62, noise(surface * 1.9 + t * 0.08));
	c = mix(c, LINEAR4(light_color).rgb, foam * mix(0.62, 0.34, glow));
	ALBEDO = c;
	ALPHA = mix(0.80, 0.96, depth);
	ALBEDO = TO_SCREEN(ALBEDO);
}
