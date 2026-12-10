shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// UV.x = distance along the flow (world units), UV.y = 0 at one bank, 0.5 at the middle, 1 at the other bank.
// Ponds use UV.y = 0.5 at the centre and 1.0 on the rim, so the same depth / foam rules apply.

uniform vec4 shallow_color : source_color = vec4(0.42, 0.82, 0.86, 0.35);
uniform vec4 deep_color : source_color = vec4(0.12, 0.42, 0.78, 0.78);
uniform vec4 foam_color : source_color = vec4(0.96, 1.0, 1.0, 0.95);
uniform vec4 sparkle_color : source_color = vec4(1.0, 1.0, 0.92, 1.0);
uniform float flow_speed = 0.45;
uniform float foam_width = 0.16;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.03 + 1.7) * 0.3 + noise(p * 4.1 + 4.3) * 0.2;
}

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float depth = 1.0 - smoothstep(0.0, 1.0, across);
	vec2 p = vec2(UV.x, UV.y * 3.0);
	vec2 flow_a = p * vec2(0.9, 1.0) + vec2(-TIME * flow_speed, 0.0);
	vec2 flow_b = p * vec2(1.7, 2.2) + vec2(-TIME * flow_speed * 1.6, TIME * 0.07);
	float ripple = fbm(flow_a * 1.6) * 0.6 + fbm(flow_b * 1.3) * 0.4;
	float dx = fbm(flow_a * 1.6 + vec2(0.05, 0.0)) - fbm(flow_a * 1.6);
	float streak = smoothstep(0.012, 0.03, dx) * depth;

	vec4 c = mix(shallow_color, deep_color, depth * (0.75 + ripple * 0.5));
	c.rgb += (ripple - 0.5) * 0.08;

	float sparkle = smoothstep(0.8, 0.86, fbm(flow_b * 3.0 + vec2(TIME * 0.3, 0.0))) * depth;
	c = mix(c, sparkle_color, max(sparkle, streak * 0.35));

	float foam_noise = fbm(vec2(UV.x * 2.5 - TIME * flow_speed * 0.6, UV.y * 9.0 + TIME * 0.2));
	float foam_edge = 1.0 - foam_width - foam_noise * 0.12;
	float foam = smoothstep(foam_edge - 0.05, foam_edge + 0.02, across) * (0.55 + foam_noise * 0.45);
	c = mix(c, foam_color, foam);

	ALBEDO = c.rgb;
	ALPHA = c.a * (1.0 - smoothstep(0.93, 1.0, across)) + foam * 0.2;
}
