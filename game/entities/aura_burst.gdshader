// 강화한 무기의 타격 (aura_burst.gd): 맞은 자리에서 무기 색의 불꽃이 터져 오르고 불똥이 튄다
// COLOR = 무기의 빛 (선형) + 크기의 절반, INSTANCE_CUSTOM = (화면으로 튀는 쪽 x, 안 씀, 나이 0 ~ 1, 씨앗)
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/aura_light.gdshaderinc"

varying flat vec4 run;

void vertex() {
	run = INSTANCE_CUSTOM;
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	POSITION = PROJECTION_MATRIX * vec4(center - normalize(center) * 2.2 + vec3(VERTEX.xy * (run.z < 1.0 ? COLOR.a * 4.0 : 0.0), 0.0), 1.0);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0);
	float age = run.z;
	float out_run = age * (2.0 - age);
	vec3 tone = COLOR.rgb;
	vec3 deep = tone * tone * 1.15 + tone * 0.12;
	// 터져 오르는 불길: 흰 심지 → 무기 색 → 짙은 끝자락. 끝자락이 뒤를 가려 어떤 마물 위에서도 불로 보인다
	vec2 q = p - vec2(run.x * 0.20, 0.30) * out_run;
	float torn = aura_mist(q * 3.1 + vec2(run.w * 31.0, -age * 3.0)) * 0.46 + aura_mist(q * 7.6 + vec2(run.w * 17.0, -age * 5.5)) * 0.34 + aura_mist(q * 17.0 + vec2(run.w * 7.0, -age * 9.0)) * 0.20;
	float f = 1.0 - length(q * vec2(1.10, 0.90)) / (0.30 + 0.48 * out_run) + (torn - 0.5) * 2.1 - age * 0.55 - age * age * 0.7;
	f -= (1.0 - smoothstep(0.05, 0.62 * out_run + 0.02, length(q))) * smoothstep(0.10, 0.34, age) * 1.25;
	float fire = smoothstep(0.0, 0.42, f);
	float heat = clamp(f * 1.25 - age * 0.75, 0.0, 1.0);
	vec3 sum = mix(mix(deep * 0.55, tone * 1.5, smoothstep(0.02, 0.42, heat)), vec3(1.30, 1.10, 0.74), smoothstep(0.70, 1.0, heat) * (1.0 - smoothstep(0.06, 0.24, age))) * fire;
	// 닿은 순간의 빛
	float hit = exp(-age * age * 60.0);
	sum += mix(tone, vec3(1.0), 0.7) * (exp(-dot(p, p) * 34.0) * 0.55 + exp(-p.y * p.y * 900.0 - p.x * p.x * 5.0) * 0.9) * hit;
	// 불똥: 부채꼴로 튀어 올랐다 떨어진다
	for (int i = 0; i < 9; i++) {
		float own = aura_rand(float(i) + run.w * 57.0);
		float two = aura_rand(float(i) * 3.7 + run.w * 23.0);
		vec2 go = vec2((own - 0.5) * 1.9 + run.x * 0.55, 0.45 + 0.85 * two);
		vec2 at = go * out_run * 0.80 - vec2(0.0, 0.75) * age * age;
		vec2 way = normalize(go * (2.0 - 2.0 * age) * 0.80 - vec2(0.0, 1.5) * age);
		vec2 d = p - at;
		float along = dot(d, way);
		float across = dot(d, vec2(-way.y, way.x));
		sum += mix(tone, vec3(1.0, 0.96, 0.86), 0.55 * (1.0 - age)) * exp(-along * along * 260.0 - across * across * 5200.0) * (1.0 - smoothstep(0.45 + 0.4 * own, 1.0, age)) * 2.6;
	}
	float edge = 1.0 - smoothstep(0.80, 1.0, max(abs(p.x), abs(p.y)));
	ALBEDO = sum * edge;
	ALPHA = fire * 0.62 * edge;
	ALBEDO = TO_SCREEN(ALBEDO);
}
