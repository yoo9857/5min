// 결과 창의 손그림 판 (gilt_plate.gd): 주요 버튼 위를 가끔 지나가는 빛(sweep) · 가리킴과 누름(lift) · 못 누름(grey) · 잎사귀 사이 바탕만 밝히기(sunny, leaf = 잎사귀 폭의 비율) · 푸른 바탕만 차분하게(calm)
shader_type canvas_item;
render_mode unshaded;

uniform float sweep = 0.0;
uniform float lift = 0.0;
uniform float grey = 0.0;
uniform float sunny = 0.0;
uniform float calm = 0.0;
uniform float leaf = 0.2;
uniform float phase = 0.0;
uniform float period = 3.6;
varying vec2 at;

void vertex() {
	at = UV;
}

void fragment() {
	vec3 ink = COLOR.rgb;
	float core = smoothstep(leaf * 0.85, leaf * 1.5, min(at.x, 1.0 - at.x)) * smoothstep(0.1, 0.2, at.y) * smoothstep(0.12, 0.26, 1.0 - at.y);
	ink = mix(ink, vec3(1.0, 0.92, 0.56), core * sunny);
	ink *= mix(vec3(1.0), vec3(0.8, 0.72, 0.66), smoothstep(0.08, 0.3, ink.b - ink.r) * calm);
	float luma = dot(ink, vec3(0.3, 0.59, 0.11));
	float t = fract(TIME / period + phase) * 2.4 - 0.4;
	float x = at.x + (at.y - 0.5) * 0.12;
	float ray = exp(-pow((x - t) / 0.05, 2.0)) + 0.45 * exp(-pow((x - t - 0.1) / 0.022, 2.0));
	ink += vec3(0.3, 0.27, 0.2) * ray * sweep;
	ink = ink * (1.0 + 0.12 * lift) + vec3(0.03) * max(lift, 0.0);
	COLOR.rgb = mix(ink, vec3(luma * 0.36) + vec3(0.05, 0.06, 0.1), grey);
}
