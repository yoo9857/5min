shader_type canvas_item;
render_mode unshaded;

// 스페셜 스킬 (SpecialSkillView). 그림을 원으로 오리고, 준비되면 빛이 훑고 테 안쪽이 숨 쉬듯 빛나며 작은 별빛이 테를 돈다.
// 쿨타임이면 색을 빼고 남은 만큼 시계 반대로 어둡게 덮는다. 움직임은 전부 TIME 으로 여기서 계산한다 (매 프레임 스크립트 일 없음).
// aura = 그림 뒤에 까는 둥근 빛 (같은 파일, 다른 겹).
uniform bool aura = false;
uniform float radius = 0.4;
uniform vec4 glow : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float remain = 0.0;
uniform float flash = 0.0;
uniform float sweep_period = 3.2;

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	float ready = 1.0 - step(0.0001, remain);
	if (aura) {
		float breathe = 0.72 + 0.28 * sin(TIME * 2.6);
		float fall = 1.0 - smoothstep(0.24, 0.5, r);
		float a = fall * fall * breathe * ready + flash * (1.0 - smoothstep(0.15, 0.5, r));
		COLOR = vec4(glow.rgb, clamp(a, 0.0, 1.0));
	} else {
		vec4 ink = texture(TEXTURE, UV);
		float mask = 1.0 - smoothstep(radius - 0.006, radius, r);
		vec3 col = ink.rgb;
		float t = fract(TIME / sweep_period);
		float band = UV.x + UV.y * 0.62 - mix(-0.5, 2.1, t);
		float shine = (exp(-abs(band) * 16.0) * 0.55 + exp(-abs(band - 0.09) * 60.0) * 0.5) * ready;
		col += mix(glow.rgb, vec3(1.0), 0.55) * shine;
		float rim = exp(-abs(r - radius * 0.97) * 70.0) * (0.55 + 0.45 * sin(TIME * 2.6)) * ready;
		col += glow.rgb * rim * 0.9;
		float orbit = fract(TIME * 0.22) * TAU;
		vec2 star = vec2(sin(orbit), -cos(orbit)) * radius * 0.93;
		float d = length(p - star);
		col += vec3(1.0) * (exp(-d * 120.0) + 0.35 * exp(-d * 30.0)) * ready;
		float gray = dot(col, vec3(0.299, 0.587, 0.114));
		float a01 = fract(atan(p.x, -p.y) / TAU + 1.0);
		float covered = step(1.0 - remain, a01) * (1.0 - ready);
		col = mix(col, vec3(gray) * 0.7, (1.0 - ready) * 0.75);
		col *= 1.0 - covered * 0.5;
		col += glow.rgb * flash * 0.9;
		COLOR = vec4(col, ink.a * mask);
	}
}
