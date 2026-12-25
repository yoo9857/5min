// 타워 몸통 그림 (기본 타워 5종). 세 번 그린다 (같은 그림, 숲 소품과 같은 방식 — prop_billboard.gdshaderinc 맨 위):
// 본 그리기 tower_body.gdshader (깊이 씀, 용사 둘레 창 안은 비움) → 아래 그리기 tower_body_under.gdshader (#define UNDER, 용사보다 먼저 창 안을 채움)
// → 덮개 tower_body_veil.gdshader (#define VEIL, 용사 다음 덮음). TowerFireFx._set_body 가 세 재질에 같은 값을 넣는다.
// 조립형 특별 타워의 부품(tower_part*.gdshader, #define PART)도 같은 세 번 그리기를 쓴다: 자리는 Sprite3D 의 판 그대로, 그림은 부품 한 장.
// The moving cels have different amounts of padding. Use the original 284 x 448
// painting as a common canvas, including during the cannon's 660 px fire cels.
uniform sampler2D sprite_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 grade : source_color = vec4(0.93, 0.91, 0.85, 1.0);
uniform vec4 energy_color : source_color;
uniform int kind;
uniform float height;
uniform float facing = 1.0;
uniform float charge;
uniform float recoil;
uniform float flash;
uniform float glow;
uniform float clock_sec;
uniform float lift_px;
uniform float reload;
uniform vec3 reveal;
varying vec2 px;
// 그려지는 자리(뷰 공간): POSITION 을 직접 쓰므로 fragment 의 VERTEX 와 다르다 → 용사 투시에 쓴다
varying vec3 drawn;
// 이 타워가 용사 창에 닿을 수 있나 (1/0) · 용사 몸 가운데(뷰 공간) — 정점에서 한 번만 정한다 (hero_reveal.gdshaderinc)
varying flat float veil_near;
varying flat vec3 veil_hero;
varying flat float boss_veil_near;
varying flat vec3 veil_boss;
#ifdef VEIL
// Only the duplicate coat drawn over the hero needs a mask. The real leaves cover the tower itself.
uniform vec4 canopy = vec4(0.0);
varying vec2 grove_point;
#endif
// 이보다 옅은 조각(그림 여백 · 가장자리 끝)은 버린다. 광선 투시(reveal)는 0.22 까지만 옅어지므로 남는다
const float DEPTH_CUT = 0.15;

#include "res://game/entities/hero_reveal.gdshaderinc"
#include "res://game/entities/hero_lamp.gdshaderinc"
varying flat vec4 torch_lit;

// 용 투시 (보스 모드): 용 앞의 타워를 용 둘레에서만 옅게 (본 그리기의 ALPHA). boss_reveal = (용 가슴의 월드 xyz, 반지름 — 0 이면 끔)
global uniform vec4 boss_reveal;

bool boss_veil_far(vec3 origin_world, float size) {
	return boss_reveal.w <= 0.0 || distance(origin_world.xz, boss_reveal.xz) > size + boss_reveal.w * 2.0;
}

vec3 boss_veil_view(mat4 view_matrix) {
	return (view_matrix * vec4(boss_reveal.xyz, 1.0)).xyz;
}

float boss_veil_d(vec3 view_pos, vec3 boss) {
	float front = view_pos.z - boss.z;
	if (boss.z >= -0.01 || front <= hero_reveal_shape.y) {
		return 2.0;
	}
	float open = smoothstep(hero_reveal_shape.y, hero_reveal_shape.y + 0.10, front);
	float k = view_pos.z / boss.z;
	return length((view_pos.xy - boss.xy * k) / (vec2(hero_reveal_shape.z, 1.0) * boss_reveal.w * k)) / max(open, 0.001);
}

