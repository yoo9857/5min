// Average a rotated set of samples on small cards. Keep the original line work at reveal size.
// TEXTURE itself is never handed to a function: without a window the engine cannot name its sampler and logs an error (lint shader-texture-arg).
vec4 weighted_ink(vec4 sample_color) {
	return vec4(sample_color.rgb * sample_color.a, sample_color.a);
}

// Where to sample around uv: +-xy and +-zw. All zero at reveal size, where one plain sample is enough.
vec4 card_steps(vec2 uv, vec2 texel) {
	vec2 footprint = fwidth(uv);
	vec2 ratio = footprint / texel;
	vec2 step_uv = min(footprint, texel * 8.0);
	return min(ratio.x, ratio.y) <= 1.65 ? vec4(0.0) : vec4(step_uv * vec2(0.335, 0.127), step_uv * vec2(-0.127, 0.335));
}

vec4 card_mix(vec4 a, vec4 b, vec4 c, vec4 d) {
	vec4 sum = weighted_ink(a) + weighted_ink(b) + weighted_ink(c) + weighted_ink(d);
	return vec4(sum.rgb / max(sum.a, 0.0001), sum.a * 0.25);
}
