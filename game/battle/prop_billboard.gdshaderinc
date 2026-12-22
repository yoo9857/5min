// MultiMesh props (trees, rocks, grass, flowers): face the camera like a billboard, keep each instance's scale
// (negative x scale = mirrored), and sway in the wind - the top moves, the base stays planted.
// 숲 소품은 세 번 그린다 (같은 그림): 본 그리기 prop_billboard.gdshader (불투명 · 깊이, 용사 둘레 창 안은 비움)
//   → 아래 그리기 prop_billboard_under.gdshader (#define UNDER, 창 안만, 용사보다 먼저: 깊이를 용사 바로 뒤로 밀어 용사가 그 위에 그려진다)
//   → 덮개 prop_billboard_veil.gdshader (#define VEIL, 창 안만, 용사 다음: 용사가 깊이를 넘은 만큼 0 → 창 불투명도로 덮는다).
// 나무 모양은 용사 때문에 바뀌지 않는다 (2026-12-17: 창 안을 반투명으로만 그렸더니 작은 나무가 통째로 비어 용사가 앞에 선 것처럼 보였다,
// 창이 늦게 열려 나무를 지날 때 용사가 깜빡 사라졌다 — tools/verify/occlusion_sweep).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway = 0.05;
uniform float sway_speed = 1.6;
uniform float alpha_cut = 0.5;
// scene grade so painted props sit in the lit, fogged world instead of glowing on top of it
uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;
uniform vec4 leaf : source_color = vec4(0.5, 0.74, 0.34, 1.0);
uniform float exposure = 1.0;
// 카메라 쪽으로 당기는 거리 (balance visual.billboard_pull) — 용사 · 몬스터 · 타워와 같은 규칙이라야 앞뒤가 밑동 자리대로 가려진다
uniform float pull = 0.0;
// 숲 소품(나무 · 바위 · 덤불)만: 용사가 뒤에 있으면 투시 창 (hero_reveal.gdshaderinc)
uniform bool can_reveal = false;
uniform bool crown = false;
uniform bool lily = false;
uniform bool frost = false;
varying flat float variant_id;
// 소품 판의 긴 변 (월드, 크기 1 기준) — 창 그리기가 멀리 있는 소품을 정점 단계에서 건너뛰는 데 쓴다
uniform float quad_size = 4.0;
varying float patch;
varying float sunlight;
// 이 소품이 용사 창에 닿을 수 있나 (1/0) · 용사 몸 가운데(뷰 공간) — 정점에서 한 번만 정한다
varying flat float veil_near;
varying flat vec3 veil_hero;

#include "res://game/entities/hero_reveal.gdshaderinc"

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz) * sign(MODEL_MATRIX[0].x);
	float sy = length(MODEL_MATRIX[1].xyz);
	float top = 1.0 - UV.y;
	float phase = origin.x * 0.37 + origin.z * 0.23;
	patch = 0.5 + 0.5 * sin(phase + 2.8 * sin(origin.z * 0.4));
	float individual = fract(sin(dot(origin.xz, vec2(3.13,17.41))) * 1431.712);
	variant_id = individual;
	if (lily) {
		origin.y += 0.018*sin(TIME*1.81+phase);
		VERTEX.y += (UV.x-0.5)*0.039*cos(TIME*1.35+phase);
	}
	float west = 0.5 - (UV.x - 0.5) * sign(sx);
	sunlight = top * 0.77 + west * 0.36 + (individual - 0.5) * 0.14;
	float wind = sin(TIME * sway_speed + phase) * 0.62 + sin(TIME * sway_speed * 2.3 + phase * 1.7 + individual) * 0.18;
	if (crown) {
		float flutter = sin(TIME * 2.23 + phase + 4.7 * west + individual * 5.0);
		VERTEX.y += flutter * top * top * 0.028;
		wind += flutter * 0.21;
	}
	VERTEX.x += wind * sway * top * top * sign(sx) / max(abs(sx), 0.001);
	vec3 base = origin;
	origin += normalize(INV_VIEW_MATRIX[3].xyz - origin) * pull;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx, INV_VIEW_MATRIX[1] * sy, INV_VIEW_MATRIX[2], vec4(origin, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	veil_near = (can_reveal && !hero_veil_far(base, quad_size * max(abs(sx), sy))) ? 1.0 : 0.0;
	veil_hero = hero_veil_view(VIEW_MATRIX);
#if defined(VEIL) || defined(UNDER)
	// 용사 창이 닿지 않는 소품은 화면 밖 한 점으로 모아 조각을 만들지 않는다
	if (veil_near < 0.5) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
#endif
}

