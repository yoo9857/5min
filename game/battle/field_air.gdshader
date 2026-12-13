shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 paint : source_color;
uniform int kind;
varying float opacity;
varying float phase;

float rnd(float t) {
	return fract(sin(t * 13.93 + 2.8) * 3854.19);
}

void vertex() {
	float seed = float(INSTANCE_ID) + 7.0;
	float m = rnd(seed + 8.0);
	float a = seed * 0.44 + TIME * (0.7 + m);
	bool rain = kind == 4;
	bool fall = rain || kind == 2;
	float speed = rain ? 2.3 : (kind == 2 ? 0.15 : 0.084);
	float age = fract(rnd(seed + 25.0) + TIME * speed * (0.85 + 0.33 * m));
	vec2 wind = rain ? vec2(-1.2, 0.24) * age : vec2(0.32 * TIME + sin(a), 0.37 * cos(a));
	vec2 box = vec2(25.0, 38.0);
	vec2 grid = vec2(rnd(seed), rnd(seed + 3.2)) * box + wind;
	vec2 center = CAMERA_POSITION_WORLD.xz - vec2(0.0, 16.0);
	vec2 off = mod(grid - center + box * 0.5, box) - box * 0.5;
	vec2 ground = off + center;
	float height = kind == 1 ? 1.1 + 0.55 * sin(a) + 1.5 * m : (fall ? 1.0-age : age) * (rain ? 9.0 : 5.5);
	vec3 pos = vec3(ground.x, height, ground.y);
	float side = (kind == 2 ? 0.26 : 0.38) * (0.5 + 0.8 * m);
	vec2 delta = VERTEX.xy * (rain ? vec2(0.034, 0.92) : vec2(side));
	if (rain) {
		delta.x += delta.y * 0.18;
	} else if (kind == 2) {
		delta *= vec2(0.4 + 0.6 * abs(sin(a*2.65)), 1.0);
		delta = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * delta;
	}
	vec2 fade = smoothstep(vec2(0.0), vec2(2.9), box*0.5 - abs(off));
	opacity = fade.x * fade.y * smoothstep(0.0, 0.16, age) * smoothstep(0.0, 0.20, 1.0-age);
	opacity *= rain ? 0.44 : 0.76 + 0.24*sin(a*2.0);
	phase = a;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(pos, 1.0) + vec4(delta, 0.0, 0.0));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	vec3 ink = paint.rgb;
	float strength;
	if (kind == 4) {
		strength = (1.0-abs(q.x)) * (1.0-abs(q.y));
	} else if (kind == 2) {
		float v = q.x + 0.34 * (1.0-q.y*q.y);
		strength = 1.0 - smoothstep(0.9, 1.0, abs(v)*1.8 + q.y*q.y);
		ink *= 0.8 + 0.35 * step(0.0, v) + 0.25*sin(phase);
	} else {
		float spark = 1.0 - smoothstep(0.045, 0.26, d);
		strength = spark + 0.48 * pow(max(0.0, 1.0 - d), 2.4);
		ink = mix(ink * 2.4, vec3(2.1, 2.0, 1.6), spark * 0.55);
	}
	ALBEDO = ink;
	ALPHA = clamp(opacity * strength, 0.0, 1.0);
}
