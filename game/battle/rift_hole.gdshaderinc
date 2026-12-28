// 시공의 틈의 구멍 모양 (rift_view · rift_pane): 판의 가운데가 0, 가장자리가 1. 원화의 조각들이 두른 아몬드 모양과 같다 (tools/art/gen_rift.py)
const vec2 HOLE = vec2(0.43, 0.95);
// 처음 뚫리는 높이 (문지기의 가슴께)
const float HEART = -0.08;

float hole_width(float y) {
	return HOLE.x * pow(max(0.0, 1.0 - (y * y) / (HOLE.y * HOLE.y)), 0.75);
}

// 그 높이의 구멍이 벌어진 몫. open = 열린 시간의 몫(0 ~ 1): 가운데에서 위아래로 가늘고 긴 틈이 단숨에 찢어진 다음 벌어지며, 조금 넘쳤다 되돌아온다. late = 그만큼 늦게
float torn(float open, float y, float late) {
	float slit = clamp((open - abs(y - HEART) * 0.09 - late) / 0.05, 0.0, 1.0);
	float u = clamp((open - 0.06 - abs(y - HEART) * 0.26 - late) / 0.50, 0.0, 1.0) - 1.0;
	return max(0.11 * slit, 1.0 + 2.3 * u * u * u + 1.3 * u * u);
}

// 큰 수를 곱하는 난수(sin × 43758)는 소수 오차까지 키워 이웃 마디의 값이 어긋난다 (가장자리가 가로로 끊김). 오차에 둔한 식을 쓴다
float hash(float n) {
	float h = fract(n * 0.1031 + 0.137);
	h *= h + 33.33;
	return fract(h * (h + h));
}

// 꺾인 선: 마디마다 다른 쪽으로 기울어 유리처럼 찢긴다
float tear(float y, float knots, float salt) {
	float k = (y + 2.0) * knots;
	return mix(hash(floor(k) + salt), hash(floor(k) + 1.0 + salt), fract(k)) - 0.5;
}
