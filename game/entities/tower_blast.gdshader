shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Source painting for the cannon: isolate the painted flame and a smoke plume.
// They animate independently of the stationary parapet and the impact at the target.
uniform sampler2D flame : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D smoke : source_color, filter_linear_mipmap, repeat_disable;
uniform int mode = 0;
uniform float progress = 0.0;
uniform float angle = 0.0;
uniform float seed = 0.0;
uniform float pull = 0.9;
uniform vec4 tint : source_color = vec4(1.0, 0.56, 0.18, 1.0);

void vertex() {
	if (mode == 3) {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	} else {
		vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		vec3 pos = center - normalize(center) * pull + vec3(VERTEX.x * sx, VERTEX.y * sy, 0.0);
		POSITION = PROJECTION_MATRIX * vec4(pos, 1.0);
	}
}

vec2 rot2(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x + s * v.y, -s * v.x + c * v.y);
}


vec4 plume(vec2 q,float t) {
	float facing = sign(cos(angle));
	vec2 a = rot2(vec2(q.x*facing,q.y), angle * facing - (facing < 0.0 ? PI : 0.0));
	float growth = 0.56 + 0.44 * smoothstep(0.0,0.17,t);
	vec2 fire_uv = vec2(419.0,164.0) + vec2(a.x,-a.y) * (235.0/growth);
	vec4 fire = texture(flame,fire_uv / vec2(660.0,448.0));
	float aperture = smoothstep(-0.035,0.044,a.x) * (1.0-smoothstep(0.08,0.17,abs(a.y) - a.x * 0.79));
	fire.a *= aperture * (1.0 - smoothstep(0.10,0.39,t));
	vec2 s = vec2(q.x*facing,q.y) - vec2(t*0.18,t*t*0.34);
	vec2 fog_uv = vec2(422.0,176.0) + vec2(s.x,-s.y) * (318.0 - 130.0*t);
	vec4 fog = texture(smoke,fog_uv / vec2(660.0,448.0));
	fog.a *= smoothstep(0.06,0.18,s.x) * (1.0 - smoothstep(0.08,0.18,abs(s.y)-0.5*s.x));
	fog.a *= 0.72 * smoothstep(0.07,0.34,t) * (1.0 - smoothstep(0.36,1.0,t));
	float alpha = fire.a + (1.0-fire.a)*fog.a;
	return vec4(mix(fog.rgb,fire.rgb,fire.a / max(0.001,alpha)), alpha);
}

