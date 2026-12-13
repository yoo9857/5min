shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// UV.x = distance along the flow (world units), UV.y = 0 at one bank, 0.5 at the middle, 1 at the other bank.
// Ponds use UV.y = 0.5 at the centre and 1.0 on the rim, so the same depth / foam rules apply.

uniform vec4 shallow_color : source_color = vec4(0.42, 0.82, 0.86, 0.35);
uniform vec4 deep_color : source_color = vec4(0.12, 0.42, 0.78, 0.78);
uniform vec4 foam_color : source_color = vec4(0.96, 1.0, 1.0, 0.95);
uniform vec4 sparkle_color : source_color = vec4(1.0, 1.0, 0.92, 1.0);
uniform float flow_speed = 0.45;
uniform bool pond;
varying vec2 surface;

void vertex() {
	surface = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	mat2 turn = mat2(vec2(0.8,0.6),vec2(-0.6,0.8));
	vec2 q = turn * p * 2.03 + 1.7;
	return noise(p) * 0.5 + noise(q) * 0.3 + noise(turn * q * 2.02 + 4.3) * 0.2;
}

void fragment() {
	vec2 p = pond ? surface : vec2(UV.x, UV.y * 3.0);
	float across = abs(UV.y - 0.5) * 2.0;
	if (!pond) {
		// Keep small inlets fixed on the bank while the foam moves along it.
		float bank = 0.76 * noise(surface * 0.77) + 0.24 * noise(surface * 3.3);
		across += 0.15 * bank * smoothstep(0.59, 1.0, across);
	}
	float depth = 1.0 - smoothstep(0.22, 1.0, across);
	float speed = pond ? 0.084 : flow_speed;
	vec2 flow_a = p * vec2(0.9, 1.0) + vec2(-TIME * speed, 0.0);
	vec2 flow_b = p * vec2(1.7, 2.2) + vec2(-TIME * speed * 1.6, TIME * 0.07);
	float ripple = fbm(flow_a * 1.6) * 0.6 + fbm(flow_b * 1.3) * 0.4;
	float streak = smoothstep(0.62,0.73,noise(flow_a * vec2(1.25,7.4) + 3.0*ripple)) * depth;

	vec4 c = mix(shallow_color, deep_color, clamp(depth * (0.61 + ripple * 0.68),0.0,1.0));
	c.rgb *= 0.69 + 0.52 * noise(surface * 0.67 + 0.1 * ripple);
	c.rgb += (ripple - 0.5) * 0.08;

	float sparkle = smoothstep(0.8, 0.86, fbm(flow_b * 3.0 + vec2(TIME * 0.3, 0.0))) * depth;
	float fleck = smoothstep(0.61,0.73,noise(surface * vec2(1.9,8.0) + vec2(0.0,0.36*TIME) + ripple*2.7));
	c = mix(c, sparkle_color, max(sparkle, streak * (pond ? 0.024 : 0.12) + fleck * 0.072 * depth));
	float breaking = noise(surface * 3.75 + vec2(-speed*TIME,0.05*TIME));
	float edge = 0.86 + 0.17*(breaking - 0.5) + 0.028*sin(TIME*1.8+p.x);
	float foam = (1.0 - smoothstep(0.01,0.063,abs(across-edge))) * smoothstep(0.37,0.75,breaking);
	c = mix(c, foam_color, foam * (pond ? 0.30 : 0.71));

	ALBEDO = c.rgb;
	ALPHA = c.a * (1.0 - smoothstep(0.84, 1.0, across));
}
