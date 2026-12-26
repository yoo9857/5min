// 신의 축복 3단계: 어둠 속에서 몸을 일으킨 잿불룡 (그물은 radiance_puppet.dragon). 눈이 먼저 켜지고, 아래의 불이 턱 · 가슴 · 날개 안쪽을 비추고, 다리는 어둠에 잠긴다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

uniform float beast_ratio = 0.566; // 그림의 높이 / 너비
uniform float beast_eyes = 0.0; // 눈빛
uniform float beast_show = 0.0; // 몸이 드러난 만큼
uniform float beast_fire = 0.0; // 아래의 불이 비추는 세기
uniform float beast_glare = 1.0;

void fragment() {
	vec4 pic = texture(TEXTURE, UV);
	vec2 q = vec2(UV.x - 0.5, UV.y * beast_ratio);
	float body = pic.a * beast_show * (1.0 - smoothstep(0.70, 0.96, UV.y + 0.10 * aura_mist(q * 14.0 + vec2(0.0, clock * 0.5))));
	vec2 gap = (q - vec2(0.0, 0.78 * beast_ratio)) * vec2(0.85, 1.0);
	float lit = exp(-dot(gap, gap) * 13.0) * (0.10 + 1.05 * beast_fire) * aura_flicker();
	// 불을 바라보는 아래쪽 모서리가 빛난다
	float edge = pow(clamp(pic.a - textureLod(TEXTURE, UV + vec2(0.0, 0.016), 3.5).a, 0.0, 1.0), 1.5);
	vec3 skin = pic.rgb * mix(vec3(0.070, 0.045, 0.085), vec3(1.05, 0.80, 0.60), clamp(lit, 0.0, 1.0));
	skin += vec3(1.0, 0.44, 0.13) * edge * (0.10 + 0.70 * lit);
	vec3 sum = skin * body;
	for (int i = 0; i < 2; i++) {
		vec2 eye = (UV - vec2(i == 0 ? 0.4775 : 0.5250, 0.5460)) * vec2(1.0, 1.45 * beast_ratio);
		eye.y += (i == 0 ? -1.0 : 1.0) * eye.x * 0.45;
		float d = dot(eye, eye);
		sum += mix(vec3(1.0, 0.50, 0.10), vec3(1.0, 0.90, 0.62), clamp(beast_fire, 0.0, 1.0)) * (exp(-d * 42000.0) * 1.5 + exp(-d * 5200.0) * 0.50 + exp(-d * 650.0) * 0.14) * beast_eyes * beast_glare;
	}
	COLOR = vec4(sum, body * 0.98);
}
