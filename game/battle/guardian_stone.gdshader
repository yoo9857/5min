shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D stone : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 magic : source_color = vec4(0.35, 0.9, 1.0, 1.0);
uniform float health = 1.0;
uniform float charge = 0.0;
uniform float impact = 0.0;

void vertex() {
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	vec4 point = base + vec4(VERTEX.xy, 0.0, 0.0);
	point.xyz *= 1.0 - 0.65 / max(1.0, -base.z);
	POSITION = PROJECTION_MATRIX * point;
}

void fragment() {
	vec4 sample_rgba = texture(stone, UV, -0.48);
	if (sample_rgba.a < 0.42) { discard; }
	vec3 paint = sample_rgba.rgb;
	float breath = 0.5 + 0.5 * sin(TIME * 2.55);
	vec2 star = UV - vec2(0.49, 0.312);
	float gem = (1.0 - smoothstep(0.182, 0.20, abs(star.x) + abs(star.y) * 0.65));
	float sweep = 1.0 - smoothstep(0.0, 0.055, abs(UV.y + 0.33 * UV.x - fract(TIME * 0.28) * 1.75));
	float white = smoothstep(0.46, 0.97, paint.r);
	float value = dot(paint, vec3(0.23, 0.57, 0.20));
	vec3 light = magic.rgb * (value * 1.27 + 0.09);
	vec3 facets = mix(paint, light, smoothstep(0.0, 0.7, 1.0 - health) * (1.0 - white));
	facets += magic.rgb * (sweep * 0.57 + breath * 0.14 + charge * 0.13) * (0.35 + value);
	float cross_light = exp(-min(abs(star.x), abs(star.y)) * 160.0) * exp(-length(star) * 9.5);
	facets += vec3(1.0, 0.84, 0.38) * cross_light * (0.6 + 1.6 * breath + 1.8 * charge);
	paint *= 1.0 - 0.28 * smoothstep(0.74, 1.0, UV.y);
	paint = mix(paint, facets, gem);
	vec3 hit = impact > 0.0 ? vec3(1.0, 0.21, 0.048) : vec3(0.16, 1.0, 0.44);
	paint += hit * abs(impact) * (0.19 + 0.63 * gem);
	// Fractures follow the crystal facets and recede when the stone is restored.
	float line = abs(star.x + 0.28 * star.y - abs(star.y + 0.04) * 0.46 + 0.035 + 0.018 * abs(sin(star.y * 51.0)));
	float split = 1.0 - smoothstep(0.003, 0.008, line);
	paint *= 1.0 - 0.87 * split * gem * (1.0 - smoothstep(0.14, 0.36, health));
	if (health <= 0.0) {
		paint = vec3(value) * vec3(0.32, 0.31, 0.35) * (1.0 - 0.96 * split * gem);
	}
	ALBEDO = paint;
}
