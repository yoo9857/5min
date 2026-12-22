shader_type canvas_item;
render_mode blend_premul_alpha;

// 등장 장면의 비행 실루엣. 묶음(art/raid/flight.png)의 칸은 윤곽까지의 거리(0.5 = 윤곽)라, 어두운 몸과 일식빛을 받은 테두리를 여기서 만든다.
uniform vec3 ink : source_color = vec3(0.05, 0.03, 0.07);
uniform vec3 rim : source_color = vec3(1.0, 0.42, 0.10);
uniform float spread = 8.0; // 밝기 0.5 에서 0 · 1 까지의 거리 (칸 px)
uniform float edge = 4.0; // 테두리 빛의 두께 (칸 px)
uniform float soft = 0.0; // 윤곽을 흐리는 정도 (칸 px): 덮쳐 오는 첫 순간
uniform float haze = 0.0; // 멀수록 하늘빛에 묻힌다
uniform float tone = 1.0; // 몸의 밝기

void fragment() {
	float d = (texture(TEXTURE, UV).r - 0.5) * 2.0 * spread;
	float w = max(fwidth(d) * 0.75, soft);
	float body = smoothstep(-w, w, d) * (1.0 - haze);
	float glow = smoothstep(-edge - soft, 0.0, d) * (1.0 - haze) * 0.6;
	COLOR = vec4(ink * tone * body + rim * glow * (1.0 - body), body);
}
