// A picture printed on the album page: watercolour edges soak into the paper, the page's own grain and the shadow of the fold lie on the picture.
shader_type canvas_item;

// Size of the picture in its own coordinates.
uniform vec2 extent = vec2(400.0, 600.0);
// Tileable: r = broad blotches, g = paper grain, b = spare.
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;
// Width of the soaked edge, how far the water strays, and the scale of its blotches.
uniform float soak = 26.0;
uniform float stray = 34.0;
uniform float spread = 300.0;
// Darkness of the fold along the right edge (0 = this picture is not beside the fold).
uniform float fold_shade = 0.0;
uniform float fold_reach = 60.0;
// The picture changes in one sheet: the new one soaks outward from the face (bloom 0 to 1) over the one it replaces,
// so the soft edge of the page is drawn once and never doubles. `older` is there only when a change interrupts a change.
uniform float bloom = 1.0;
uniform float has_before = 0.0;
uniform sampler2D before : filter_linear;
uniform vec4 before_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform float has_older = 0.0;
uniform float older_bloom = 1.0;
uniform sampler2D older : filter_linear;
uniform vec4 older_uv = vec4(0.0, 0.0, 1.0, 1.0);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

float inside(vec2 p, float corner) {
	vec2 q = abs(p - extent * 0.5) - (extent * 0.5 - corner);
	return corner - length(max(q, 0.0)) - min(max(q.x, q.y), 0.0);
}

void fragment() {
	vec4 ink = COLOR;
	float grain = texture(fibre, at / 190.0).g;
	float water = texture(fibre, at / spread).r * 0.68 + texture(fibre, at.yx / (spread * 0.43) + 0.31).r * 0.32;
	float reach = inside(at, soak * 1.4) - stray * water;
	float wet = smoothstep(0.0, soak, reach);
	float dry = clamp(wet + (grain - 0.5) * 0.5 * wet * (1.0 - wet), 0.0, 1.0);
	float pool = smoothstep(0.05, 0.45, wet) * (1.0 - smoothstep(0.45, 0.95, wet));
	float drift = texture(fibre, at / 640.0 + 0.17).r * 0.8 + water * 0.2;
	float soaked = 1.0;
	if (bloom < 1.0) {
		float drift = texture(fibre, at / 640.0 + 0.17).r * 0.8 + water * 0.2;
		float far = length((at - extent * vec2(0.5, 0.34)) / extent.y) + (drift - 0.5) * 0.55;
		float front = bloom * 1.42 - far;
		soaked = smoothstep(0.0, 0.17, front);
		vec2 place = at / extent;
		vec3 last = texture(before, before_uv.xy + place * before_uv.zw).rgb;
		if (has_older > 0.5) {
			last = mix(texture(older, older_uv.xy + place * older_uv.zw).rgb, last, smoothstep(0.0, 0.17, older_bloom * 1.42 - far));
		}
		ink.rgb = mix(last, ink.rgb, max(soaked, 1.0 - has_before));
		dry *= max(soaked, has_before);
		pool += 1.6 * soaked * (1.0 - smoothstep(0.12, 0.34, front));
	}
	vec3 page = vec3(0.985, 0.925, 0.80);
	vec3 printed = mix(ink.rgb, ink.rgb * page, 0.45);
	printed = mix(printed, page, 0.025);
	printed *= 1.0 + (grain - 0.5) * 0.13;
	printed *= 1.0 - 0.10 * pool;
	printed *= 1.0 - fold_shade * exp(-(extent.x - at.x) / fold_reach);
	COLOR = vec4(printed, ink.a * dry);
}
