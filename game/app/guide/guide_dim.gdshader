shader_type canvas_item;
// 화면을 살짝 어둡게 하고 누를 곳만 밝게 남긴다. hole = 밝은 네모의 가운데(xy)와 절반 크기(zw), 화소
uniform vec2 extent = vec2(720.0, 1280.0);
uniform vec4 hole = vec4(0.0);
uniform float corner = 18.0;
uniform float soft = 26.0;
uniform vec4 shade : source_color = vec4(0.02, 0.04, 0.1, 0.62);

void fragment() {
	vec2 away = abs(UV * extent - hole.xy) - hole.zw + corner;
	float gap = length(max(away, vec2(0.0))) + min(max(away.x, away.y), 0.0) - corner;
	float lit = hole.z > 0.0 ? 1.0 - smoothstep(0.0, soft, gap) : 0.0;
	COLOR = vec4(shade.rgb, shade.a * (1.0 - lit) * COLOR.a);
}
