// 3장의 바닥 (GROUND_COURT): 손으로 그린 잔디 · 판돌을 그대로 보여 준다. 숲의 바닥처럼 색을 다시 입히거나 두 자리를 섞어 찍지 않는다
// (돌 이음매가 겹쳐 유령이 된다). 벽과 물가의 그늘 · 물에서 올라오는 빛은 court_plan.gd 가 잰 거리 그림에서 읽는다.
uniform sampler2D ground_map : hint_default_white, filter_linear, repeat_disable;
uniform vec4 map_frame = vec4(-50.0, -50.0, 100.0, 100.0);
// 물에서 바닥으로 번지는 빛 (던전)
uniform vec4 water_light : source_color = vec4(0.1, 0.75, 0.75, 1.0);
uniform float water_glow = 0.0;
uniform float reach = 4.0;
// 돌과 풀의 명암을 얼마나 또렷하게 (1 = 그림 그대로)
uniform float relief = 1.0;
uniform sampler2D plaza_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// 둥근 광장의 가운데와 반지름 (0 = 없음)
uniform vec3 plaza = vec3(0.0);
uniform vec4 plaza_tint : source_color = vec4(1.0);
// 방바닥의 둥근 문양 (x, z, 반지름)
const int MEDALS = 12;
uniform sampler2D medal_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 medals[MEDALS];
uniform int medal_count = 0;
uniform float medal_power = 1.0;

// x = 물가까지, y = 벽까지, z = 등불의 빛, w = 햇빛
vec4 court_gaps(vec2 p) {
	vec2 at = clamp((p - map_frame.xy) / map_frame.zw, vec2(0.003), vec2(0.997));
	vec4 g = texture(ground_map, at);
	return vec4((g.r * 2.0 - 1.0) * reach, g.g * reach, g.ba);
}

// 물결에 꺾여 모인 빛의 그물
float court_web(vec2 p, float t) {
	float a = noise(p * 0.62 + vec2(t * 0.11, -t * 0.05));
	float b = noise(p * 0.71 + vec2(5.3 - t * 0.07, 2.1 + t * 0.09) + 0.45 * a);
	return 1.0 - smoothstep(0.0, 0.085, abs(a - b));
}

#define COURT_LAYER(I, TEX, W) if (W > 0.02) { vec3 t = LINEAR4(textureGrad(TEX, p / layer_tile[I], dpdx / layer_tile[I], dpdy / layer_tile[I])).rgb; float f = luma(t); t = mix(vec3(f), t, layer_saturation[I]) * layer_tint[I] * mix(1.0, f * 2.1, relief - 1.0); float b = max(W + (f - 0.35) * 0.35, 0.02); b *= b; b *= b; sum += t * b; total += b; }

vec3 court_ground(vec3 world, vec3 normal, vec3 eye) {
	vec2 p = world.xz;
	vec2 dpdx = dFdx(p);
	vec2 dpdy = dFdy(p);
	float broad = noise(p * 0.17 + 11.0);
	float patches = noise(p * 0.55 + 3.0);
	vec2 suv = (p - splat_rect.xy) / splat_rect.zw;
	vec4 sa = texture(splat_a, clamp(suv, 0.0, 1.0));
	vec4 sb = texture(splat_b, clamp(suv, 0.0, 1.0));
	if (suv.x < 0.0 || suv.y < 0.0 || suv.x > 1.0 || suv.y > 1.0) {
		sa = vec4(float(outside_layer == 0), 0.0, 0.0, 0.0);
		sb = vec4(float(outside_layer == 4), 0.0, 0.0, float(outside_layer == 7));
	}
	vec3 sum = vec3(0.0);
	float total = 0.0;
	COURT_LAYER(0, layer_0, sa.r)
	COURT_LAYER(1, layer_1, sa.g)
	COURT_LAYER(2, layer_2, sa.b)
	COURT_LAYER(3, layer_3, sa.a)
	COURT_LAYER(4, layer_4, sb.r)
	COURT_LAYER(5, layer_5, sb.g)
	COURT_LAYER(6, layer_6, sb.b)
	COURT_LAYER(7, layer_7, sb.a)
	vec3 c = sum / max(total, 1e-4);
	if (plaza.z > 0.0) {
		vec2 q = (p - plaza.xy) / plaza.z;
		vec4 paving = LINEAR4(textureGrad(plaza_map, q * 0.5 + 0.5, dpdx / plaza.z * 0.5, dpdy / plaza.z * 0.5));
		float l = luma(paving.rgb);
		c = mix(c, mix(vec3(l), paving.rgb, 0.74) * LINEAR4(plaza_tint).rgb * mix(1.0, l * 2.1, relief - 1.0) * 1.42, step(dot(q, q), 1.0) * step(0.5, paving.a));
	}
	float road = min(1.0, sb.g + sb.b);
	for (int i = 0; i < medal_count; i++) {
		vec2 q = (p - medals[i].xy) / medals[i].z;
		if (dot(q, q) < 1.0) {
			vec4 inlay = LINEAR4(textureGrad(medal_map, q * 0.5 + 0.5, dpdx / medals[i].z * 0.5, dpdy / medals[i].z * 0.5));
			c = mix(c, inlay.rgb * medal_power, inlay.a * (1.0 - road) * smoothstep(1.0, 0.985, dot(q, q)));
		}
	}
	// 넓은 붓자국: 한 장을 되풀이한 티를 지운다
	c *= mix(vec3(0.86, 0.90, 0.98), vec3(1.10, 1.07, 0.98), smoothstep(0.24, 0.76, broad * 0.62 + patches * 0.38)) * mix(1.0, 0.97, road);
	vec4 gap = court_gaps(p);
	// 벽 밑의 그늘과, 왼쪽 위에서 드는 빛에 눕는 벽 그림자
	float foot = 1.0 - smoothstep(0.0, 0.95, gap.y);
	float cast = 1.0 - smoothstep(0.05, 0.75, court_gaps(p + vec2(-0.85, -0.75)).y);
	c *= mix(vec3(1.0), vec3(0.36, 0.42, 0.56), max(foot * 0.72, cast * 0.62));
	// 물가: 섬은 젖은 흙, 던전은 석축 아래로 떨어지는 어둠
	float under = 1.0 - smoothstep(-0.42, -0.12, world.y);
	c *= mix(vec3(1.0), vec3(0.42, 0.62, 0.66), under);
	if (water_glow > 0.0) {
		float near = (1.0 - smoothstep(0.1, 3.4, gap.x)) * step(0.0, gap.x);
		float web = court_web(p * 1.25, TIME * 1.6);
		c += LINEAR4(water_light).rgb * near * water_glow * (0.055 + 0.42 * web * near) * (0.35 + 1.6 * luma(c));
	}
	c += c * (vec3(1.55, 0.66, 0.16) * gap.z * (0.94 + 0.06 * sin(TIME * 5.1 + p.x * 0.6)) + vec3(1.25, 1.0, 0.52) * gap.w);
	return c * scene_light(normalize(mix(normal, vec3(0.0, 1.0, 0.0), 0.35)), eye);
}
