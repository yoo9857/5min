// 잭팟 광고 단추 위를 천천히 지나가는 빛 한 줄 (HudRewardPanel). 금속 모서리 안쪽만, 지나간 뒤에는 잠시 쉰다.
shader_type canvas_item;

uniform vec2 box_size = vec2(520.0, 104.0);
uniform float radius = 18.0;
uniform float period = 2.8;
uniform float band = 0.13;
uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.74, 0.22);

void fragment() {
	vec2 p = UV * box_size;
	vec2 q = abs(p - box_size * 0.5) - box_size * 0.5;
	float d = max(max(q.x, q.y), (q.x+q.y+radius)*0.7071)+2.0;
	float inside = 1.0 - smoothstep(-1.5, 0.5, d);
	float t = fract(TIME / period) * 2.0 - 0.45;
	float x = UV.x + (UV.y - 0.5) * 0.3;
	float glow = exp(-pow((x - t) / band, 2.0));
	COLOR = vec4(tint.rgb, tint.a * glow * inside);
}
