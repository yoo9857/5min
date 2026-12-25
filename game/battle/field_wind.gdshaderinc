// 전장을 훑고 지나가는 돌풍 (war_wind.gd 가 매 프레임 알린다). field_wind = (앞머리의 자리, 세기 0 ~ 1, 띠의 길이, 지금까지 불티를 날린 거리).
// 바람이 없는 전장에서는 세기와 거리가 0 이라 아무것도 바뀌지 않는다. gust_at = 이 땅이 지금 맞는 바람 (war_wind.gd 의 felt 와 같은 식)
global uniform vec4 field_wind;

float gust_at(vec2 ground) {
	float past = field_wind.x - dot(ground, vec2(0.95, 0.31));
	return field_wind.y * smoothstep(0.0, field_wind.z * 0.16, past) * (1.0 - smoothstep(field_wind.z * 0.35, field_wind.z, past));
}