void vertex() {
	px = vec2(142.0 + sign(VERTEX.x) * 171.0, UV.y * 448.0);
	vec3 foot = MODELVIEW_MATRIX[3].xyz;
#ifdef PART
	vec2 offset = VERTEX.xy * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
#else
	vec2 offset = vec2(px.x - 142.0, 448.0 - px.y) * (height / 448.0);
#endif
	drawn = foot + vec3(offset, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(drawn, 1.0);
	torch_lit = lamp_at(MODEL_MATRIX[3].xyz, VIEW_MATRIX);
	veil_near = hero_veil_far(MODEL_MATRIX[3].xyz, height) ? 0.0 : 1.0;
	veil_hero = hero_veil_view(VIEW_MATRIX);
	boss_veil_near = boss_veil_far(MODEL_MATRIX[3].xyz, height) ? 0.0 : 1.0;
	veil_boss = boss_veil_view(VIEW_MATRIX);
#ifdef VEIL
	if (canopy.w > 0.0) {
		vec3 tree = (VIEW_MATRIX * vec4(canopy.xyz, 1.0)).xyz;
		grove_point = (drawn.xy * (tree.z / min(drawn.z, -0.01)) - tree.xy) / canopy.w;
	} else {
		grove_point = vec2(10.0);
	}
#endif
#if defined(VEIL) || defined(UNDER)
	// 용사 창이 닿지 않는 타워는 화면 밖 한 점으로 모아 조각을 만들지 않는다
	if (veil_near < 0.5) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
#endif
}

float spot(vec2 p, vec2 center, vec2 size) {
	vec2 d = (p - center) / size;
	return max(0.0, 1.0 - dot(d,d));
}

vec4 painted(vec2 p) {
	vec4 c = LINEAR4(texture(sprite_tex, p / vec2(284.0, 448.0)));
	c.a *= step(0.0,p.x) * step(p.x,284.0);
	return c;
}

void fragment() {
	float veil = veil_near > 0.5 ? hero_veil_d(drawn, veil_hero) : 2.0;
#if defined(VEIL) || defined(UNDER)
	// 창 밖은 그림을 읽기 전에 버린다 (이 두 번은 용사 둘레만 그린다)
	if (veil >= 1.0) {
		discard;
	}
#endif
#ifdef PART
	vec4 tex = LINEAR4(texture(sprite_tex, UV));
	tex.a *= COLOR.a;
	// Sprite3D 의 modulate 는 화면 색(sRGB)으로 온다
	ALBEDO = tex.rgb * COLOR.rgb * (COLOR.rgb * (COLOR.rgb * 0.305306011 + 0.682171111) + 0.012522878);
#else
	vec2 p = px;
	float light = 0.0;
	float glint = 0.0;
	float bolt_hide = 0.0;
	if (kind == 0) {
		// The bow sits on the upper platform. The pennant, pillars and foot never move.
		// The near corner is offset from the centre. Map the two spans onto
		// one another where the arms meet the rail, keeping the finial centred.
		float rail = max(226.0, 247.0 - abs(p.x - 120.0)*0.43);
		if (facing < 0.0 && p.y < rail) {
			float span = 1.0 + 0.35 * smoothstep(114.0,174.0,p.y);
			float side = 120.0 - p.x;
			float back = 120.0 + side * (side > 0.0 ? span : 1.0/span);
			float post = smoothstep(218.0,226.0,p.y) * (1.0 - smoothstep(16.0,24.0,abs(side)));
			p.x = mix(back,p.x,post);
		}
		float bow = smoothstep(121.0, 183.0, p.x) * smoothstep(122.0, 150.0, p.y)
			* (1.0 - smoothstep(212.0, 243.0, p.y));
		p += vec2(1.0,0.49) * bow * (charge * 7.0 + recoil * 12.0);
		float string = spot(p,vec2(209.0,195.0),vec2(59.0,32.0));
		p.x += string * (charge * 8.0 - recoil * 4.0);
		float cut = max(0.0,p.x-216.0);
		bolt_hide = reload * smoothstep(221.0,233.0,p.x) * smoothstep(187.0,198.0,p.y)
			* (1.0-smoothstep(206.0+cut*0.55,211.0+cut*0.55,p.y));
		light = spot(p,vec2(221.0,190.0),vec2(83.0,53.0)) * (0.16 * charge + flash * 0.39);
		glint = spot(p,vec2(246.0,209.0),vec2(18.0,12.0)) * charge;
	} else if (kind == 1) {
		// Only the carriage rocks. The parapet hides the bottom of the moving assembly.
		if (facing < 0.0 && p.y < 267.0) { p.x = 284.0 - p.x; }
		float tube = smoothstep(101.0,204.0,p.x) * (1.0 - smoothstep(189.0,220.0,p.y));
		p += tube * vec2(18.0 * recoil, 6.0 * charge + 8.0 * recoil);
		light = spot(p,vec2(227.0,174.0),vec2(93.0,82.0)) * (charge * 0.10 + 0.55 * flash);
		glint = spot(p,vec2(229.0,178.0),vec2(15.0,21.0)) * (charge * 0.55 + flash);
	} else if (kind == 2) {
		// The crystal floats between two stationary gold brackets.
		float gem = (1.0 - smoothstep(31.0,40.0,abs(p.x - 148.0))) * (1.0 - smoothstep(99.0,115.0,p.y));
		p.y += gem * lift_px;
		float facet = spot(p,vec2(147.0,59.0),vec2(42.0,65.0));
		float wave = max(0.0,cos(p.y * 0.033 + clock_sec * 11.0));
		glint = facet * glow * (0.39 + 0.29 * wave);
		light = glow * (0.30 * facet + 0.18 * wave * (1.0 - smoothstep(300.0,375.0,p.y)));
	} else if (kind == 3) {
		float ice = spot(p,vec2(148.0,112.0),vec2(98.0,98.0));
		p.y += lift_px * ice * (1.0 - smoothstep(12.0,51.0,abs(p.x - 148.0)));
		float band = 1.0 - smoothstep(0.0,21.0,abs(p.y + 0.51*p.x - (309.0 - 194.0*charge)));
		glint = ice * (0.73*flash + band*charge);
		light = glow * (0.43*ice + 0.18*spot(p,vec2(148.0,204.0),vec2(103.0,75.0)));
	} else {
		float water = spot(p,vec2(166.0,297.0),vec2(58.0,112.0));
		float streak = sin(p.y * 0.115 - clock_sec * 10.0 + p.x * 0.04);
		p.x += water * streak * (1.0 + glow*2.0);
		glint = spot(p,vec2(150.0,162.0),vec2(39.0,31.0))*glow * 0.72;
		light = water * (0.42 + 0.14*streak) * (0.16 + glow);
	}
	vec4 tex = painted(p);
	tex.a *= 1.0 - bolt_hide;
	if (tex.a < 0.035) { discard; }
	vec3 c = tex.rgb * LINEAR4(grade).rgb;
	float value = max(max(c.r,c.g),c.b);
	float ink = smoothstep(0.035,0.29,value);
	// Shaded stone at grass level, warm sun on the upper edges.
	float base = smoothstep(357.0,444.0,p.y);
	c *= mix(vec3(1.01,1.0,0.98),vec3(0.70,0.77,0.64),base);
	c += vec3(0.016,0.028,0.005) * base * ink;
	float pigment = 1.0;
	if (kind == 2) { pigment = smoothstep(0.03,0.35,c.r - c.g); }
	if (kind == 3) { pigment = smoothstep(0.02,0.26,c.b - c.r); }
	if (kind == 4) { pigment = smoothstep(0.04,0.36,c.g - c.r); }
	c += LINEAR4(energy_color).rgb * light * ink * (0.16 + 0.84*pigment);
	c += mix(LINEAR4(energy_color).rgb,vec3(1.0,0.96,0.83),0.60) * glint * (kind == 1 ? 1.0 : ink);
	ALBEDO = c;
	if (reveal.z > 0.0) {
		vec2 local = vec2(px.x-142.0,448.0-px.y)/448.0;
		vec2 d = (local - reveal.xy) * vec2(1.24,1.0);
		tex.a *= 1.0 - 0.78*reveal.z*(1.0-smoothstep(0.09,0.38,length(d)));
	}
#endif
#if defined(VEIL)
	if (tex.a < DEPTH_CUT) {
		discard;
	}
	ALPHA = tex.a * hero_veil_alpha(veil) * hero_veil_behind(drawn, veil_hero);
	if (canopy.w > 0.0) {
		float crown = length((grove_point - vec2(0.0, 2.75)) / vec2(2.8, 2.05));
		ALPHA *= smoothstep(0.94, 1.08, crown);
	}
	if (ALPHA < 0.004) {
		discard;
	}
#elif defined(UNDER)
	// 본 그리기와 같은 모양으로 창 안을 채우되 깊이는 용사 바로 뒤로 (hero_under_depth) — 용사가 그 위에 그려진다
	if (tex.a < DEPTH_CUT) {
		discard;
	}
	ALPHA = tex.a;
	DEPTH = hero_under_depth(drawn, veil_hero, PROJECTION_MATRIX);
#else
	if (tex.a < DEPTH_CUT || veil < 1.0) {
		discard;
	}
	ALPHA = tex.a;
	// 용 앞의 타워는 비치게만 한다. 이 그리기는 용사보다 먼저라 용사가 타워 앞에 서면 그대로 앞에 보인다.
	// (창으로 비우고 아래 그리기 · 덮개로 채우면: 용사가 멀 때 타워가 사라지고, 가까울 때 덮개가 용사를 덮는다 — tools/verify/tower_sweep)
	if (boss_veil_near > 0.5) {
		ALPHA *= hero_veil_alpha(boss_veil_d(drawn, veil_boss));
	}
#endif
#ifdef PART
	ALBEDO *= lamp_paint(torch_lit, UV);
#else
	ALBEDO *= lamp_paint(torch_lit, vec2(px.x / 284.0, UV.y));
#endif
	ALBEDO = TO_SCREEN(ALBEDO);
}
