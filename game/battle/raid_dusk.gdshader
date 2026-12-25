shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

// 카메라를 따라가지 않는 일식과 화산재 구름. 깊이 검사를 통과한 하늘만 칠한다.
uniform sampler2D lattice : filter_linear, repeat_enable;
uniform float seconds;
uniform float omen; // 등장 장면: 일식의 테두리가 떨고 달아오르는 정도
varying vec3 ray;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
	ray = mat3(INV_VIEW_MATRIX) * (INV_PROJECTION_MATRIX * vec4(VERTEX.xy,1.0,1.0)).xyz;
}

float cloud_mass(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	return texture(lattice, (cell + f*f*(3.0-2.0*f) + 0.5) / 256.0).r;
}

void fragment() {
	vec3 d = normalize(ray);
	float sky_h = smoothstep(0.04, 0.52, d.y);
	vec3 sky = mix(vec3(0.76,0.129,0.039),vec3(0.041,0.012,0.060),sky_h);
	vec2 q = vec2(d.x + d.z * 0.68, d.y);
	vec2 p = q * vec2(6.3,16.0);
	p += vec2(0.08,0.015)*seconds;
	p.y += cloud_mass(p * 0.87 + 125.0) * 1.19;
	float ash = cloud_mass(p) * 0.48 + cloud_mass(p * 2.48) * 0.28 +
				cloud_mass(p * 5.4) * 0.15 + cloud_mass(p * 13.5) * 0.09;
	float clouds = smoothstep(0.42, 0.64, ash);
	float rim = 1.0 - smoothstep(0.0, 0.037, abs(ash - 0.462));
	vec3 dark = mix(vec3(0.24,0.034,0.044),vec3(0.008,0.005,0.022),sky_h);
	sky = mix(sky, dark, clouds) + vec3(0.26,0.057,0.017) * rim * (1.0 - sky_h);

	vec3 delta = d - normalize(vec3(0.0, 0.164, -1.0));
	float radius = length(delta) / 0.123;
	float r = abs(radius - 1.0);
	vec2 radial = delta.xy / max(0.0001,length(delta.xy));
	float rays = cloud_mass(radial * 15.0 + seconds * 0.24);
	float corona = exp(-4.1*r) * (0.64 + 0.51*rays);
	float flare = exp(-17.0*r) * (0.65 + 0.51*cloud_mass(radial * 78.0 + seconds*0.61));
	float disk = 1.0 - smoothstep(0.992,1.002,radius);
	sky += vec3(0.39,0.18,0.039) * exp(-radius * 0.54) * (1.0 - clouds * 0.67);
	sky = mix(sky, vec3(0.017,0.008,0.038) + vec3(0.16,0.019,0.017) * pow(min(radius,1.0),6.0),disk);
	sky += vec3(1.27,0.31,0.028) * (corona * (1.0 - disk * 0.91) + flare) * (1.0 + 1.6 * omen);
	sky += vec3(2.25,1.32,0.38) * (1.0 - smoothstep(0.004,0.029,r));
	ALBEDO = sky;
	ALBEDO = TO_SCREEN(ALBEDO);
}
