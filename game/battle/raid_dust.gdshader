shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// 발에 고정한 수직 판. 아래 변이 지면에서 시작하므로 카메라를 향한 판이 바닥에 반듯하게 잘리는 일이 없다.
uniform sampler2D lattice : filter_linear, repeat_enable;
uniform float front_pull;
varying vec4 ash;
varying vec4 flow;

void vertex() {
	ash = COLOR;
	flow = INSTANCE_CUSTOM; // 무늬, 수명 진행도, 이동 방향, 처음 열기
	VERTEX.y += 0.5;
	VERTEX.x += flow.z * VERTEX.y * (0.31 - 0.57 * flow.y);
	// 열기의 부호가 앞·뒤를 구분한다. 발 앞의 재는 바닥을 따라 밀지 않고
	// 용의 컷과 함께 시선을 따라 당겨, 첫 순간부터 발톱에 닿게 한다.
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (flow.w > 0.0) {
		eye.xyz -= normalize(eye.xyz) * front_pull;
	}
	flow.w = abs(flow.w);
	POSITION = PROJECTION_MATRIX * eye;
}

float noise_at(vec2 p) {
	vec2 f = fract(p);
	return textureLod(lattice, (floor(p) + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r;
}

void fragment() {
	float age = flow.y;
	float h = 1.0 - UV.y;
	vec2 q = vec2((2.0 * UV.x - 1.0) * flow.z, h);
	// 아래쪽 바람이 재를 바깥으로 쓸고, 높은 곳은 속도가 줄며 뒤로 말린다.
	vec2 p = q * vec2(3.4, 3.1) + flow.x * vec2(194.0, 71.0);
	p -= vec2(age * (2.7 - 4.9 * h), 1.78 * age);
	float roll = noise_at(p);
	float detail = noise_at(p * 2.45 + roll * 1.1);
	float grit = noise_at(p * 6.1 + detail);
	float density = 0.53 * roll + 0.31 * detail + 0.16 * grit;
	vec2 oval = vec2(q.x, (h - 0.34) * 1.44);
	float weight = 1.0 - dot(oval, oval) + (density - 0.53) * 1.95 - age * 0.65;
	float edge = smoothstep(0.0, 0.64, weight);
	float skirt = smoothstep(0.0, 0.21, h) * (1.0 - smoothstep(0.76, 1.0, h));
	skirt *= 1.0 - smoothstep(0.72, 1.0, abs(q.x));
	float light = smoothstep(0.14, 0.79, h + 0.56 * (density - 0.5));
	float heat = flow.w * (1.0 - smoothstep(0.0, 0.50, age));
	vec3 base = mix(vec3(0.055, 0.026, 0.057), ash.rgb, 0.12 + 0.71 * light);
	ALBEDO = base + vec3(0.95, 0.32, 0.061) * heat * (0.15 + 0.78 * (1.0 - edge) + 0.29 * density);
	ALPHA = ash.a * edge * skirt * smoothstep(0.12 + age * 0.25, 0.62, density);
	ALBEDO = TO_SCREEN(ALBEDO);
}
