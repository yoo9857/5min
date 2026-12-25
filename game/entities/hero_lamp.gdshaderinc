// 오로라를 두른 용사 = 등불 (AuraLight 가 매 프레임 넣는다). 둘레의 나무 · 타워 · 조형물이 그 불빛을 받는다: 제 색에 곱하므로 그림의 결이 남는다.
//   hero_lamp     = (용사 발밑의 월드 xyz, 닿는 거리 — 0 이면 끔),  hero_lamp_hue = 불빛의 색 × 세기 (선형)
// 정점에서 한 번만 정한다: 꺼져 있거나 멀면 0 이라 그림이 한 점도 달라지지 않는다
global uniform vec4 hero_lamp;
global uniform vec3 hero_lamp_hue;

// rgb = 이 물체가 받는 빛, a = 등불이 있는 쪽 (화면 가로 −1 ~ 1)
vec4 lamp_at(vec3 foot, mat4 view_matrix) {
	if (hero_lamp.w <= 0.0) {
		return vec4(0.0);
	}
	vec3 gap = hero_lamp.xyz - foot;
	float near = max(0.0, 1.0 - length(gap.xz) / hero_lamp.w);
	return vec4(hero_lamp_hue * near * near * (3.0 - 2.0 * near), clamp((view_matrix * vec4(gap, 0.0)).x * 1.6, -1.0, 1.0));
}

// spot = 그림 위의 자리 (0 ~ 1, 화면에 보이는 왼쪽 위부터). 등불 쪽과 땅에 가까운 쪽이 더 밝다
vec3 lamp_paint(vec4 lamp, vec2 spot) {
	float side = clamp(0.5 + (spot.x - 0.5) * lamp.a * 2.0, 0.0, 1.0);
	return vec3(1.0) + lamp.rgb * (0.35 + 1.05 * side) * mix(0.40, 1.0, spot.y);
}
