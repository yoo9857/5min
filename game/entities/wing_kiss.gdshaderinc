// 날개의 빛이 용사에게 닿은 모습 (WingKiss): 날개는 몸 뒤에 있으므로 빛이 몸을 감싸고 넘어와 윤곽에 맺히고, 날개뼈 둘레를 금빛으로 물들인다.
// 전투(3D)와 로비(2D)가 같은 식을 쓴다. 단위는 그림이 놓인 자리의 길이, lamp = 날개뼈
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0); // 시트에서 이 장이 차지한 칸
uniform vec2 per = vec2(1.0); // 길이 1 이 시트에서 얼마인가 (뒤집힌 그림은 음수)
uniform vec2 lamp[2];
uniform float tall = 1.0; // 용사의 키
uniform float power = 0.0;
uniform float rear = 0.0; // 1 = 등이 보인다: 등은 물들지만, 앞모습의 얼굴 · 가슴은 물들지 않는다
uniform float ahead = 0.0; // 보는 쪽 (-1 왼쪽 ~ 1 오른쪽): 옆모습에서는 날개가 있는 등 쪽 가장자리만 빛난다
uniform vec4 glow = vec4(1.0);
uniform vec4 hot = vec4(1.0);

varying vec2 kiss_at;

// 이 장의 칸 안이면 1, 옆 장이면 0
float kiss_inside(vec2 p) {
	vec2 inset = min(p - cell.xy, cell.xy + cell.zw - p);
	return step(0.0, min(inset.x, inset.y));
}

// 등불 i 에서 바깥으로 조금(xy = 가는 테), 더 멀리(zw = 넓은 테) 간 자리. 그림은 부르는 쪽이 읽는다 (lint shader-texture-arg)
vec4 kiss_spots(int i, vec2 uv) {
	vec2 to = lamp[i] - kiss_at;
	vec2 way = to / max(length(to), 0.0001) * per * tall;
	return vec4(uv - way * 0.016, uv - way * 0.050);
}

// 등불 i 가 더할 빛 (rgb). ink = 이 자리의 그림, thin · wide = kiss_spots 의 두 자리에 있는 그림의 불투명도
vec3 kiss_light(int i, vec4 ink, vec4 spots, float thin, float wide) {
	vec2 to = lamp[i] - kiss_at;
	float far = length(to) / tall;
	float near = exp(-far * far * 10.0);
	vec2 dir = to / max(length(to), 0.0001);
	float behind = mix(1.0, smoothstep(-0.1, 0.6, dir.x * sign(ahead)), smoothstep(0.35, 0.9, abs(ahead)));
	// 가는 테와 넓은 테: 빛에서 바깥으로 조금 가면 그림 밖인 곳
	thin = 1.0 - thin * kiss_inside(spots.xy);
	wide = 1.0 - wide * kiss_inside(spots.zw);
	return ((hot.rgb * thin * 0.55 + glow.rgb * wide * 0.42) * behind + ink.rgb * glow.rgb * mix(0.05, 0.30, rear)) * near * ink.a * power;
}
