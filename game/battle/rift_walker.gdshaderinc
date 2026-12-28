// 틈 속을 걸어 나오는 문지기 (rift_view = 틈 안에 있을 때, rift_walker = 문턱을 넘어 유리 조각보다 앞에 설 때).
// 문턱에 닿으면(walk 1) 진짜 문지기(Monster)와 키 · 발 자리 · 색이 똑같아 그대로 몸이 된다 (night_rift.gd walk_out)
uniform sampler2D walker : source_color, filter_linear_mipmap, repeat_disable;
// 걸어온 몫 (0 = 없음, 1 = 문턱)
uniform float walk = 0.0;
// 그림의 자리 (시작 uv · 크기 uv), 발에서 잰 그림의 한가운데 · 크기(칸), 물든 색
uniform vec4 walker_cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 walker_box = vec4(0.0, 1.6, 3.0, 3.2);
uniform vec4 walker_tone : source_color = vec4(1.0);

// 유리 조각보다 앞으로 나온 몫
float stepped_out() {
	return smoothstep(0.50, 0.72, walk);
}

// here = 틈의 발밑에서 잰 자리(칸). 빛을 등진 그림자가 가까워질수록 제 색을 드러낸다. a = 몸이 있는 몫
vec4 walker_at(vec2 here, vec3 glow) {
	float near = pow(walk, 1.6);
	vec2 q = (here - vec2(0.0, mix(2.75, 0.0, near))) / mix(0.12, 1.0, near) - walker_box.xy;
	q = vec2(q.x, -q.y) / walker_box.zw + 0.5;
	vec2 seen = step(vec2(0.0), q) * step(q, vec2(1.0));
	vec4 art = LINEAR4(textureLod(walker, walker_cell.xy + clamp(q, vec2(0.004), vec2(0.996)) * walker_cell.zw, 0.0));
	// 등 뒤의 빛이 어깨와 옆구리를 두른다
	float thin = 1.0;
	for (float k = -1.0; k < 1.5; k += 1.0) {
		vec2 beside = clamp(q + vec2(k * 0.020, -0.026 + 0.018 * abs(k)), vec2(0.004), vec2(0.996));
		thin = min(thin, LINEAR4(textureLod(walker, walker_cell.xy + beside * walker_cell.zw, 1.0)).a);
	}
	vec3 own = art.rgb * LINEAR4(walker_tone).rgb;
	vec3 shade = own * (0.10 + 0.25 * glow) + glow * 0.03 + (glow * 1.4 + 0.25) * smoothstep(0.75, 0.15, thin);
	shade = mix(shade, own, smoothstep(0.35, 0.98, walk));
	return vec4(shade, smoothstep(0.30, 0.65, art.a) * seen.x * seen.y * smoothstep(0.0, 0.12, walk));
}
