// 물리로 구운 불의 띠(art/fx/fire_*.png = 열의 세기만. 칸은 위에서 아래로, 한 칸의 r · g · b · a 에 네 장)의 열을 한 장에 녹인다 (radiance_blaze.gd). 색은 다 녹은 뒤에 한 번만 준다 (radiance_melt).
// 두 장 사이는 불이 오르는 빠르기만큼 (위로 갈수록 빠르다) 밀어 섞는다 → 24장짜리 불이 60장처럼 매끄럽다. 식으면 옅어지는 것이 아니라 가장자리부터 졸아들며 찢어진다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

const float FLAME_BRUSH = 1.7; // 붓의 굵기: 실오라기 같은 결을 뭉갠다

uniform float flame_count = 24.0; // 장 수
uniform float flame_root = 0.95; // 칸에서 뿌리의 자리 (위 = 0)
uniform vec2 flame_rise = vec2(0.05, 0.12); // 한 장에 오르는 만큼: 뿌리에서, 높이 1 마다 더 (칸의 높이의 몫)
uniform float flame_bite = 1.0; // 뜨거운 결과 식은 결의 차이

varying vec4 dose; // 몇째 장인가 (전체의 몫) · 열(0.5 = 그대로) · 식은 만큼 · 보이는 몫

void vertex() {
	dose = COLOR;
}

float flame_pick(vec4 four, float index) {
	return dot(four, vec4(equal(vec4(mod(index, 4.0)), vec4(0.0, 1.0, 2.0, 3.0))));
}

vec2 flame_spot(float x, float y, float index) {
	return vec2(x, (floor(index * 0.25) + clamp(y, 0.008, 0.992)) / (flame_count * 0.25));
}

void fragment() {
	float frame = dose.r * flame_count + 0.0005;
	float index = mod(floor(frame), flame_count);
	float next = mod(index + 1.0, flame_count);
	float share = fract(frame);
	float y = UV.y * flame_root;
	float high = flame_root - y;
	float rise = flame_rise.x + flame_rise.y * high;
	vec2 dx = dFdx(UV) * vec2(1.0, flame_root * 4.0 / flame_count) * FLAME_BRUSH;
	vec2 dy = dFdy(UV) * vec2(1.0, flame_root * 4.0 / flame_count) * FLAME_BRUSH;
	float now = flame_pick(textureGrad(TEXTURE, flame_spot(UV.x, y + rise * share, index), dx, dy), index);
	float then = flame_pick(textureGrad(TEXTURE, flame_spot(UV.x, y - rise * (1.0 - share), next), dx, dy), next);
	float fade = dose.b * 1.25 + 0.9 * (1.0 - smoothstep(0.0, 0.16, y));
	float heat = mix(now, then, share) * 1.2;
	heat = (heat - (0.62 - 0.62 / flame_bite) * smoothstep(0.0, 0.5, heat)) * flame_bite * dose.g * 2.0 - fade;
	float air = flame_pick(textureLod(TEXTURE, flame_spot(UV.x, y, index), 4.0), index) * 1.2 * dose.g * 2.0 - fade * 0.8;
	// 꺼져 가는 불은 땅에서 떨어지며 밑동부터 흩어진다: 그대로 두면 일자로 잘린 것처럼 보인다
	float foot = smoothstep(0.0, 0.065 + 0.42 * smoothstep(0.25, 0.80, dose.b), high + 0.05 * (heat - 0.5));
	float body = (1.0 - exp(-0.95 * max(heat, 0.0) * foot)) * dose.a;
	float haze = smoothstep(-0.05, 0.70, air) * smoothstep(0.0, 0.12, high) * dose.a;
	// 겹친 불은 더 뜨거워질 뿐 1 을 넘지 않는다: 1 - (1 - a)(1 - b)
	COLOR = vec4(body, haze * 0.75, 0.0, max(body, haze * 0.35));
}
