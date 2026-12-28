// 깨진 허공의 유리 조각들 (night_rift.gd · rift_glass.gd panes): 조각마다 따로 떨고, 안에서 밀면 앞으로 부풀고, 틈이 찢어지는 순간 가운데부터 구르며 화면 앞으로 터져 나온다.
// 닫힐 때는 flown 을 거꾸로 돌려 제자리로 날아와 맞춰진다. 그물은 넉넉하고, 번호(cracks 의 B)로 점마다 정확히 오린다.
// VERTEX = 조각 안의 자리(칸), UV = 유리판에서의 자리, UV2 = 조각의 가운데(칸, 발밑이 0), COLOR = (난수, 난수, 번호, 갈라져 나오는 때)
// REFRACT = 뒤의 전장이 어긋나 비친다 (화면을 한 번 베껴야 해서 갈라지고 터지는 동안만). 남은 창틀의 유리는 맑아서 필요 없다 (rift_pane_clear.gdshader)
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/rift_hole.gdshaderinc"

uniform sampler2D cracks : filter_linear_mipmap, repeat_disable;
uniform sampler2D worlds : source_color, filter_linear_mipmap, repeat_disable;
#ifdef REFRACT
uniform sampler2D behind : hint_screen_texture, filter_linear, repeat_disable;
#endif
uniform float view = 0.0;
uniform float views = 6.0;
uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float reach = 0.0;
uniform float pulse = 0.0;
uniform float swell = 0.0;
// 열리기까지 차오르는 긴장 (떨림 · 벌어진 사이), 틈이 찢어진 뒤의 초
uniform float tense = 0.0;
uniform float flown = 0.0;
// 1 = 구멍 둘레의 유리는 깨진 창문처럼 그대로 붙어 있다 (0 = 놓쳐서 모두 떨어진다)
uniform float hold = 1.0;
uniform vec2 pane = vec2(6.1, 7.2);
uniform float middle = 3.384;
uniform float pull = 0.0;
varying vec3 face;
varying vec2 seat;
varying float gone;
varying float loose;
varying float clear;
// 터져 나가며 빛으로 스러지는 몫
varying float melt;
varying flat float mine;
varying flat vec2 dice;

mat3 spin(vec3 n, float a) {
	float s = sin(a);
	float c = cos(a);
	float k = 1.0 - c;
	return mat3(vec3(k * n.x * n.x + c, k * n.x * n.y + n.z * s, k * n.x * n.z - n.y * s),
			vec3(k * n.x * n.y - n.z * s, k * n.y * n.y + c, k * n.y * n.z + n.x * s),
			vec3(k * n.x * n.z + n.y * s, k * n.y * n.z - n.x * s, k * n.z * n.z + c));
}

void vertex() {
	float a = COLOR.r;
	float b = COLOR.g;
	vec2 heart = vec2(0.0, middle + HEART * pane.y * 0.5);
	vec2 from = UV2 - heart;
	float far = length(from);
	vec2 out_way = from / max(far, 0.05);
	float near = exp(-far * far * 0.30);
	// 붙어 있는 동안: 조각마다 다른 박자로 떨고, 긴장할수록 사이가 벌어지고, 금이 갈 때마다 덜컥 밀린다
	float shiver = tense * tense * (0.5 + 0.8 * near);
	vec3 at = vec3(UV2, 0.0);
	at.xy += out_way * (0.015 + 0.05 * tense + 0.05 * pulse * b + 0.16 * swell * near * (0.6 + far));
	at.xy += shiver * 0.030 * vec2(sin(TIME * (37.0 + 15.0 * a) + b * 40.0), cos(TIME * (41.0 + 13.0 * b) + a * 40.0));
	at.z += (0.9 * swell + 0.25 * tense) * near;
	vec3 lean = vec3(out_way.y, -out_way.x, 0.3 * (a - 0.5));
	float tip = (0.06 + 0.10 * a) * tense + 0.30 * swell * near + 0.10 * pulse * (b - 0.4) + 0.05 * shiver * sin(TIME * (29.0 + 20.0 * b) + a * 50.0);
	// 터진 뒤: 충격이 가운데에서 바깥으로 번지는 차례대로
	// 구멍 둘레에 걸친 조각은 창틀에 남는다. 남은 유리는 맑아져 뒤가 그대로 비친다
	vec2 q = vec2(UV2.x / (pane.x * 0.5), (UV2.y - middle) / (pane.y * 0.5));
	float rim = abs(q.x) - hole_width(clamp(q.y, -HOLE.y, HOLE.y));
	float stays = step(-0.03, rim) * step(rim, 0.40) * step(abs(q.y), 0.98) * step(0.16, fract(a * 7.3 + b * 3.1)) * step(0.5, hold);
	float s = max(0.0, flown - far * 0.030 - 0.035 * a) * (1.0 - stays);
	at.xy += out_way * stays * 0.10 * smoothstep(0.0, 0.10, flown);
	loose = smoothstep(0.0, 0.10, s);
	clear = stays * smoothstep(0.12, 0.75, flown);
	float speed = 9.0 + 9.0 * b * b + 5.0 * near;
	float went = (1.0 - exp(-4.2 * s)) / 4.2;
	vec3 course = normalize(vec3(out_way * (0.75 + 0.35 * a), 0.55 + 0.9 * near));
	at += course * speed * went;
	at.y += 1.6 * a * went - 9.0 * s * s;
	float whirl = s * (3.5 + 9.0 * a) * (b > 0.5 ? 1.0 : -1.0);
	mat3 roll = spin(normalize(vec3(cos(b * TAU), sin(b * TAU), 0.7 * (a - 0.5))), whirl) * spin(normalize(lean), tip);
	float live = 1.0 - smoothstep(0.10 + 0.10 * a, 0.32 + 0.16 * a, s);
	melt = smoothstep(0.02, 0.24, s);
	// 빠를수록 날아가는 쪽으로 길게 번진다
	vec3 body = roll * VERTEX * (0.35 + 0.65 * live);
	body += course * dot(body, course) * 1.9 * loose * exp(-5.0 * s);
	face = roll * vec3(0.0, 0.0, 1.0);
	seat = UV;
	mine = COLOR.b;
	dice = vec2(a, b);
	gone = live * smoothstep(0.0, 0.02, reach - COLOR.a);
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	base.xyz -= normalize(base.xyz) * pull;
	POSITION = PROJECTION_MATRIX * vec4(base.xyz + at + body, 1.0);
}

