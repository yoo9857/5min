shader_type spatial;
// 긴 밤의 돌시계 (night_dial.gd): 땅에 반쯤 묻힌 돌 띠를 시각마다 하나씩 열두 번 두른다. UV.x = 한 바퀴(0 ~ 1, 위에서 시계 방향), UV.y = 안 → 밖.
// 바늘이 지나온 청동 줄과 숫자에 금빛이 들고, 마지막 열 초(heat)에는 남은 돌 틈이 숯처럼 달아오른다. strike = 한 바퀴를 다 돈 순간 1 → 0.
// 닫지 못한 틈의 상처(scars)는 다섯 자리에 그 시대의 빛으로 남는다. w = 겹친 수
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D band : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D numerals : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform vec2 size = vec2(6.28, 2.9);
uniform vec4 gold : source_color = vec4(1.0, 0.80, 0.42, 1.0);
uniform float hand = 0.0;
uniform float heat = 0.0;
uniform float strike = 0.0;
uniform float calm = 1.0;
uniform vec4 scars[5];

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return texture(noise_lattice, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

void fragment() {
	float along = UV.x * 12.0 + 0.5;
	float hour = mod(floor(along), 12.0);
	vec2 metre = vec2(fract(along) - 0.5, UV.y - 0.5) * size;
	vec4 rock = LINEAR4(texture(band, vec2(along, 1.0 - UV.y)));
	float lum = dot(rock.rgb, vec3(0.3, 0.59, 0.11));
	float bronze = smoothstep(0.018, 0.085, rock.r - rock.b);
	vec3 warm = LINEAR4(gold).rgb;

	// 지나온 몫: 시곗바늘 바로 뒤가 가장 밝고, 한 바퀴를 돌며 천천히 식는다
	float now = fract(hand + 1.0);
	float behind = fract(now - UV.x + 1.0);
	float swept = 1.0 - smoothstep(now - 0.004, now + 0.001, UV.x);
	float fresh = exp(-behind * 16.0);
	// 숫자를 두른 테는 숫자와 함께 한 덩이로 켜진다 (바퀴가 시작하는 XII 에서 테가 반으로 갈라지지 않게)
	float since = (now - hour / 12.0) * 60.0;
	float lit = step(-0.02, since);
	float flare = lit * exp(-max(since, 0.0) * 1.1);
	float medal = 1.0 - smoothstep(1.20, 1.32, length(metre));
	swept = mix(swept * smoothstep(0.0, 0.026, UV.x), lit, medal);
	fresh = mix(fresh, 0.45 * flare, medal);

	vec3 color = mix(vec3(lum), rock.rgb, 0.72) * vec3(0.92, 0.80, 0.82);
	color += warm * bronze * swept * (0.34 + 0.80 * fresh);
	color += warm * lum * fresh * 0.9;

	// 숫자: 새긴 홈은 어둡고, 바늘이 닿으면 번쩍 들었다가 은은히 남는다
	// 어느 시각이든 화면에서 바로 읽히게 세워 새긴다
	float lean = hour / 12.0 * TAU;
	vec2 q = vec2(metre.x * cos(lean) + metre.y * sin(lean), metre.y * cos(lean) - metre.x * sin(lean)) / 1.30;
	vec2 cell = vec2(mod(hour, 4.0), floor(hour / 4.0));
	vec2 seat = clamp(vec2(q.x, -q.y) + 0.5, 0.01, 0.99);
	float inside = step(max(abs(q.x), abs(q.y)), 0.49);
	vec4 cut = texture(numerals, (cell + seat) / vec2(4.0, 3.0)) * inside;
	color = mix(color, vec3(0.20, 0.125, 0.060) * (0.7 + 2.2 * lum), cut.r * (1.0 - lit));
	color *= 1.0 - 0.55 * max(cut.g - cut.r, 0.0) * (1.0 - lit);
	color = mix(color, warm * (1.15 + 1.5 * flare), cut.r * lit);
	color += warm * cut.g * lit * (0.22 + 1.6 * flare);

	// 마지막 열 초: 아직 남은 쪽의 돌 틈이 달아오른다
	float crevice = 1.0 - smoothstep(0.003, 0.020, lum);
	float left = (1.0 - swept) * smoothstep(1.0, 0.985, UV.x);
	float breath = 0.55 + 0.45 * sin(TIME * (5.0 + 5.0 * heat) - UV.x * 40.0);
	float coal = lattice(metre * 2.2 + hour * 7.0 + vec2(TIME * 0.35, 0.0));
	color += vec3(2.1, 0.42, 0.05) * crevice * left * heat * breath * (0.45 + 1.1 * coal);
	color += (vec3(1.5, 0.40, 0.06) * bronze * 0.5 + rock.rgb * vec3(2.6, 0.5, 0.1)) * left * heat * (0.35 + 0.45 * breath);
	color += vec3(1.9, 0.48, 0.07) * (cut.r + 0.35 * cut.g) * (1.0 - lit) * heat * (0.4 + 0.6 * breath);

	// 새 고리: 빛이 시계판을 한 바퀴 훑고 숫자가 함께 터진다
	float run = 1.0 - strike;
	float sweep = exp(-abs(UV.x - run * 1.6) * 13.0) * step(0.001, strike);
	float burst = strike * strike * calm;
	color += (warm + 0.25) * (sweep * (0.6 * lum * 4.0 + bronze) * calm + burst * (bronze * 1.3 + cut.r * 1.2 + cut.g * 0.45 + 0.5 * lum));

	float shape = rock.a;
	for (int i = 0; i < 5; i++) {
		if (scars[i].w > 0.0) {
			// 돌에 난 상처: 가운데에서 뻗는 금과, 그 틈에서 새는 그 시대의 빛
			vec2 p = vec2((UV.x - (float(i) + 0.5) / 5.0) * 12.0 * size.x, metre.y);
			float d = length(p);
			if (d < 1.9) {
				float turn = atan(p.y, p.x);
				float ray = abs(fract((turn + 0.5 * lattice(p * 2.4 + float(i) * 9.0)) * 1.1141 + float(i) * 0.37) - 0.5);
				float crack = (1.0 - smoothstep(0.02, 0.05 + 0.05 * d, 0.5 - ray)) * (1.0 - smoothstep(0.7, 1.55, d + 0.6 * lattice(p * 5.0)));
				float eye = 1.0 - smoothstep(0.16, 0.34, d + 0.12 * lattice(p * 6.0 + TIME * 0.4));
				float beat = 0.78 + 0.22 * sin(TIME * 2.6 + float(i));
				float more = min(scars[i].w, 3.0) * 0.28 + 0.72;
				float leak = exp(-d * 2.0) * 0.55;
				color = mix(color, scars[i].rgb * 0.05, clamp(crack * 0.8, 0.0, 1.0));
				color += scars[i].rgb * (crack * 1.35 + eye * 2.6 + leak) * beat * more;
				color += vec3(0.8) * eye * eye * beat;
				shape = max(shape, clamp(crack + eye + leak, 0.0, 1.0));
			}
		}
	}
	ALBEDO = color;
	ALPHA = clamp(shape, 0.0, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
