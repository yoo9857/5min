// 강화 숫자 (enhance_sigil.gd, 그림 art/fx/rite_digits.png): 빛의 펜이 획을 따라 새기고, 막 새긴 데는 하얗게 달았다가 깎은 금으로 식는다. 밑에는 옅은 그늘을 깔아 마법진의 빛 위에서도 또렷하다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec3 number_tone : source_color = vec3(1.0, 0.74, 0.32);
uniform float number_age = 0.0; // 쓰기 시작한 뒤의 초
uniform float number_write = 0.3; // 한 글자를 쓰는 초
uniform float number_sweep = -1.0; // 훑는 반짝임의 자리 (글줄의 몫)
uniform float number_flash = 0.0;
uniform float number_seen = 1.0;

varying vec4 dose; // r = 쓰기 시작하는 때 (초), g = 글줄 속의 자리 0 ~ 1

void vertex() {
	dose = COLOR;
}

void fragment() {
	vec4 cut = texture(TEXTURE, UV);
	float past = number_age - dose.r - cut.b * number_write; // 펜이 지나간 뒤의 초
	float drawn = smoothstep(0.0, 0.02, past);
	float fresh = drawn * exp(-max(past, 0.0) * 6.5);
	float ink = cut.r * drawn;
	// 깎은 면: 가운데로 파인 깊이의 기울기에 왼쪽 위의 빛을 비춘다
	vec2 near = TEXTURE_PIXEL_SIZE * 1.6;
	vec2 slope = vec2(texture(TEXTURE, UV + vec2(near.x, 0.0)).g - texture(TEXTURE, UV - vec2(near.x, 0.0)).g, texture(TEXTURE, UV + vec2(0.0, near.y)).g - texture(TEXTURE, UV - vec2(0.0, near.y)).g);
	float steep = length(slope);
	float lit = 0.56 + 0.52 * dot(slope / max(steep, 0.001), vec2(0.50, 0.86)) * smoothstep(0.02, 0.14, steep);
	vec3 dusk = number_tone * mix(number_tone, vec3(1.0), 0.10) * 0.62;
	vec3 pale = mix(number_tone, vec3(1.0, 0.99, 0.95), 0.80);
	vec3 face = mix(dusk, pale, clamp(lit, 0.0, 1.0));
	float shine = (dose.g + (0.5 - UV.y) * 0.22 - number_sweep) * 7.0;
	face += vec3(0.55) * exp(-shine * shine);
	face = mix(face, vec3(1.12, 1.08, 1.0), clamp(fresh * 1.1 + number_flash, 0.0, 1.0));
	float glow = cut.a * smoothstep(0.0, 0.5, (number_age - dose.r) / number_write);
	float shade = min(1.0, glow * 1.15);
	vec3 halo = number_tone * glow * (0.40 + 0.9 * number_flash) + number_tone * cut.a * fresh * 0.9;
	COLOR = vec4((face * ink + halo * (1.0 - ink)) * number_seen, max(ink, shade) * number_seen);
}
