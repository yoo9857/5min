shader_type canvas_item;
render_mode unshaded;

// 쇠사슬 고리: 구운 면 방향(poses)에 고리가 도는 만큼을 더해 금속을 칠한다. 성소의 빛 + 별빛(star, glow).
uniform sampler2D poses : filter_linear;
uniform vec2 star;
uniform vec4 glow : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float power = 0.3;
uniform float dim = 0.0;
varying vec4 turn;
varying vec2 at;
varying float heat;

void vertex() {
	UV = (VERTEX + 0.5 + floor(INSTANCE_CUSTOM.xy + 0.5)) / vec2(12.0, 2.0);
	heat = INSTANCE_CUSTOM.z;
	turn = vec4(normalize(MODEL_MATRIX[0].xy), normalize(MODEL_MATRIX[1].xy));
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 hall(vec3 r) {
	vec3 sky = mix(vec3(0.05, 0.03, 0.07), vec3(0.34, 0.40, 0.72), smoothstep(-0.35, 0.95, -r.y));
	float candle = smoothstep(0.45, 0.78, abs(r.x)) * (1.0 - smoothstep(0.80, 1.0, abs(r.x)));
	return sky + vec3(1.0, 0.52, 0.18) * candle * 0.75;
}

void fragment() {
	vec4 tex = texture(poses, UV);
	vec2 flat_n = tex.rg * 2.0 - 1.0;
	vec3 n = vec3(turn.xy * flat_n.x + turn.zw * flat_n.y, 0.0);
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
	vec3 key = normalize(vec3(-0.42, -0.72, 0.55));
	float lit = max(dot(n, key), 0.0);
	vec3 gold = vec3(1.0, 0.66, 0.25);
	vec3 col = gold * (0.13 + 0.80 * lit) + gold * hall(r) * 0.95;
	col += vec3(1.0, 0.93, 0.74) * (pow(max(dot(r, key), 0.0), 22.0) * 1.1 + pow(lit, 40.0) * 0.5);
	col *= 1.0 - dim;
	vec2 d = star - at;
	float near = 1.0 / (1.0 + dot(d, d) / 26000.0);
	vec3 toward = normalize(vec3(d / 170.0, 0.5));
	col += glow.rgb * power * near * (gold * max(dot(n, toward), 0.0) * 1.7 + vec3(pow(max(dot(r, toward), 0.0), 12.0) * 2.2));
	col += vec3(1.0, 0.36, 0.08) * heat * (0.35 + 0.65 * n.z);
	col *= mix(0.35, 1.0, tex.b) * mix(0.10, 1.0, smoothstep(0.10, 0.46, n.z));
	COLOR = vec4(col, tex.a * COLOR.a);
}
