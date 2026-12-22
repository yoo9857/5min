// Average a rotated set of samples on small cards. Keep the original line work at reveal size.
vec4 weighted_ink(vec4 sample_color) {
	return vec4(sample_color.rgb * sample_color.a, sample_color.a);
}

vec4 card_sample(sampler2D art, vec2 uv, vec2 texel) {
	vec2 footprint = fwidth(uv);
	vec2 ratio = footprint / texel;
	if (min(ratio.x, ratio.y) <= 1.65) {
		return textureLod(art, uv, 0.0);
	}
	vec2 step_uv = min(footprint, texel * 8.0);
	vec2 a = step_uv * vec2(0.335, 0.127);
	vec2 b = step_uv * vec2(-0.127, 0.335);
	vec4 sum = weighted_ink(textureLod(art, uv+a, 0.0))
	         + weighted_ink(textureLod(art, uv-a, 0.0))
	         + weighted_ink(textureLod(art, uv+b, 0.0))
	         + weighted_ink(textureLod(art, uv-b, 0.0));
	return vec4(sum.rgb / max(sum.a, 0.0001), sum.a * 0.25);
}
