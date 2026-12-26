shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// profile.x: -0.5 낮은 풀 · 0 소품 · 1 나무 · 2 빛의 반대쪽으로 눕는 그림자 (z 짙기, w 불에 떨리는 몫)
varying flat vec4 profile;
// 그늘의 빛깔: 숲은 푸른빛, 전쟁터는 그을음 (prop_shadows.gd)
uniform vec3 tone = vec3(.006,.028,.031);
uniform float weight = 1.0;

void vertex() {
	profile = INSTANCE_CUSTOM;
	if (profile.x > 1.5) {
		VERTEX.x += 0.42;
		VERTEX.x *= 1.0 + 0.06 * profile.w * sin(TIME * 7.3 + profile.y * 30.0);
	}
}

void fragment() {
	vec2 q = UV - .5;
	float tree = step(.5, profile.x);
	float low = 1. - step(-.25, profile.x);
	vec2 axis = q * vec2(1., 1.83);
	float ambient = 1. - smoothstep(.01, .43, length(axis));
	float contact = 1. - smoothstep(.015, .27, length(axis * vec2(1.+.6*tree,1.7)));
	vec2 d = q - vec2(.107,.087)*tree;
	d.x -= d.y * (profile.y - 0.5) * 0.58;
	float penumbra = 1. - smoothstep(.11,.37,length(d*vec2(1.,1.09)));
	float shade = ambient*.29 + contact*.28 + penumbra*tree*.26;
	if (profile.x > 1.5) {
		// 밑동에서 짙고 좁게 시작해 끝으로 갈수록 넓고 옅게 풀린다
		float run = UV.x;
		float side = abs(UV.y - 0.5) / mix(0.30, 0.46, run);
		shade = profile.z * smoothstep(0.0, 0.10, run) * pow(1.0 - run, 0.85) * (1.0 - smoothstep(mix(0.62, 0.15, run), 1.0, side));
	}
	ALBEDO = tone;
	ALPHA = min(shade * weight * (1. - .36*low), .92);
	ALBEDO = TO_SCREEN(ALBEDO);
}
