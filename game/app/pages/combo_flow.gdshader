shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D lattice : filter_linear, repeat_enable;
uniform vec4 aura : source_color;
uniform vec4 light : source_color;
uniform float age;
uniform float pulse;
uniform float strength;
uniform int style;

float value_at(vec2 p) {
	vec2 f = fract(p);
	return texture(lattice,(floor(p)+f*f*(3.0-2.0*f)+0.5)/vec2(textureSize(lattice,0))).r;
}

void fragment() {
	vec2 p = (UV-0.5)*vec2(720.0,640.0);
	float x = abs(p.x)/360.0;
	float y = abs(p.y);
	float top = step(p.y,0.0);
	float border = 1.0-smoothstep(205.0,319.0,y);
	float wake = smoothstep(-0.20,0.025,age-x*0.16);
	float wash = (1.0-smoothstep(65.0,270.0,y))*border;
	float center = length((p+vec2(0.0,153.0))*vec2(0.63,1.0));
	float halo = 1.0-smoothstep(0.0,165.0,center);
	float opacity = 0.90*border;
	vec3 rgb = vec3(0.014,0.019,0.068)*opacity;
	rgb += aura.rgb*(wash*0.22+halo*0.36)*(0.48+pulse*0.52);
	float sweep = smoothstep(0.18,0.69,age);
	float path = 80.0 + top*52.0*(1.0-x)+sin(3.14159*x)*28.0;
	float u = x*5.6-age*4.3+p.x*0.0018;
	float v = (y-path)*0.039-0.82*age+top*31.0;
	float drift = value_at(vec2(u*0.83,v*0.72+age*1.1+p.x*0.005))-0.5;
	float ridge = y-path+drift*43.0;
	float fog = 1.0-smoothstep(0.0,98.0,abs(ridge));
	vec2 uv = vec2(u,v)+vec2(1.3,1.74)*drift;
	float wisp = value_at(uv*1.72+vec2(-1.22,1.4)*age);
	float density = (0.07+wisp*0.43+0.32*pulse)*fog*fog;
	if (style==1) {
		// Two jets peel off the crest, turn up at the sides and break into thinner tongues.
		float tip = smoothstep(0.33,1.0,x);
		vec2 flame = uv+vec2(-3.9,-1.2)*age;
		flame.y -= tip*tip*(2.8+0.85*sin(age*11.0));
		float turbulence = value_at(flame*1.43+vec2(wisp,-drift)*1.5);
		float filaments = value_at(flame*3.4+vec2(wisp*1.6,turbulence*1.85));
		float heat = turbulence*0.58 + filaments*0.25 + wisp*0.17;
		float curl = ridge + (0.5-heat)*(85.0+55.0*tip)-tip*tip*(39.0+42.0*top);
		float breath = 1.0-smoothstep(0.52,1.23,age-x*0.19);
		float pressure = (0.64+0.36*pulse)*breath;
		float fire = clamp(0.45+0.75*heat-abs(curl)/(32.0+pressure*44.0+top*10.0)-tip*0.23,0.0,1.0);
		float fringe = smoothstep(0.08,0.43,fire);
		vec3 ember = mix(vec3(0.98,0.07,0.005),vec3(1.0,0.53,0.01),smoothstep(0.25,0.62,fire));
		ember = mix(ember,vec3(1.0,0.98,0.58),smoothstep(0.56,0.93,fire));
		float fuel = wake*breath*border*(0.82+top*0.18);
		rgb += (ember*fringe + vec3(0.43,0.06,0.0)*fire)*fuel;
		opacity = mix(opacity,1.0,fuel*fringe);
	} else {
		float calm = 1.0-smoothstep(0.76,1.53,age);
		float build = smoothstep(-0.17,0.29,age-x*0.086);
		vec2 flow = p * vec2(0.009,0.014) + vec2(-0.53,0.46)*age;
		vec2 curl = vec2(value_at(flow),value_at(flow*1.4+11.1))-0.5;
		float vapor = value_at(flow*2.1+curl*2.9-vec2(0.0,age*0.95));
		float lace = value_at(flow*5.7+vec2(vapor,drift)*3.1);
		float clouds = (vapor*0.59+lace*0.23+wisp*0.18);
		float t = smoothstep(0.15,0.72,clouds)*smoothstep(0.0,0.18,wake);
		float rim = smoothstep(0.37,0.9,clouds)*fog;
		density *= (0.2+clouds*0.36)*(0.32+0.68*calm);
		t *= 0.33+0.67*build*calm;
		rim *= 0.22+0.78*build*calm;
		rgb += aura.rgb*t*wash*(0.09+0.18*pulse);
		if (style==2) {
			float crack = smoothstep(0.5,0.63,age)*(1.0-smoothstep(0.68,1.19,age));
			float front = y-72.0-smoothstep(0.55,1.15,age)*156.0+curl.y*63.0;
			float rime = 1.0-smoothstep(0.0,86.0,abs(front));
			float focus = 1.0-smoothstep(0.,78.,abs(center-(58.+180.*(1.-smoothstep(-0.18,0.52,age)))));
			float gather = focus*(1.-smoothstep(0.53,0.72,age))*smoothstep(-0.19,0.28,age);
			rgb += vec3(0.36,0.78,1.0)*(rim*0.33+gather*(0.11+0.43*vapor)+rime*t*crack*(0.32+lace*0.22))*border;
		} else if (style==3) {
			float crackle = (0.85+0.15*sin(73.0*age))*pulse;
			t *= 0.55+0.53*crackle;
			float current = 1.0-smoothstep(0.0,0.115,abs(clouds-0.57));
			rgb *= 0.7;
			rgb += mix(vec3(0.11,0.15,0.56),vec3(0.64,0.23,0.98),vapor)*t*border*(0.21+crackle*0.19);
			rgb += vec3(0.32,0.47,1.0)*current*rim*(0.2+0.36*crackle)*border;
		} else if (style==8 || style==12 || style==9) {
			float beams = value_at(vec2(p.x*0.032-p.y*0.015-age*1.68,1.0+age*0.4));
			float curtain = (beams*beams+0.04)*t*(0.38+0.39*pulse);
			rgb += light.rgb*(curtain*wash*0.61+rim*0.16)*border;
		} else {
			rgb += mix(aura.rgb,light.rgb,lace)*rim*0.37*border;
		}
		float rush = (1.0-smoothstep(0.0,0.28,abs(sweep-x)))*(1.0-sweep);
		rgb += light.rgb*rush*fog*fog*0.21;
	}
	rgb += aura.rgb*(density*wake*border);
	COLOR = vec4(rgb,opacity)*strength;
}