void fragment() {
	vec4 own = texelFetch(cracks, clamp(ivec2(seat * 1024.0), ivec2(0), ivec2(1023)), 0);
	if (gone < 0.01 || abs(own.b - mine) > 0.002) {
		discard;
	}
	vec3 glow = LINEAR4(hue).rgb;
	float away = texture(cracks, seat).a * 72.0 - 8.0;
	vec3 n = normalize(face);
	n *= n.z < 0.0 ? -1.0 : 1.0;
	// 조각마다 다른 쪽으로 기울어 뒤의 전장이 어긋나 보이고, 너머의 시대가 언뜻 비친다
	vec2 tilt = dice - 0.5 + n.xy * 1.6 + 0.10 * vec2(sin(TIME * 0.8 + dice.x * 40.0), cos(TIME * 0.65 + dice.y * 50.0));
#ifdef REFRACT
	vec3 back = LINEAR4(texture(behind, SCREEN_UV + tilt * vec2(0.040, 0.026))).rgb * (1.0 - clear);
#else
	vec3 back = vec3(0.0);
#endif
	vec2 beyond = clamp(vec2(0.5 + (seat.x - 0.5) * 1.1, 0.50 + (seat.y - 0.6) * 0.9) + tilt * vec2(0.50, 0.30), vec2(0.03), vec2(0.97));
	vec3 scene = LINEAR4(textureLod(worlds, vec2((view + beyond.x) / views, beyond.y), 0.6)).rgb;
	float glimpse = pow(0.5 + 0.5 * sin(TIME * 1.15 + dice.x * 60.0), 5.0);
	float mirror = clamp(0.12 + 0.55 * glimpse + 0.35 * smoothstep(0.55, 1.0, reach) + 0.5 * swell + 0.35 * loose, 0.0, 1.0);
	vec3 sheet = back * clamp(0.80 + 0.45 * tilt.y, 0.55, 1.15) + scene * (0.30 + 0.60 * glow) * mirror * clamp(0.80 + 0.6 * tilt.x, 0.45, 1.3) * (1.0 + 0.6 * clear) + glow * 0.20 * loose;
	// 구르다가 빛을 정면으로 받는 순간 번쩍인다
	const vec3 MOON = vec3(-0.40, 0.62, 0.67);
	float flash = pow(max(dot(n, MOON), 0.0), 26.0) * (0.25 + 1.1 * loose);
	// 통째로 하얘지지 않고 빛줄기가 판을 비스듬히 훑는다
	flash *= 0.12 + 0.88 * pow(0.5 + 0.5 * sin(dot(seat, vec2(46.0, -70.0)) + dice.x * 9.0 + TIME * 7.0), 3.0);
	float sweep = fract(dot(seat, vec2(0.75, -1.1)) + tilt.x * 0.9 - TIME * 0.20);
	float glint = smoothstep(0.075, 0.0, abs(sweep - 0.5)) * (0.3 + 0.5 * dice.y) * (1.0 - loose);
	// 깨진 단면: 달을 마주한 변에만 빛이 걸리고 맞은편은 그늘진다 (빙 두르면 오려 붙인 종이가 된다)
	vec2 slope = vec2(dFdx(away), dFdy(away));
	float facing = dot(slope / max(length(slope), 0.0001), vec2(0.62, 0.78));
	float bevel = smoothstep(12.0, 2.0, away);
	float cut = smoothstep(6.5, 2.2, away) * smoothstep(-0.15, 0.95, facing);
	sheet *= 1.0 - 0.35 * bevel * smoothstep(0.3, -0.8, facing);
	sheet += (glow * 0.7 + 0.35) * (flash + glint * 0.42 + 0.30 * pulse * dice.x * (1.0 - 0.8 * loose)) + (glow * 1.1 + 0.25) * cut * (0.16 + 0.75 * loose + 0.5 * swell);
	ALBEDO = sheet;
	// 맑은 유리: 빛나는 단면과 언뜻 비치는 풍경만 남고 나머지는 투명하다
	float thin = clamp(0.16 + 0.20 * mirror + 0.55 * cut + 0.5 * flash, 0.0, 0.85);
	float airy = max(clear, 0.65 * loose + 0.30 * melt);
#ifndef REFRACT
	airy = 1.0;
#endif
	// 가장자리는 거리로 부드럽게 깎는다 (번호로만 오리면 톱니가 진다)
	ALPHA = gone * smoothstep(0.4, 2.4, away) * mix(0.74 + 0.20 * mirror, thin, airy);
	ALBEDO = TO_SCREEN(ALBEDO);
}
