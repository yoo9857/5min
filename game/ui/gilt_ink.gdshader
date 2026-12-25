// Gold ink on a painted button: only the gold strokes catch a slow passing light; the pigment stays matte.
shader_type canvas_item;

uniform float width = 300.0;
uniform float every = 5.5;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec4 dye = COLOR;
	float gold = smoothstep(0.40, 0.62, dye.g) * smoothstep(0.18, 0.38, dye.r - dye.b);
	float sweep = fract(TIME / every) * 2.6;
	float place = mix(-60.0, width + 60.0, sweep);
	float light = exp(-pow((at.x - at.y * 0.5 - place) / 26.0, 2.0));
	dye.rgb += vec3(0.42, 0.36, 0.22) * light * gold;
	COLOR = dye;
}