void fragment() {
	float veil = veil_near > 0.5 ? hero_veil_d(VERTEX, veil_hero) : 2.0;
#if defined(VEIL) || defined(UNDER)
	// 창 밖은 그림을 읽기 전에 버린다 (이 두 번은 용사 둘레만 그린다)
	if (veil >= 1.0) {
		discard;
	}
#endif
	vec4 c = texture(albedo_tex, UV);
	if (lily) {
		if (variant_id<0.53) {
			// A flat, notched pad opens between fully flowering stems.
			vec2 p = (UV-vec2(0.50,0.742))*vec2(2.33,4.39);
			float angle = atan(p.y,p.x)+variant_id*9.0;
			float notch = (1.0-smoothstep(0.0,0.28,abs(mod(angle-2.70+PI,TAU)-PI)))*0.82;
			float edge = length(p)+notch+0.032*cos(5.0*angle);
			if (edge>1.0) {discard;}
			float vein = smoothstep(0.89,1.0,cos(angle*9.0));
			c.a = 1.0;
			c.rgb = mix(vec3(0.028,0.103,0.013),vec3(0.27,0.48,0.05),0.48-0.26*p.x-0.23*p.y+0.12*vein);
			c.rgb *= 1.0-0.74*smoothstep(0.88,0.97,edge);
		} else if (variant_id>0.81 && c.r>1.21*c.g) {
			c.rgb = mix(c.rgb,vec3(1.01,0.89,0.58)*c.r,0.75);
		}
	}
#if defined(VEIL)
	if (c.a < alpha_cut) {
		discard;
	}
	ALPHA = hero_veil_alpha(veil) * hero_veil_behind(VERTEX, veil_hero);
	if (ALPHA < 0.004) {
		discard;
	}
#elif defined(UNDER)
	// 본 그리기와 같은 모양(알파 컷 · 불투명)으로 창 안을 채운다 — 창 가장자리에 이음매가 없다
	if (c.a < alpha_cut) {
		discard;
	}
	ALPHA = 1.0;
	DEPTH = hero_under_depth(VERTEX, veil_hero, PROJECTION_MATRIX);
#else
	if (veil < 1.0) {
		discard;
	}
	// Leaf edges: alpha scissor, but with MSAA on (RenderScale, balance render.msaa_3d) the edge becomes alpha-to-coverage.
	// A hard cut alone made far trees sparkle as the camera moved: the mipped alpha sits near the cut and pixels flip.
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));
#endif
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float greens = smoothstep(0.02, 0.18, c.g - c.b) * smoothstep(-0.09, 0.075, c.g - 0.78 * c.r);
	vec3 foliage = l * 2.68 * leaf.rgb * mix(vec3(0.65,0.91,1.25), vec3(1.16,1.01,0.80), patch);
	vec3 paint = mix(mix(vec3(l), c.rgb, saturation), foliage, 0.68 * greens);
	float sun = smoothstep(0.04, 0.98, sunlight);
	vec3 light_color = mix(vec3(0.56,0.70,0.84), vec3(1.13,1.07,0.94), sun);
	paint += vec3(0.005,0.013,0.016) * (1.0 - sun);
	paint += vec3(0.074,0.047,0.007) * greens * sun * smoothstep(0.27,0.73,l);
	if (frost) {
		// The same coverage in solid, under and veil passes keeps the canopy
		// continuous as a hero walks behind a snow-laden tree.
		float crown_mask = crown ? 1.0 - smoothstep(0.52,0.95,UV.y) : 0.55;
		float cap = smoothstep(0.09,0.40,l + 0.12 * crown_mask - 0.10 * UV.y);
		vec3 cold = mix(c.rgb * vec3(0.67,0.72,0.89),vec3(0.19,0.57,0.91) * l,0.40 + 0.58 * greens);
		vec3 fluff = mix(vec3(0.30,0.54,0.84),vec3(1.02,1.07,1.12),smoothstep(0.10,0.56,l));
		paint = mix(cold,fluff,cap * (0.75 + 0.24 * crown_mask));
		light_color = mix(vec3(0.53,0.70,1.01),vec3(1.07,1.04,1.05),sun);
	}
	ALBEDO = paint * tint * exposure * light_color;
}
