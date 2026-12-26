// 발밑의 불이 용사를 치받는다 (hero_preview.gust): 머리카락과 망토 자락이 위로 나부끼고, 불을 향한 가장자리가 불빛에 물든다. 얼굴 · 몸통은 흔들리지 않는다
shader_type canvas_item;
render_mode unshaded;

uniform float gust_power = 0.0;
uniform float gust_beat = 0.0;
uniform vec3 gust_tone : source_color = vec3(1.0, 0.6, 0.25);
uniform vec2 gust_size = vec2(256.0); // 그림 한 칸의 크기 (px)
uniform float gust_head = 0.0; // 1 = 머리, 0 = 몸

const float PAD = 0.10; // 머리카락이 칸 밖으로 나부낄 자리

varying vec2 seat; // 칸의 가운데에서 (칸의 몫, 아래가 +)

void vertex() {
	vec2 middle = vec2(0.0, -0.5 * gust_size.y) * (1.0 - gust_head);
	vec2 way = sign(VERTEX - middle) * PAD * gust_head;
	VERTEX += way * gust_size;
	UV += way;
	seat = (VERTEX - middle) / gust_size;
}

// 그림 안이면 1, 밖이면 0
float gust_inside(vec2 at) {
	vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
	return inside.x * inside.y;
}

void fragment() {
	vec2 cell = TEXTURE_PIXEL_SIZE * gust_size;
	vec2 face = (seat - vec2(0.0, 0.16)) / vec2(0.36, 0.40);
	float hair = smoothstep(0.85, 1.75, length(face)) * (1.0 - smoothstep(0.10, 0.36, seat.y));
	float cape = smoothstep(0.17, 0.34, abs(seat.x)) * smoothstep(-0.02, 0.22, seat.y) * 0.32;
	float loose = mix(cape, hair, gust_head) * gust_power;
	float swing = 0.6 * sin(seat.y * 8.0 + gust_beat * 11.0 + seat.x * 5.0) + 0.4 * sin(seat.y * 15.0 + gust_beat * 19.0 - seat.x * 9.0);
	float lift = 0.075 + 0.028 * sin(gust_beat * 14.0 + seat.x * 13.0);
	vec2 at = UV + vec2(swing * 0.036, lift) * loose * cell;
	vec4 pic = texture(TEXTURE, at);
	pic.a *= gust_inside(at);
	// 불을 향한 가장자리: 아래와 바깥쪽이 빛난다
	float brim = 0.0;
	for (int i = 1; i <= 4; i++) {
		vec2 reach = 0.0045 * float(i) * cell;
		vec2 right = at + reach;
		vec2 left = at + reach * vec2(-1.0, 1.0);
		brim += (pic.a - 0.5 * (texture(TEXTURE, right).a * gust_inside(right) + texture(TEXTURE, left).a * gust_inside(left))) * 0.25;
	}
	float low = smoothstep(-0.45, 0.45, seat.y);
	float shade = dot(pic.rgb, vec3(0.3, 0.5, 0.2));
	// 빛은 그림의 명암을 따라 앉는다: 고르게 칠하면 겹선을 두른 스티커처럼 보인다
	vec3 lit = pic.rgb + gust_tone * (max(brim, 0.0) * (0.10 + 0.95 * shade) + low * shade * 0.20) * min(gust_power, 1.2);
	COLOR = vec4(lit, pic.a);
}
