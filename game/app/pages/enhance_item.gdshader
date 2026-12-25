// 달아오르는 무기: 손잡이에서 끝으로 열이 타고 올라 하얗게 달았다가 (forge_heat 1) 식으며 제 모습을 드러낸다
shader_type canvas_item;
render_mode unshaded;

uniform vec3 forge_tone = vec3(1.0);
uniform float forge_heat = 0.0;
uniform float forge_line = 0.0; // 열이 타고 오른 만큼 0 ~ 1 (그림의 왼쪽 아래 → 오른쪽 위)

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float along = (UV.x + 1.0 - UV.y) * 0.5;
	float reached = 1.0 - smoothstep(forge_line - 0.10, forge_line + 0.02, along);
	float front = exp(-pow((along - forge_line) * 15.0, 2.0)) * step(0.001, forge_line) * step(forge_line, 1.05);
	float grey = dot(tex.rgb, vec3(0.30, 0.59, 0.11));
	vec3 glowing = mix(forge_tone * (0.55 + 0.75 * grey), vec3(1.0, 0.93, 0.74) + 0.10 * grey, smoothstep(0.30, 1.0, forge_heat));
	vec3 hot = mix(tex.rgb, glowing, clamp(forge_heat * reached * 1.1, 0.0, 1.0));
	COLOR = vec4(min(hot + mix(forge_tone, vec3(1.0), 0.5) * front * 0.85, vec3(1.0)), tex.a);
}
