// A drop of paint running into the book's paper: a ragged edge, a darker rim where the water dried, grain inside. It is glazed over the page like watercolour, so the ink lines under it stay.
shader_type canvas_item;
render_mode blend_mul;

uniform vec3 tone : source_color = vec3(1.0, 0.5, 0.25);
// 0 = just touched the paper, 1 = the water has run all the way.
uniform float grow = 1.0;
uniform float power = 0.6;
uniform float seed = 0.0;
// 0 = one drop with a crisp rim, 1 = a wide wash laid on wet paper.
uniform float wet = 0.0;
// Tileable: r = broad blotches, g = paper grain.
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;

// Round, uneven shore: a few slow waves around the drop. A noise read along the edge gives spikes, which look like petals.
float shore_wave(float turn) {
	return sin(turn * 2.0 + seed * 3.1) * 0.45 + sin(turn * 3.0 - seed * 1.7) * 0.32 + sin(turn * 5.0 + seed * 5.3) * 0.16 + sin(turn * 8.0 - seed * 2.3) * 0.07;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	vec2 shift = vec2(seed * 0.37, seed * 0.71);
	float water = texture(fibre, at * mix(0.13, 0.26, wet) + shift).r;
	float grain = texture(fibre, UV * mix(1.1, 2.6, wet) + shift).g;
	float shore = grow * (0.74 + shore_wave(atan(at.y, at.x)) * mix(0.13, 0.10, wet) + (water - 0.5) * mix(0.26, 0.42, wet));
	shore = min(shore, 0.97);
	float depth = shore - far + (grain - 0.5) * mix(0.030, 0.10, wet);
	float inside = smoothstep(0.0, mix(0.05, 0.42, wet), depth);
	float rim = inside * (1.0 - smoothstep(0.02, mix(0.16, 0.50, wet), depth));
	float load = inside * (0.34 + 0.40 * water + mix(0.42, 0.10, wet) * rim) * (0.76 + 0.48 * grain) * power;
	COLOR = vec4(mix(vec3(1.0), tone, clamp(load, 0.0, 1.0)), 1.0);
}
