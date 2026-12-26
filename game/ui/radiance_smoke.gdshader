// 불이 꺼진 자리에서 피어오르는 연기 (art/fx/fire_smoke.png, tools/art/bake_smoke.py · 자리는 radiance_smoke.gd). 그늘은 방의 어둠과 같은 보랏빛, 밑은 불빛을 받는다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform float smoke_frames = 32.0;
uniform vec3 smoke_fire : source_color = vec3(1.0, 0.55, 0.22);
uniform vec3 smoke_dusk = vec3(0.265, 0.205, 0.290); // 그늘
uniform vec3 smoke_pale = vec3(0.60, 0.48, 0.48); // 밝은 데
uniform float smoke_lit = 0.0; // 밑에서 받는 빛 (마법진)

varying vec4 dose; // r = 일생의 어디, g = 닿는 불빛, a = 짙기

void vertex() {
	dose = COLOR;
}

vec2 smoke_spot(vec2 uv, float index) {
	return vec2(uv.x, (floor(index * 0.5) + clamp(uv.y, 0.006, 0.994)) / (smoke_frames * 0.5));
}

vec2 smoke_pick(vec4 cell, float index) {
	return mod(index, 2.0) < 0.5 ? cell.rg : cell.ba;
}

void fragment() {
	float frame = dose.r * (smoke_frames - 1.001);
	float index = floor(frame);
	vec2 now = smoke_pick(texture(TEXTURE, smoke_spot(UV, index)), index);
	vec2 then = smoke_pick(texture(TEXTURE, smoke_spot(UV, index + 1.0)), index + 1.0);
	vec2 puff = mix(now, then, fract(frame));
	// 다 부푼 뭉치가 그림의 끝에 닿아도 네모나게 잘리지 않는다
	vec2 rim = smoothstep(vec2(0.0), vec2(0.12), min(UV, 1.0 - UV));
	float body = puff.r * dose.a * rim.x * rim.y;
	vec3 shade = mix(smoke_dusk, smoke_pale, smoothstep(0.05, 0.70, puff.g));
	shade += smoke_fire * (pow(puff.g, 1.4) * dose.g + smoke_lit * (0.18 + 0.82 * puff.g));
	// 밝아도 제 빛깔을 지킨다: 빨강만 먼저 꽉 차면 가장자리가 푸르스름해진다
	shade /= max(1.0, max(shade.r, max(shade.g, shade.b)));
	COLOR = vec4(shade * body, body);
}
