shader_type spatial;
// 전쟁터 바닥의 긴 띠 (war_lines.gd). UV.x = 띠를 따라, UV.y = 가로, UV2 = 띠를 가로지르는 방향, COLOR.a = 그 자리의 짙기 (끝 · 끊긴 곳은 흙에 묻히듯 풀린다)
// kind: 0 바퀴 자국 (그림 없이 계산한다) · 1 참호 · 2 널빤지 길 · 3 불씨가 남은 금 (그림 없이 계산한다)
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform int kind = 0;
varying vec2 ground;
varying vec2 across;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	across = UV2;
}

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return texture(noise_lattice, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

// 수레 자국은 그림을 붙이지 않고 길 흙을 그 자리에서 누른다: 바퀴 두 줄이 저마다 비틀거리고, 달을 등진 벽은 어둡고 밀려난 흙은 밝다
const float TRACK = 0.40;
const vec2 MOON = vec2(-0.84, -0.54);

vec4 rut(float along, float strength) {
	float y = (along - 0.5) * 1.45;
	float side = y < 0.0 ? -1.0 : 1.0;
	y += (lattice(ground * 0.55 + side * 3.1) - 0.5) * 0.20 + (lattice(ground * 2.3 + side * 7.7) - 0.5) * 0.055;
	float s = y - side * TRACK;
	float rough = lattice(ground * 7.0);
	float girth = 0.105 + 0.060 * lattice(ground * 1.1 + side * 5.0);
	float deep = 1.0 - smoothstep(girth * 0.35, girth * (0.95 + 0.35 * rough), abs(s));
	float berm = smoothstep(girth * 0.9, girth * 1.25, abs(s)) * (1.0 - smoothstep(girth * 1.4, girth * (1.8 + 0.9 * rough), abs(s)));
	float facing = dot(across, MOON) * sign(s);
	float wall = deep * smoothstep(0.15, 0.7, abs(s) / girth);
	float dark = deep * (0.70 + 0.16 * max(0.0, facing) * wall + 0.14 * rough) + berm * 0.16 * max(0.0, -facing);
	float light = berm * (0.05 + 0.30 * max(0.0, facing)) * (0.4 + 0.8 * rough) + wall * 0.10 * max(0.0, -facing);
	vec3 color = mix(vec3(0.0060, 0.0085, 0.0110), vec3(0.128, 0.097, 0.090), light / (dark + light + 0.001));
	// 깊었다 얕았다 하며, 끝은 길에 스며든다
	float worn = strength * mix(0.30, 1.0, smoothstep(0.22, 0.62, lattice(ground * 0.27 + 5.0)));
	return vec4(color, max(dark, light) * worn);
}

// 갈라진 땅: 구덩이에서 톱니처럼 뻗는 금과 곁가지. 깊은 속에만 불씨가 살아 천천히 숨 쉬고, 둘레의 흙이 은은히 물든다
vec4 crack(float across_uv, float along, float strength) {
	float y = (across_uv - 0.5) * 1.7;
	float zig = (abs(fract(along * 0.83) - 0.5) - 0.25) * 0.36 + (abs(fract(along * 2.17 + 0.3) - 0.5) - 0.25) * 0.17 + (lattice(vec2(along * 1.1, 4.5)) - 0.5) * 0.34;
	float grit = (lattice(ground * 11.0) - 0.5) * 0.034;
	float open = strength * (0.55 + 0.80 * lattice(vec2(along * 1.7, 9.5)));
	float girth = 0.082 * open;
	float d = abs(y - zig) + grit - girth;
	float cell = floor(along / 1.15);
	float t = fract(along / 1.15);
	float dice = lattice(vec2(cell * 3.0 + 0.5, 21.5));
	float limb = dice > 0.5 ? 1.0 : -1.0;
	float bend = 0.10 * (abs(fract(along * 3.1) - 0.5) - 0.25);
	float twig = 0.046 * open * (1.0 - t);
	d = min(d, abs(y - zig - limb * (t * (0.30 + 0.45 * dice) + bend)) + grit - twig + 0.02 * step(twig, 0.004));
	float hole = 1.0 - smoothstep(-0.010, 0.014, d);
	float deep = smoothstep(0.004, -0.045, d);
	float breath = 0.62 + 0.38 * sin(TIME * 1.3 + along * 1.7);
	float alive = smoothstep(0.34, 0.66, lattice(vec2(along * 0.8 - TIME * 0.10, 2.5))) * breath * smoothstep(0.10, 0.75, strength);
	vec3 pit = mix(vec3(0.0035, 0.0020, 0.0025), mix(vec3(0.34, 0.030, 0.002), vec3(1.05, 0.34, 0.030), deep * alive), deep * (0.25 + 0.75 * alive));
	float rim = (1.0 - hole) * (1.0 - smoothstep(0.014, 0.060, d)) * smoothstep(-0.1, 0.8, dot(across, MOON) * sign(y - zig));
	float halo = exp(-max(d, 0.0) * 7.5) * alive;
	vec3 color = mix(vec3(0.36, 0.062, 0.006), vec3(0.118, 0.088, 0.082), rim);
	color = mix(color, pit, hole);
	return vec4(color, max(hole * 0.95, max(halo * 0.42, rim * 0.40 * strength)));
}

void fragment() {
	bool drawn = kind == 0 || kind == 3;
	vec4 c = kind == 0 ? rut(UV.y, COLOR.a) : kind == 3 ? crack(UV.y, UV.x, COLOR.a) : LINEAR4(texture(paint, vec2(UV.x, clamp(UV.y, 0.01, 0.99))));
	float crumble = 0.65 * lattice(ground * 1.7) + 0.35 * lattice(ground * 5.3 + 9.0);
	float shape = drawn ? c.a : c.a * smoothstep(crumble * 0.80, crumble * 0.80 + 0.20, COLOR.a);
	if (shape < 0.01) { discard; }
	vec3 color = c.rgb;
	if (kind == 1) {
		// 둑의 흙과 삼은 나뭇가지는 달빛에 드러나고, 바닥은 어둠에 잠긴다
		float lum = max(dot(c.rgb, vec3(0.3, 0.59, 0.11)), 0.0005);
		float seen = 0.128 * (1.0 - exp(-lum * 23.0)) * smoothstep(0.003, 0.022, lum);
		color = mix(vec3(lum), c.rgb, 0.8) * vec3(1.02, 0.90, 0.88) * (seen / lum + 0.35);
	} else if (kind == 2) {
		color = c.rgb * vec3(1.25, 1.12, 1.12);
	}
	ALBEDO = color;
	ALPHA = clamp(shape, 0.0, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
