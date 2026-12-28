// 틈에서 번져 나온 그 시대의 땅 (rift_ground · rift_scar 가 함께 쓴다): 그림의 알파 = 땅이 바뀌는 차례. at = 틈의 밑동이 0 인 자리 / 번지는 땅의 폭
uniform sampler2D grounds : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float view = 0.0;
uniform float grow = 0.0;
uniform float burst = 0.0;

vec4 land(vec2 at) {
	vec2 cell = vec2(mod(view, 3.0), floor(view / 3.0));
	return LINEAR4(texture(grounds, (cell + clamp(at + 0.5, vec2(0.004), vec2(0.996))) / vec2(3.0, 2.0)));
}

// 그 자리가 바뀐 몫. 경계는 넓게 섞인다: 얇게 덮인 곳은 전장의 흙과 불빛이 비쳐 보인다
float settled(float when) {
	return smoothstep(0.0, 0.13, grow - when) * 0.95;
}

// 밤의 전장이라 어둡고, 틈에 가까울수록 그 빛을 받는다
vec3 land_light(vec2 at, vec3 tone) {
	float near = exp(-dot(at, at) * 20.0);
	return vec3(0.175, 0.170, 0.200) + (tone * 0.34 + 0.13) * near + tone * burst * 0.4;
}
