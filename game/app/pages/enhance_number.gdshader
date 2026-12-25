// 강화 숫자의 금빛: 위는 크림, 가운데는 금, 아래는 구릿빛. 빛 한 줄기가 지나간다. 어두운 외곽선은 그대로 둔다
shader_type canvas_item;
render_mode unshaded;

uniform float sheet = 160.0; // 글자 줄의 높이 (px)
uniform float sweep = -1.0; // 빛이 지나는 자리 (px, 왼쪽부터)
uniform vec3 hue = vec3(1.0, 0.76, 0.30);

varying vec2 seat;
varying vec4 ink;

void vertex() {
	seat = VERTEX;
	ink = COLOR;
}

void fragment() {
	float cover = texture(TEXTURE, UV).a;
	vec4 made = COLOR;
	if (ink.g > 0.85) {
		float y = clamp(seat.y / sheet, 0.0, 1.0);
		vec3 gold = mix(vec3(1.0, 0.985, 0.90), hue, smoothstep(0.24, 0.56, y));
		gold = mix(gold, hue * vec3(0.72, 0.50, 0.34), smoothstep(0.58, 0.88, y));
		float beam = exp(-pow((seat.x - seat.y * 0.35 - sweep) / 26.0, 2.0));
		made.rgb = min(gold + beam * 0.8, vec3(1.0));
	}
	COLOR = made;
}
