// 강화의 마법진 한 겹 (art/gacha/circle_*.png, 자리와 순서는 enhance_circle.gd): 빛의 펜이 고리를 따라 돌며 새기고, 막 그은 획은 하얗게 달았다가 제 색으로 식는다. 아직 긋지 않은 데는 어렴풋이 비쳐 얼마나 남았는지 보인다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec3 circle_tone : source_color = vec3(1.0, 0.65, 0.25);
uniform float circle_drawn = 0.0; // 그은 몫 0 ~ 1
uniform float circle_way = 1.0; // 1 = 시계 방향, -1 = 반대
uniform float circle_spin = 0.0; // 겹이 돌아간 각: 펜은 화면의 위에서 시작한다
uniform float circle_glow = 1.0;
uniform float circle_flash = 0.0; // 닫히는 순간
uniform float circle_seen = 1.0;
uniform float circle_side = 0.0; // 1 = 용사의 앞을 지나는 반쪽만, -1 = 뒤 반쪽만 (떠오른 고리: 가운데 별과 십자선은 뺀다)
uniform vec2 circle_heart = vec2(0.5); // 그림 속 고리의 가운데

void fragment() {
	vec2 p = UV - circle_heart;
	float turn = fract((atan(p.x, -p.y) + circle_spin) / 6.2831853 * circle_way);
	float past = circle_drawn - turn;
	float cut = circle_drawn > 0.999 ? 1.0 : smoothstep(0.0, 0.006, past) * smoothstep(0.0, 0.05, turn);
	float fresh = cut * exp(-max(past, 0.0) * 7.0) * (1.0 - step(0.999, circle_drawn));
	float ink = texture(TEXTURE, UV).a;
	float side = (p.x * sin(circle_spin) + p.y * cos(circle_spin)) * circle_side;
	float seen = circle_seen * (abs(circle_side) < 0.5 ? 1.0 : smoothstep(-0.03, 0.03, side) * smoothstep(0.196, 0.204, length(p)));
	float halo = textureLod(TEXTURE, UV, 3.0).a * 0.65 + textureLod(TEXTURE, UV, 4.6).a * 0.85;
	float ghost = 0.055 * ink * smoothstep(0.0, 0.10, circle_drawn);
	vec3 line = mix(circle_tone, vec3(1.0, 0.96, 0.86), clamp(0.30 + 0.70 * fresh + 0.40 * circle_flash, 0.0, 1.0));
	vec3 sum = line * ink * cut * (0.92 + 0.9 * fresh + 0.55 * circle_flash) + circle_tone * halo * cut * (0.30 + 1.1 * fresh + 0.55 * circle_flash) + circle_tone * ghost;
	COLOR = vec4(sum * circle_glow * seen, 0.45 * ink * cut * seen);
}
