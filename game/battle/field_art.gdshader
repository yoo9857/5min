shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/field_wind.gdshaderinc"

// Coordinates inside each frame, with the painted stonework anchored to the ground.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform int kind;
uniform bool flip;
uniform vec4 sun : source_color;
uniform vec4 shade : source_color;
uniform float power = 1.0;
// 용사가 뒤에 서면 용사 둘레를 촘촘한 점으로 비운다 (3장의 집 · 석상)
uniform bool reveal = false;
// 방의 빛깔 (흰색 = 그대로) · 곁의 등불. 물건이 바닥과 같은 빛 속에 서 있게 한다 (court_dress.gd)
uniform vec4 air : source_color = vec4(1.0);
uniform float fire = 0.0;
#include "res://game/entities/hero_lamp.gdshaderinc"
#include "res://game/entities/hero_reveal.gdshaderinc"
varying vec3 seen;
varying flat vec3 hero_seen;
varying flat vec4 torch_lit;
varying float phase;
varying flat float gale;

void vertex() {
	phase = MODEL_MATRIX[3].x * 0.78 + MODEL_MATRIX[3].z * 0.44;
	gale = gust_at(MODEL_MATRIX[3].xz);
	torch_lit = lamp_at(MODEL_MATRIX[3].xyz, VIEW_MATRIX);
	vec4 center = VIEW_MATRIX * MODEL_MATRIX[3];
	// A shallow view-space inset keeps the painted foot from sinking into the bank.
	vec4 point = center + vec4(VERTEX.xy, 0.0, 0.0);
	point.xyz *= 1.0 - 0.52 / max(1.0, -center.z);
	seen = point.xyz;
	hero_seen = reveal && !hero_veil_far(MODEL_MATRIX[3].xyz, 9.0) ? hero_veil_view(VIEW_MATRIX) : vec3(0.0);
	POSITION = PROJECTION_MATRIX * point;
}

