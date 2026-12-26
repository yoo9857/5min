shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/hero_reveal.gdshaderinc"

// 3장의 석축 (stonework.gd): 벽 앞면 · 윗면 · 길 테두리 · 물가 테두리 · 다리. 그림 띠 한 장을 길이 방향으로 이어 붙인다.
// COLOR.rgb = 정점에 구운 등불의 빛, COLOR.a = 다리 상판의 높이 / 2, UV2.x = 0 눕힌 돌 · 1 벽의 앞면 · 2 다리의 옆면, UV2.y = 앞면의 높이 (0 꼭대기 → 1 바닥) · 다리의 홍예 자리
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float saturation = 1.0;
uniform float power = 1.0;
uniform vec4 damp : source_color = vec4(0.05, 0.42, 0.45, 1.0);
global uniform vec3 scene_sun_dir;
global uniform vec3 scene_sun_light;
global uniform vec3 scene_ambient;
varying vec3 facing;
varying vec3 world;
varying flat vec3 hero;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = NORMAL;
	hero = hero_veil_view(VIEW_MATRIX);
}

void fragment() {
	vec4 src = LINEAR4(texture(paint, UV));
	if (UV2.x < 0.5 && src.a < 0.5) {
		discard;
	}
	// 용사가 벽 뒤에 있으면 용사 둘레의 돌을 촘촘한 점으로 비운다
	float veil = UV2.x > 0.5 || world.y > 0.6 ? hero_veil_d(VERTEX, hero) : 2.0;
	if (veil < 1.0) {
		vec2 dot_at = mod(FRAGCOORD.xy, 4.0);
		float order = fract(dot(floor(dot_at), vec2(0.375, 0.6875)) + 0.03125);
		if (order > smoothstep(0.30, 1.0, veil) * 0.82 + 0.14) {
			discard;
		}
	}
	float l = dot(src.rgb, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(vec3(l), src.rgb, saturation) * LINEAR4(tint).rgb * power;
	vec3 light = scene_ambient + scene_sun_light * max(dot(facing, scene_sun_dir), 0.0);
	if (UV2.x > 1.5) {
		// 홍예: 물빛이 비치는 어두운 아치
		float crown = COLOR.a * 2.0 - 0.16;
		vec2 q = vec2((fract(UV2.y) - 0.5) / 0.36, (world.y + 0.62) / max(0.1, crown + 0.62));
		float mouth = dot(q, q);
		c *= mix(0.72, 1.0, smoothstep(-0.5, 0.3, world.y));
		if (mouth < 1.0) {
			c = mix(LINEAR4(damp).rgb * 0.62, vec3(0.010, 0.040, 0.055), smoothstep(-0.38, 0.35, world.y));
			light = vec3(1.0);
		} else {
			// 홍예를 두른 쐐기돌
			c *= mix(0.42, 1.16, smoothstep(1.0, 1.10, mouth)) * mix(1.0, 0.86, smoothstep(1.34, 1.42, mouth));
		}
	} else if (UV2.x > 0.5) {
		// 꼭대기 돌은 빛을 받고 발치는 어둠에 잠긴다
		light *= mix(1.12, 0.56, smoothstep(0.0, 1.0, UV2.y));
	}
	ALBEDO = c * (light + COLOR.rgb);
	ALBEDO = TO_SCREEN(ALBEDO);
}
