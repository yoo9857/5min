shader_type canvas_item;

// 착지의 한 컷: 배경을 어둡게 누르고, 흰 번쩍임으로 그린 용만 남기고, 닿은 자리에서 흰 선을 쏜다. 정지가 풀릴 때와 포효의 첫 순간에는 화면이 번쩍인다.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float press; // 배경 누르기 (1 = 흰 것만 남는다)
uniform float dim = 1.0; // 누르지 않을 때의 밝기
uniform float lines; // 방사선의 세기
uniform float flash; // 흰 번쩍임
uniform vec2 focus; // 닿은 자리 (칸 안의 px)
uniform vec2 extent; // 칸의 크기 (px)
uniform float reach; // 선이 시작하는 거리 (px)

void fragment() {
	vec3 seen = texture(screen, SCREEN_UV).rgb;
	vec2 from = UV * extent - focus;
	float slot = (atan(from.y, from.x) / 6.2831853 + 0.5) * 26.0;
	float pick = fract(sin(floor(slot) * 91.7) * 43758.5);
	float ray = 1.0 - smoothstep(0.55, 1.0, abs(fract(slot) - 0.5) / (0.02 + 0.06 * pick));
	ray *= smoothstep(reach * (1.0 + 0.5 * pick), reach * (1.25 + 0.5 * pick), length(from));
	float white = smoothstep(0.90, 0.98, min(seen.r, min(seen.g, seen.b))) * press;
	vec3 pressed = mix(seen * vec3(0.20, 0.13, 0.26), vec3(1.0, 0.97, 0.93), white);
	vec3 base = mix(seen * dim, pressed, press);
	COLOR = vec4(base + vec3(ray * lines * (1.0 - white)) + flash, 1.0);
}
