// 한 노드에서 빛(더하기)과 그림(덮기)을 섞어 그린다: 그릴 때 준 색의 알파가 0 이면 더해지는 빛, 1 이면 보통 그림
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

varying vec4 ink;

void vertex() {
	ink = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb * tex.a * ink.rgb, tex.a * ink.a);
}
