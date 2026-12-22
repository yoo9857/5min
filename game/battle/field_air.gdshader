shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 paint : source_color;
uniform int kind;
varying float opacity;
varying float phase;
varying flat float fleck;

float rnd(float t) {
	return fract(sin(t * 13.93 + 2.8) * 3854.19);
}

void vertex() {
	float seed = float(INSTANCE_ID) + 7.0;
	float m = rnd(seed + 8.0);
	float variety = rnd(seed + 17.0);
	fleck = variety;
	float a = seed * 0.44 + TIME * (0.7 + m);
	bool rain = kind == 4;
	bool snow = kind == 5;
	bool leaf = kind == 2 || (kind == 0 && variety < 0.32);
	bool fall = rain || leaf || snow;
	float speed = rain ? 2.3 : (leaf ? 0.15 : (snow ? 0.24 + 0.16 * variety : 0.084));
	float age = fract(rnd(seed + 25.0) + TIME * speed * (0.85 + 0.33 * m));
	vec2 wind = rain ? vec2(-1.2, 0.24) * age : vec2(0.32 * TIME + sin(a), 0.37 * cos(a));
	if (snow) {
		float gust = 0.77 * sin(TIME * 1.33 + 0.7 * m) + 0.49 * cos(TIME * 0.65);
		wind = vec2(-TIME * (1.33 + 1.71 * m) + gust + 0.27 * sin(a * 2.5),0.41 * cos(a * 1.8));
	}
	vec2 box = vec2(25.0, 38.0);
	vec2 grid = vec2(rnd(seed), rnd(seed + 3.2)) * box + wind;
	vec2 center = CAMERA_POSITION_WORLD.xz - vec2(0.0, 16.0);
	vec2 off = mod(grid - center + box * 0.5, box) - box * 0.5;
	vec2 ground = off + center;
	float height = kind == 1 ? 1.1 + 0.55 * sin(a) + 1.5 * m : (fall ? 1.0-age : age) * (rain ? 9.0 : 5.5);
	vec3 pos = vec3(ground.x, height, ground.y);
	float side = (leaf ? 0.235 : 0.34) * (0.48 + 0.77 * m);
	vec2 delta = VERTEX.xy * (rain ? vec2(0.034, 0.92) : vec2(side));
	if (rain) {
		delta.x += delta.y * 0.18;
	} else if (snow) {
		delta *= vec2(0.28 + 0.39 * variety, 0.41 + 0.43 * variety);
		delta.x += delta.y * 0.61;
		pos.y *= 1.52;
	} else if (leaf) {
		float spin = 0.82*sin(2.65*a) + a*0.65;
		delta *= vec2(0.29 + 0.71 * abs(sin(a*2.65)), 1.0);
		delta = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * delta;
		pos.y += 0.22*cos(a*1.7);
	} else if (kind == 3) {
		delta *= vec2(0.55,1.27);
		delta.x += delta.y*0.34*sin(a);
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
	} else if (kind == 5) {
		strength = (1.0-smoothstep(0.09,0.91,d)) * (0.61 + 0.35 * fleck);
		ink = mix(ink,vec3(1.72,1.78,1.91),1.0-smoothstep(0.0,0.61,d));
	} else if (kind == 2 || (kind == 0 && fleck < 0.32)) {
		float v = q.x + 0.26 * (1.0-q.y*q.y);
		strength = 1.0 - smoothstep(0.69,0.98,abs(v)*1.71+q.y*q.y);
		ink = mix(ink,kind==2 ? vec3(0.85,0.24,0.041) : vec3(0.38,0.68,0.046),fract(fleck*3.21));
		ink *= 0.66+0.49*step(0.0,v)+0.19*sin(phase);
	} else {
		float spark = 1.0 - smoothstep(0.045,0.16+0.12*fleck,d);
		float halo = pow(max(0.0,1.0-d),2.4);
		strength = spark + (kind==1 ? 0.65 : 0.39)*halo;
		ink = mix(ink*1.95,vec3(1.98,1.82,1.22),spark*0.38);
		if (kind==1) {
			strength *= 0.73+0.27*cos(4.1*phase+2.0*fleck);
		}
	}
	ALBEDO = ink;
	ALPHA = clamp(opacity * strength, 0.0, 1.0);
}
