// The emblem of a completed combination, printed on the book's paper behind the tower. Before the parts are joined it is only the plan's ink outline; then the paint runs out from the middle.
shader_type canvas_item;
render_mode blend_mul;

uniform sampler2D sheet : filter_linear_mipmap;
// Where this emblem lies in the sheet (start uv, size uv).
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
// 0 = ink outline only, 1 = the paint has reached the edge.
uniform float dye = 1.0;
uniform float power = 0.5;
uniform float outline = 0.0;
// Tileable: r = broad blotches, g = paper grain.
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;

const vec3 LUMA = vec3(0.30, 0.59, 0.11);
const vec3 PLAN = vec3(0.17, 0.25, 0.42);

float tone(vec2 uv) {
	vec4 dot_ = texture(sheet, uv);
	return mix(1.0, dot(dot_.rgb, LUMA), dot_.a);
}

void fragment() {
	vec2 uv = cell.xy + UV * cell.zw;
	vec4 art = texture(sheet, uv);
	float water = texture(fibre, UV * 0.8 + 0.17).r;
	float grain = texture(fibre, UV * 2.7).g;
	float front = dye * 1.62 - length(UV * 2.0 - 1.0) - (water - 0.5) * 0.42;
	float wet = smoothstep(0.0, 0.16, front) * step(0.001, dye);
	float rim = wet * (1.0 - smoothstep(0.05, 0.30, front));
	float load = art.a * wet * power * (0.84 + 0.32 * grain) * (0.86 + 0.28 * water) * (1.0 + 0.45 * rim);
	vec3 print_ = mix(vec3(1.0), art.rgb, clamp(load, 0.0, 1.0));
	vec2 pen = max(vec2(1.0) / vec2(textureSize(sheet, 0)), fwidth(uv) * 0.9);
	float side = tone(uv + vec2(pen.x, 0.0)) - tone(uv - vec2(pen.x, 0.0));
	float rise = tone(uv + vec2(0.0, pen.y)) - tone(uv - vec2(0.0, pen.y));
	float line = smoothstep(0.16, 0.60, length(vec2(side, rise))) * (0.7 + 0.5 * grain);
	COLOR = vec4(mix(print_, print_ * PLAN, clamp(line * outline * (1.0 - wet), 0.0, 1.0)), 1.0);
}