void fragment() {
	vec2 uv = vec2(flip ? 1.0 - UV.x : UV.x, UV.y);
	float t = TIME + phase;
	float breath = 0.5 + 0.5 * sin(t * 2.65);
	if (kind == 15) {
		// Suspend the bell from its beam. Keep the posts and snow cap still.
		vec2 hinge = uv - vec2(0.533,0.402);
		float brass = (1.0-smoothstep(0.12,0.153,abs(hinge.x))) * smoothstep(0.0,0.05,hinge.y) * (1.0-smoothstep(0.204,0.235,hinge.y));
		uv += vec2(-hinge.y,hinge.x) * 0.059 * sin(t*2.6) * brass;
	}
	if (kind == 1) {
		// Lift the suspended gem inside the two gold prongs.
		float gem = 1.0 - smoothstep(0.16, 0.19, abs(uv.x - 0.485) + abs(uv.y - 0.27) * 0.63);
		uv.y += gem * 0.013 * sin(t * 2.1);
	} else if (kind == 4) {
		uv.y += smoothstep(0.52, 0.94, uv.x) * (1.0 - smoothstep(0.16, 0.29, uv.y)) * (0.023 * sin(4.0*t - uv.x*9.0) + gale * 0.028 * sin(11.0*t - uv.x*15.0));
	} else if (kind == 19) {
		// 스러진 이들의 군기만 바람에 펄럭인다
		uv.y += smoothstep(0.50, 0.98, uv.x) * (1.0 - smoothstep(0.50, 0.60, uv.y)) * (0.026 * sin(3.4*t - uv.x*8.0) + gale * 0.030 * sin(11.0*t - uv.x*15.0));
	} else if (kind == 24 || kind == 28) {
		// 천막 꼭대기 · 전리품 더미의 찢긴 깃발
		float cloth = kind == 24 ? smoothstep(0.52, 0.98, uv.x) * (1.0 - smoothstep(0.24, 0.32, uv.y)) : smoothstep(0.42, 0.80, uv.x) * (1.0 - smoothstep(0.34, 0.42, uv.y)) * smoothstep(0.92, 0.80, uv.x);
		uv.y += cloth * (0.022 * sin(4.1*t - uv.x*11.0) + gale * 0.026 * sin(12.0*t - uv.x*19.0));
	} else if (kind == 8) {
		uv.x += (0.004 * sin(t*1.76 + uv.y*7.0) + 0.002 * sin(t*3.5 + uv.x*5.0) - gale * (0.012 + 0.003 * sin(t*9.0 + uv.y*11.0))) * (1.0-smoothstep(0.3,0.62,uv.y));
	}
	vec4 src = LINEAR4(texture(atlas, region.xy + clamp(uv, vec2(0.006), vec2(0.994)) * region.zw, -0.48));
	if (src.a < 0.42) { discard; }
	if (reveal && hero_seen.z < 0.0) {
		float veil = hero_veil_d(seen, hero_seen);
		vec2 grain = mod(FRAGCOORD.xy, 4.0);
		if (veil < 1.0 && fract(dot(floor(grain), vec2(0.375, 0.6875)) + 0.03125) > smoothstep(0.30, 1.0, veil) * 0.82 + 0.14) { discard; }
	}
	vec3 light = mix(vec3(1.0), mix(LINEAR4(shade).rgb, LINEAR4(sun).rgb, 1.0-uv.y), 0.42);
	vec3 ink = src.rgb * light * clamp(power, 0.56, 1.08);
	// Warm autumn foliage distinguishes the whispering elder from the tree on the seal.
	if (kind == 8) {
		float leaves = smoothstep(0.005, 0.09, src.g - 0.80 * src.r) * (1.0 - smoothstep(0.34, 0.57, uv.y));
		vec3 ochre = vec3(1.32 * ink.g, 0.54 * ink.g + 0.2 * ink.r, 0.27 * ink.b);
		ink = mix(ink, ochre, 0.89 * leaves);
	}
	float west = 1.0-UV.x;
	float beam = 0.5+0.5*sin(uv.x*14.0-uv.y*7.0+0.8*sin(t*1.4));
	ink *= (0.77+0.29*west+0.18*west*beam)*(1.0-0.42*smoothstep(0.72,1.0,uv.y));
	if (kind == 1 || kind == 10 || kind == 7) {
		float luminous = kind == 7 ? src.b - src.g : min(src.g,src.b) - src.r;
		float glint = 1.0 - smoothstep(0.008, 0.073, abs(uv.y + 0.28*uv.x - fract(t*0.31)*1.75));
		ink += src.rgb * smoothstep(0.09,0.48,luminous) * (0.37 + 0.45*breath + 1.65*glint);
	} else if (kind == 5 || kind == 6 || kind == 8 || kind == 2) {
		vec2 lamp = kind == 5 ? vec2(0.847,0.35) : vec2(0.79,0.817);
		float glow = kind == 8 ? smoothstep(0.48,0.96,src.g)*src.r : 1.0-smoothstep(0.02,0.22,distance(uv,lamp));
		if (kind == 2) { glow = 0.32 * src.r * smoothstep(0.35, 0.7, src.g); }
		ink += vec3(1.0,0.48,0.095)*glow*(0.44+0.24*breath+0.075*sin(13.0*t));
		if (kind==5 || kind==6) {
			float spill = 1.0-smoothstep(0.13,0.59,distance(uv,lamp));
			ink += vec3(0.54,0.26,0.045)*spill*src.r*(0.73+breath*0.27);
		}
	}
	if (kind >= 17) {
		// 전장의 불빛이 아래에서 올려 비춘다. 봉화대는 숯이 숨 쉬듯 달아오른다
		// 제 불이 있는 것만 불빛에 물든다. 나머지는 달빛 아래 가라앉는다
		bool burning = kind == 17 || kind == 18 || kind == 22 || kind == 23 || kind == 28;
		ink *= burning ? vec3(0.92, 0.88, 1.0) : vec3(0.74, 0.70, 0.84);
		float ember = kind == 22 ? smoothstep(0.35, 0.75, src.r - src.b) * (1.0 - smoothstep(0.24, 0.32, uv.y)) : 0.0;
		ink += src.rgb * vec3(0.62, 0.23, 0.07) * smoothstep(0.35, 1.0, uv.y) * (burning ? 1.0 : 0.22) * (0.52 + 0.16 * sin(t * 6.1) + 0.10 * sin(t * 10.3));
		ink += vec3(1.5, 0.5, 0.08) * ember * (0.7 + 0.4 * breath);
	} else if (kind >= 11) {
		float flame = smoothstep(0.17,0.59,src.r-src.b) * smoothstep(0.21,0.71,src.g);
		float pulse = 0.61 + 0.18 * breath + 0.11 * sin(6.32*t + 0.48*sin(7.1*t));
		float ice = smoothstep(0.15,0.50,src.b-src.r) * smoothstep(0.19,0.66,src.g);
		float sweep = 1.0 - smoothstep(0.0,0.077,abs(uv.y + 0.38*uv.x - (1.85*fract(t*0.18)-0.26)));
		ink += src.rgb * ice * (0.38 + 0.57 * sweep);
		ink += vec3(1.0,0.56,0.12) * pulse * flame * (kind == 12 || kind == 16 ? 0.25 : 0.99);
	}
	if (kind < 0) {
		vec3 room = LINEAR4(air).rgb;
		float dim = 1.0 - dot(room, vec3(0.3, 0.59, 0.11));
		float grey = dot(ink, vec3(0.3, 0.59, 0.11));
		// 어두운 방일수록 빛깔이 가라앉고, 발치는 바닥의 그늘에 잠긴다. 스스로 빛나는 불꽃 · 물 · 버섯은 그대로 둔다
		float own = smoothstep(0.42, 0.80, max(src.r, src.b)) * smoothstep(0.22, 0.60, max(src.r, max(src.g, src.b)) - min(src.r, min(src.g, src.b)));
		vec3 calm = mix(ink, vec3(grey), 0.34 * dim) * room * mix(1.0, 0.90, dim * smoothstep(0.45, 1.0, uv.y));
		ink = mix(calm, ink, own * 0.75) + src.rgb * vec3(1.0, 0.56, 0.22) * fire * 0.62;
	}
	ALBEDO = ink * lamp_paint(torch_lit, UV);
	ALBEDO = TO_SCREEN(ALBEDO);
}