vec4 bolt(vec2 p,float t) {
	// Warm cedar shaft and inked, split-tone steel, matching the loaded arrow.
	float y = abs(p.y);
	float aa = max(0.008, fwidth(y) * 0.6);
	float h = max(max(p.x - 0.58,0.22 - p.x),y - 0.35*(0.58-p.x));
	float stick = max(y - 0.049,abs(p.x+0.074) - 0.35);
	float vane = max(max(-0.53 - p.x,p.x+0.26),y - 0.05 + (p.x+0.24)*0.24);
	float outline = min(h,min(stick,vane));
	float mask = 1.0-smoothstep(0.018-aa,0.018+aa,outline);
	vec3 wood = mix(vec3(0.20,0.069,0.012),vec3(0.88,0.53,0.18),smoothstep(-0.019,0.032,p.y));
	vec3 steel = mix(vec3(0.27,0.27,0.25),vec3(0.98,0.92,0.70),smoothstep(-0.015,0.015,p.y));
	vec3 paint = mix(wood,steel,1.0-smoothstep(-aa,aa,h));
	paint = mix(paint,vec3(0.48,0.105,0.018),1.0-smoothstep(-aa,aa,vane));
	paint = mix(paint,vec3(0.038,0.016,0.006),smoothstep(-0.036-aa,-0.006,outline));
	float wind = (1.0-smoothstep(0.0,0.095,y)) * smoothstep(-0.98,-0.33,p.x) * (1.0-smoothstep(-0.3,0.09,p.x));
	return vec4(mix(vec3(1.0,0.66,0.18),paint,mask),max(wind * (0.68 + 0.2*t),mask));
}

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * vec2(1.0,-1.0);
	float t = clamp(progress,0.0,1.0);
	float r = length(q);
	vec4 fx = vec4(0.0);
	vec3 warm = mix(tint.rgb,vec3(1.0,0.92,0.63),0.70);
	if (mode == 0) {
		fx = plume(q,t);
	} else if (mode == 1) {
		vec2 v = rot2(q,angle);
		float b = length(v);
		float edge = 1.0-smoothstep(0.32,0.36,b);
		float light = length(q - vec2(-0.11,0.13));
		vec3 iron = mix(vec3(0.026,0.017,0.014),vec3(0.11,0.09,0.081),1.0-smoothstep(0.20,0.295,light));
		iron += vec3(0.18,0.15,0.11) * (1.0-smoothstep(0.10,0.18,light));
		iron += warm * (1.0-smoothstep(0.041,0.079,length(q-vec2(-0.10,0.16))));
		iron += vec3(0.71,0.18,0.018)*smoothstep(0.18,0.27,b)*(1.0-smoothstep(-0.28,0.06,v.x));
		iron = mix(iron,vec3(0.021,0.009,0.005),smoothstep(0.26,0.31,b));
		float tail = smoothstep(-1.0,-0.24,v.x)*(1.0-smoothstep(0.0,0.29,abs(v.y))) * step(v.x,0.0);
		fx = vec4(mix(vec3(1.0,0.39,0.063),iron,edge),max(tail*0.7,edge));
	} else if (mode == 2) {
		float a = atan(q.y,q.x) + seed * TAU;
		float rays = pow(0.5+0.5*cos(7.0*a + sin(3.0*a)),4.0);
		float scale = (0.38+0.53*rays)*(0.56+0.44*t);
		float spark = 1.0 - smoothstep(scale-0.07,scale,r);
		fx = vec4(mix(warm,vec3(1.0,0.98,0.87),spark), (spark + 0.45*(1.0-smoothstep(0.0,0.78,r))) * (1.0-smoothstep(0.01,1.0,t)));
	} else if (mode == 3) {
		float a = atan(q.y,q.x);
		float broken = 0.5+0.5*sin(7.0*a+sin(5.0*a)+seed*TAU);
		float radius = 0.20 + 0.71*(1.0-pow(1.0-t,5.0));
		float d = abs(r + 0.024*broken - radius);
		float dust = (1.0-smoothstep(0.002,0.058,d)) * (1.0-smoothstep(0.08,0.58,t))*broken;
		float charred = (1.0-smoothstep(0.0,0.53+0.07*broken,r))*(1.0-smoothstep(0.2,1.0,t));
		fx = vec4(mix(vec3(0.054,0.016,0.01),warm,dust), max(0.54*charred,0.62*dust));
	} else if (mode == 4) {
		vec2 p = q / (0.37 + 0.63*t);
		float distance_puff = min(length(p)-0.52,min(length(p-vec2(0.27,0.15))-0.38,length(p+vec2(0.34,0.05))-0.32));
		vec3 smoke_color = mix(vec3(0.28,0.20,0.15),vec3(0.94,0.79,0.58),smoothstep(-0.31,0.35,p.y));
		fx = vec4(smoke_color,0.67*(1.0-smoothstep(-0.08,0.06,distance_puff))*(1.0-t));
	} else if (mode == 6) {
		fx = bolt(rot2(q,angle) + vec2(0.38 * smoothstep(0.4,1.0,t),0.0),t);
	} else {
		vec2 p = rot2(q,angle);
		float dash = abs(abs(p.y) - (0.06+t*0.14) - 0.07*p.x);
		float streak = (1.0-smoothstep(0.0,0.035,dash))*smoothstep(-0.83,0.06,p.x)*(1.0-smoothstep(0.12,0.85,p.x));
		fx = vec4(warm,(streak+0.51*(1.0-smoothstep(0.0,0.39,r)))*(1.0-t));
	}
	if (fx.a < 0.008) { discard; }
	ALBEDO = fx.rgb;
	ALPHA = min(1.0,fx.a);
}
