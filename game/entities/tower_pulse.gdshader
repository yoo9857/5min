shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// A ground plane covers the tower's range. Keep the centre clear so the
// terrain, feet and shadows remain visible when several waves overlap.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.4, 0.9, 1.0, 1.0);
uniform bool frost = true;

float stroke(float distance_to_line, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(distance_to_line));
}

// Fold a single angular sector into a local tangent plane. Alternate long
// and short branches. The tips grow first, leaving delicate ferns behind.
vec4 rime(float r, float angle, float radius, float t, float aa) {
	float sector = angle * 12.0;
	float major = 1.0 - mod(floor(sector), 2.0);
	float x = (fract(sector) - 0.5) * 0.52360 * r;
	float ax = abs(x);
	float lead = radius - r;
	float ridge = lead - 0.038 * radius + ax * 0.14;
	float light = 0.5 + 0.5 * cos(angle * TAU * 5.0 + t * 4.0);
	float gap = smoothstep(0.10, 0.47, light + 0.20 * major);
	float edge = stroke(ridge, 0.004 + 0.009 * light, aa) * gap;
	float halo = stroke(ridge - 0.030, 0.047, 0.046) * (0.42 + 0.58 * gap);

	float span = radius * (0.18 + 0.16 * major);
	float along = lead / max(0.02, span);
	float branch = smoothstep(0.0, 0.10, along) * (1.0 - smoothstep(0.54, 1.0, along));
	float stem = stroke(x, 0.009, aa) * branch;
	// Two pairs of tapering barbs with a darker blue bevel at their base.
	float taper = 1.0 - smoothstep(0.0, span * 0.27, ax);
	float barb = min(abs(lead + ax - span * 0.37), abs(lead + ax - span * 0.64));
	float lace = max(stem, stroke(barb, 0.009, aa) * taper);
	float tip = ax * 1.45 + abs(lead - 0.048 * radius) * 0.65;
	float facet = stroke(tip, radius * (0.024 + 0.013 * major), aa);
	float gleam = facet * smoothstep(-aa, aa, x + 0.012 - lead * 0.24);
	float grow = smoothstep(0.17, 0.57, radius);
	float detail = max(lace, facet) * grow;
	vec3 ink = mix(vec3(0.024, 0.20, 0.34), tint.rgb, 0.34);
	ink = mix(ink, vec3(0.23, 0.68, 0.92), max(edge, detail));
	ink = mix(ink, vec3(0.81, 0.97, 1.0), max(gleam, max(edge * light, lace * 0.80)));
	float opacity = max(halo * 0.32, max(edge * 0.75, detail * 0.89));
	return vec4(ink, opacity);
}

// A travelling brush of light follows the ripples from the fountain.
// The leaves drift more slowly than the leading edge and turn gold as they fade.
vec4 blessing(float r, float angle, float radius, float t, float aa) {
	float phase = angle * TAU;
	float sweep = sin(phase * 3.0 - 4.0 * t);
	float light = 0.5 + 0.5 * cos(phase * 7.0 + sweep - 5.0 * t);
	float lead = radius - r;
	float ridge = lead - radius * (0.042 + sweep * 0.027 + light * 0.013);
	float edge = stroke(ridge, 0.005 + light * 0.013, aa) * smoothstep(0.08, 0.65, light);
	float wash = stroke(ridge - 0.043, 0.052, 0.052) * (0.58 + 0.42 * light);
	float glint = stroke(ridge - 0.030, 0.006, aa) * smoothstep(0.56, 0.94, light);

	float sector = (angle - 0.067 * t) * 10.0;
	float offset = fract(floor(sector) * 0.70);
	float x = (fract(sector) - 0.5) * 0.62832 * r;
	float y = lead - radius * (0.105 + offset * 0.105);
	vec2 leaf = vec2(0.8 * x + 0.6 * y, 0.8 * y - 0.6 * x);
	float size = radius * (0.055 + 0.038 * offset);
	float u = leaf.x / size;
	float half_width = size * 0.44 * (1.0 - u * u);
	float mid = leaf.y + 0.12 * leaf.x;
	float mask = stroke(mid, half_width, aa) * smoothstep(0.24, 0.62, radius);
	float vein = stroke(mid, 0.005, aa);
	float gold = max(vein, smoothstep(0.0, 0.80, u));
	vec3 ink = mix(vec3(0.02, 0.25, 0.14), tint.rgb, 0.42);
	ink = mix(ink, vec3(0.52, 1.0, 0.62), edge);
	ink = mix(ink, vec3(0.98, 0.82, 0.30), glint);
	vec3 foliage = mix(vec3(0.06, 0.54, 0.22), vec3(0.54, 0.94, 0.20), smoothstep(-aa, aa, mid));
	ink = mix(ink, mix(foliage, vec3(1.0, 0.91, 0.36), gold), mask);
	float opacity = max(max(wash * 0.29, edge * 0.70), max(glint * 0.83, mask * 0.90));
	return vec4(ink, opacity);
}

void fragment() {
	float t = clamp(progress, 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = clamp(fwidth(r) * 0.72, 0.003, 0.022);
	float radius = mix(0.13, 0.98, t * (2.0 - t));
	if (r > radius + 0.065 || r < radius * 0.61) {
		discard;
	}
	float angle = atan(p.y, p.x) / TAU + 0.5;
	vec4 wave;
	if (frost) {
		wave = rime(r, angle, radius, t, aa);
	} else {
		wave = blessing(r, angle, radius, t, aa);
	}
	float fade = smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.54, 1.0, t));
	ALBEDO = wave.rgb;
	ALPHA = wave.a * fade * tint.a;
}
