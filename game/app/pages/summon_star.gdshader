shader_type canvas_item;
render_mode unshaded;

// 봉인된 별 결정: 구운 면 방향과 두께로 유리처럼 칠한다. wake 0 = 잠든 검은 결정, 1 = 안에서 빛이 넘친다.
uniform sampler2D poses : filter_linear;
uniform float pose = 0.0;
uniform vec4 tint : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float wake = 0.0;
uniform float beat = 0.0;
uniform float dim = 0.0;
varying vec2 cell;

void vertex() {
	cell = VERTEX + 0.5;
}

vec4 facet(float i) {
	i = mod(i, 16.0);
	return texture(poses, (clamp(cell, 0.004, 0.996) + vec2(mod(i, 4.0), floor(i / 4.0))) / 4.0);
}

vec3 hall(vec3 r) {
	vec3 sky = mix(vec3(0.03, 0.03, 0.08), vec3(0.50, 0.62, 1.0), smoothstep(-0.2, 0.95, -r.y));
	return sky + vec3(1.0, 0.62, 0.30) * smoothstep(0.55, 0.9, abs(r.x)) * 0.5;
}

vec4 paint(vec4 tex) {
	vec3 n = vec3(tex.rg * 2.0 - 1.0, 0.0);
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
	vec3 key = normalize(vec3(-0.45, -0.70, 0.55));
	float rim = pow(1.0 - n.z, 2.5);
	vec2 p = (cell - 0.5) * 2.0;
	vec2 bent = p - n.xy * (0.10 + 0.30 * tex.b);
	float core = exp(-dot(bent, bent) * mix(20.0, 5.0, wake));
	float vein = pow(0.5 + 0.5 * sin(bent.x * 21.0 + bent.y * 13.0 + n.x * 9.0), 6.0) * tex.b;
	vec3 deep = mix(tint.rgb * 0.13, tint.rgb * 0.62, wake);
	vec3 col = deep * (0.45 + 0.9 * max(dot(n, key), 0.0)) + hall(r) * (0.20 + 0.75 * rim);
	col += vec3(1.0) * pow(max(dot(r, key), 0.0), 26.0) * 0.95;
	col *= 1.0 - 0.9 * dim;
	float fire = 0.22 + 0.55 * beat + 1.25 * wake;
	col += tint.rgb * (core * 1.5 + vein * 0.55) * fire;
	col += vec3(1.0, 0.98, 0.9) * core * core * fire * 0.75;
	return vec4(col, tex.a);
}

void fragment() {
	float a = floor(pose);
	vec4 one = paint(facet(a));
	vec4 two = paint(facet(a + 1.0));
	float k = smoothstep(0.0, 1.0, pose - a);
	COLOR = vec4(mix(one.rgb, two.rgb, k), max(one.a * (1.0 - k), two.a * k) + min(one.a, two.a) * min(k, 1.0 - k)) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
