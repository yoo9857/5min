shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// UV2.x follows Finish in field_structures.gd. Shared vertex colours are linear.
varying vec3 local;

void vertex() {
	local = VERTEX;
	float phase = MODEL_MATRIX[3].x * 0.71 + MODEL_MATRIX[3].z;
	if (UV2.x == 5.0) {
		float wave = sin(TIME * 3.7 + UV.x * 6.0 + phase);
		VERTEX.z += wave * 0.17 * UV.y;
		VERTEX.y += wave * 0.062 * UV.y;
	} else if (UV2.x == 6.0) {
		float gust = sin(TIME * 9.0 + phase + VERTEX.x * 2.0);
		VERTEX.x += 0.059 * gust;
		VERTEX.y += 0.05 * sin(phase + TIME * 13.0 + VERTEX.x * 5.0);
	}
}

void fragment() {
	vec3 paint = COLOR.rgb;
	float kind = UV2.x;
	ROUGHNESS = 0.86;
	if (kind < 0.5) {
		vec3 cell = floor(local * 9.0);
		float speckle = fract(dot(cell, vec3(0.62, 0.273, 0.767)));
		paint *= 0.89 + 0.2 * speckle;
	} else if (kind < 2.5) {
		float bend = sin(local.x * 2.8 + 5.3 * local.z) + sin(local.x * 7.0 + local.y * 4.0);
		float grain = sin((local.z + local.y) * 33.0 + bend * 0.85);
		paint *= 0.92 + 0.12 * grain + 0.08 * sin(local.x * 3.0);
		if (kind > 1.5) {
			// One stable knot per selected board. Grain curves around the knot.
			float seed = fract(COLOR.r * 17.0 + COLOR.g * 67.0);
			vec2 delta = (UV - vec2(0.19 + seed * 0.62, 0.5 + 0.18 * sin(seed * 39.0))) * vec2(7.8, 1.0);
			float knot = length(delta);
			float rings = sin(18.0 * UV.y + bend + seed * 19.0 + smoothstep(0.12, 0.8, knot) * 3.1);
			paint *= 0.89 + 0.13 * rings + 0.16 * grain;
			paint *= 1.0 - step(0.57, seed) * 0.63 * (1.0 - smoothstep(0.07, 0.16, knot));
			float edge = min(UV.x, 1.0 - UV.x);
			float seam = min(UV.y, 1.0 - UV.y);
			paint *= mix(0.35, 1.0, smoothstep(0.01, 0.24, edge));
			paint *= mix(0.38, 1.0, smoothstep(0.0, 0.12, seam));
			float moss = 1.0 - smoothstep(0.01, 0.105, edge + grain * 0.026 + 0.061 * sin(local.z * 3.1));
			paint = mix(paint, vec3(0.079, 0.107, 0.015) * (1.0 + 0.37 * rings), moss * 0.78);
			vec2 peg = vec2((edge - 0.119) * 8.0, UV.y - 0.5);
			vec3 nail = vec3(0.037, 0.016, 0.012) + vec3(0.25, 0.16, 0.09) * (1.0 - smoothstep(0.02, 0.12, length(peg + vec2(0.04, 0.055))));
			paint = mix(nail, paint, smoothstep(0.13, 0.21, length(peg)));
		}
	} else if (kind < 3.5) {
		paint *= 0.66 + 0.30 * sin((local.z + local.y + local.x) * 41.0);
	} else if (kind < 4.5) {
		METALLIC = 0.28;
		ROUGHNESS = 0.46;
	} else if (kind < 5.5) {
		vec2 offset = abs(UV - vec2(0.5, 0.49));
		float emblem = offset.x * 1.28 + offset.y;
		float gold = 1.0 - smoothstep(0.19, 0.22, emblem);
		gold = max(gold, smoothstep(0.4, 0.43, offset.x) + smoothstep(0.86, 0.9, UV.y));
		paint = mix(paint, vec3(1.0, 0.62, 0.12), min(1.0, gold));
		paint *= 0.96 + 0.24 * sin(UV.x * 11.0 + TIME * 3.7);
	} else {
		EMISSION = paint * (2.6 + 0.46 * sin(TIME * 14.0 + local.x));
	}
	ALBEDO = paint;
}
