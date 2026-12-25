// A weapon painted on the album page: its black outline becomes sepia ink and the colours take the tone of the paper.
shader_type canvas_item;

const vec3 SEPIA = vec3(0.30, 0.17, 0.09);
const vec3 PAPER = vec3(0.985, 0.935, 0.84);

void fragment() {
	vec4 dye = COLOR;
	float light = dot(dye.rgb, vec3(0.30, 0.59, 0.11));
	float neutral = 1.0 - smoothstep(0.05, 0.22, max(dye.r, max(dye.g, dye.b)) - min(dye.r, min(dye.g, dye.b)));
	float line = (1.0 - smoothstep(0.03, 0.30, light)) * mix(0.35, 0.85, neutral);
	dye.rgb = mix(dye.rgb, SEPIA, line);
	dye.rgb = mix(dye.rgb, dye.rgb * PAPER, 0.6);
	COLOR = dye;
}
