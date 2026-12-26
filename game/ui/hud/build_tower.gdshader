shader_type canvas_item;
render_mode unshaded;

// A tower on its foundation. Too dear for now = the very same picture standing in the dusk; when it can be built the light climbs from its foot and its own colours come back.
uniform float awake = 1.0;
// How high above the foot this picture's top edge (x) and bottom edge (y) lie, as shares of the whole tower
uniform vec2 span = vec2(1.0, 0.0);
// The moment it became ready, or was chosen (1 -> 0)
uniform float shine = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec4 weigh(vec4 texel) {
	return vec4(texel.rgb * texel.a, texel.a);
}

void fragment() {
	vec2 a = dFdx(UV) * 0.33;
	vec2 b = dFdy(UV) * 0.33;
	vec4 sum = weigh(texture(TEXTURE, UV - a - b)) + weigh(texture(TEXTURE, UV - a)) + weigh(texture(TEXTURE, UV - a + b))
			+ weigh(texture(TEXTURE, UV - b)) + weigh(texture(TEXTURE, UV)) + weigh(texture(TEXTURE, UV + b))
			+ weigh(texture(TEXTURE, UV + a - b)) + weigh(texture(TEXTURE, UV + a)) + weigh(texture(TEXTURE, UV + a + b));
	vec4 art = vec4(sum.rgb / max(sum.a, 0.001), sum.a / 9.0);
	float high = mix(span.x, span.y, UV.y);
	if (shine > 0.0) {
		float band = high + UV.x * 0.22 - (1.0 - shine) * 1.7 + 0.25;
		art.rgb += vec3(1.0, 0.90, 0.62) * (0.16 * shine + 0.60 * smoothstep(0.17, 0.0, abs(band)));
	}
	art.rgb *= tint.rgb;
	if (awake < 1.0) {
		float grey = dot(art.rgb, vec3(0.30, 0.59, 0.11));
		vec3 dusk = mix(vec3(grey), art.rgb, 0.42) * vec3(0.55, 0.57, 0.69) + vec3(0.020, 0.026, 0.052);
		float front = awake * 1.45 - high - 0.10;
		float lit = smoothstep(0.0, 0.22, front) * step(0.001, awake);
		float edge = smoothstep(0.0, 0.10, front) * (1.0 - smoothstep(0.10, 0.34, front)) * step(0.001, awake);
		art.rgb = mix(dusk, art.rgb, lit) + vec3(1.0, 0.80, 0.42) * edge * 0.55;
	}
	COLOR = vec4(art.rgb, art.a * tint.a);
}
