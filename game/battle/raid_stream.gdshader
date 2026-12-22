shader_type canvas_item;
render_mode unshaded;

// 입 → 발판과 발판 → 가슴이 같은 두 끝을 따라 휜다. span 밖으로 불길이 미리 닿지 않게 한다.
uniform vec4 hue : source_color;
uniform float clock;
uniform float bend;
uniform vec2 hero;
uniform vec2 guard;
uniform float aspect;
uniform vec2 rise_dir;
uniform float source_angle;
#include "res://game/battle/raid_fire.gdshaderinc"
uniform float power = 1.0;
uniform float contact = 0.0;
// 용의 입에서 나온 뒤의 시간. 첫 착탄이 1이며 분사 중에는 계속 흐른다.
uniform float flight = 0.0;
uniform bool returning;
uniform vec2 span = vec2(0.0);
uniform sampler2D lattice : filter_linear, repeat_enable;
varying float along;

// 발판에 닿은 뒤에만 외피가 착탄점 너머로 말려 나간다. 중앙 심과 반사광의 끝은 그대로 둔다.
void vertex() {
	float skirt = returning ? 0.0 : contact*0.54/max(aspect,0.66);
	VERTEX.x *= 1.0+skirt;
	along = mix(span.x,span.y,UV.x*(1.0+skirt));
}

// 되울림은 두 줄의 나선이 심장으로 모인다.
vec4 echo(float x, float v) {
	float travel = x * 21.0 - clock * 30.0;
	float rise = x * (1.0 - x) * 4.0;
	float wave = sin(travel * 0.55) * 0.78 + sin(travel * 1.29 + clock * 7.0) * 0.22;
	float y = v + (bend * 0.38 + wave * 0.085) * rise;
	float head = 1.0 - smoothstep(0.0, 0.085, abs(span.y - x));
	float ribbon = smoothstep(0.012, 0.065, abs(abs(y) - abs(wave) * rise * 0.42));
	float rim = min(abs(y) / (0.14 + head * 0.09), ribbon * 2.0 + 0.35);
	float gate = smoothstep(span.x, span.x + 0.062, x) * (1.0 - smoothstep(span.y - 0.045, span.y, x));
	float core = 1.0 - smoothstep(0.19, 0.64, rim);
	float flame = 1.0 - smoothstep(0.63, 1.25, rim);
	float glow = 1.0 - smoothstep(0.0, 0.58, abs(y));
	vec3 col = mix(hue.rgb * vec3(0.47, 0.83, 1.0), hue.rgb, flame);
	col = mix(col, vec3(1.0, 0.99, 0.86), core);
	return vec4(col, gate * max(flame, glow * 0.64));
}

// 화염 본류에서 흩어지는 불씨. 진행 방향 속력과 부력을 따로 적용한다.
float embers(vec2 uv) {
	vec2 cell = floor(uv);
	float seed = textureLod(lattice,(cell+0.5)/256.0,0.0).r;
	vec2 p = fract(uv) - vec2(0.5,0.2+seed*0.55);
	p.y += p.x * (seed - 0.65) * 0.81;
	return smoothstep(0.62,0.95,seed)*(1.0-smoothstep(0.014,0.107,dot(p,p*vec2(1.0,5.8))));
}

// 발사축을 따라 길어지는 원뿔을 관통하며 앞뒤로 5개 지점의 가스 밀도와 열을 적분한다.
// 입에서 나온 시각을 따라 공간을 이동시켜, 불꽃이 전진하면서 작은 소용돌이로 갈라진다.
vec4 breath(float x, float v) {
	float t = clock;
	float progress = smoothstep(0.06,0.82,x);
	float swell = smoothstep(0.0,0.28,x);
	float tip = (span.y-x)*aspect;
	float arc = 4.0*x*max(0.0,1.0-x);
	float source = source_angle;
	// 고온의 심은 빠르게 전진하고 가장자리만 공기 저항을 받는다.
	// 매 프레임 바뀌는 길이를 경과 시간에 곱하지 않아, 고개를 틀 때 무늬가 역주행하지 않는다.
	float age = x-1.26*flight;
	float surge = sin(13.3*age+source) + 0.49*sin(20.6*age+1.74);
	float pressure = 0.105*surge*(0.30+0.70*swell);
	float blast = 1.0-smoothstep(0.76,1.06,flight);
	float radius = (0.064+0.092*swell+0.208*progress+0.076*min(x*x,1.0))*(1.0+pressure);
	float tube = v + bend*0.074*arc;
	float lateral = abs(tube);
	float gate = smoothstep(0.0,0.016,x) * (1.0-smoothstep(0.76,1.0,abs(v)));
	if (span.x > 0.0) {
		gate *= smoothstep(0.0,0.16,x-span.x);
	}
	// 불꽃이 닿지 않는 영역은 깊이 계산을 생략한다.
	float outer = radius*1.91+0.11;
	if (lateral > outer || gate < 0.001) {
		return vec4(0.0);
	}
	float gas = x*clamp(0.93+aspect*0.22,1.0,1.4)-1.41*flight;
	vec3 vel = turbulence(vec3(gas*3.45+source,source+v*2.7,t*1.12+source)).xyz;
	float wind = tube + radius*(vel.x*0.27+vel.z*0.15)*swell;
	float plume = smoothstep(0.05,0.63,lateral)*progress;
	float lift = 0.25*plume;
	vec3 q = vec3((gas - rise_dir.x*lift)*4.46+source,
			(wind-rise_dir.y*lift)*7.1 + source, source+t*1.68);
	q.xy += vec2(1.64*wind*wind, vel.y*swell*0.42);
	float heat = 0.0;
	float filaments = 0.0;
	float density = 0.0;
	float sheath = 0.0;
	// 앞머리를 반구로 깎고, 바깥으로 말리는 가스가 심보다 먼저 흩어지게 한다.
	// 화면 사각형의 끝에 닿기 전에 각 가닥이 서로 다른 길이로 얇아진다.
	float shell = clamp(abs(wind)/radius,0.0,1.8);
	float fringe = smoothstep(0.15,1.10,shell);
	float rolling = 0.48*vel.y+0.52*vel.x;
	float reach = tip+contact*(0.24+0.24*vel.z+0.13*vel.x);
	float cap = reach - radius*(0.38*shell*shell+fringe*(0.14+rolling*0.78))+vel.x*0.056;
	float head = 1.0 - smoothstep(-0.04,min(0.148,0.134*aspect)*(1.0-0.48*blast),cap);
	float split = 0.47+0.64*swell+0.32*fringe;
	// 다섯 겹은 서로 다른 깊이에서 같은 난류장을 통과한다.
	for (int i=0; i<5; ++i) {
		float z = (float(i)-2.0)*0.44;
		vec3 p = q + vec3(z*z*radius*2.3,0.0,z*radius*4.1);
		vec3 flame = eddies(p,t);
		filaments += flame.y*(0.50-0.37*abs(z));
		float y = wind/radius + flame.z*0.55*split;
		float r = sqrt(y*y + z*z);
		float fill = 1.0-r + split*flame.x - head*(1.14+0.24*flame.y);
		float fuel = max(0.0,fill + flame.y*0.32 + 0.05);
		float opacity = smoothstep(-0.16,0.54,fill);
		density += opacity;
		heat += opacity*fuel;
		sheath += smoothstep(-0.46,0.22,fill)*(0.5+flame.y*0.51);
	}
	// 난류의 밀도가 일시적으로 낮아져도 고압의 심은 입에서 전진부까지 이어진다.
	float ribbon = wind/radius + 0.086*sin(7.6*age+source)*swell;
	float spine = exp2(-7.2*ribbon*ribbon)*smoothstep(-0.052,0.055,reach);
	float spear = blast*exp2(-13.0*ribbon*ribbon);
	float depth = 1.0-exp2(-density*1.06-spine*3.7);
	float brightness = 0.048*depth + 0.18*heat + 0.029*density;
	brightness = max(brightness+spine*0.17,spine*(1.13-0.32*x))+filaments*0.21;
	brightness += 0.116*surge*swell + 0.19*exp2(-37.0*tip*tip)*swell + 0.33*spear;
	float falloff = max(0.0,1.0-lateral/outer);
	float corona = (falloff*falloff*0.49+sheath*0.11)*(1.0-head);
	float sparks = embers(vec2((x-flight*1.38)*6.6, v*14.0+source+vel.z*0.73))
		*swell*smoothstep(0.19,0.48,lateral);
	// 축을 타고 앞서가는 얇은 연소층. 외피가 식어 찢긴 자리에 진한 주홍빛이 비친다.
	float strand = sin(6.7*age+source+wind*3.4+vel.z*1.85);
	float sheet = abs(ribbon + strand*0.25 - vel.y*0.26+filaments*0.13);
	float glint = exp2(-18.0*sheet*sheet)*swell*sheath;
	vec3 color = mix(vec3(0.94,0.158,0.012),radiance(brightness+0.094*glint),depth);
	color += vec3(0.083,0.015,0.002)*sheath;
	color = mix(color,vec3(1.0,0.79,0.22),sparks);
	float feather = smoothstep(-0.10,0.122,cap+vel.z*0.119);
	float alpha = max(sparks,max(depth,corona)*max(feather,spine));
	// 빠른 불티는 본류와 떨어진 가는 궤적을 남긴다. 앞머리보다 먼저 착탄하지 않는다.
	float vane = abs(lateral/(radius+0.015)-1.15+0.25*vel.y);
	float threads = embers(vec2(age*3.9+source, tube*24.0+vel.z))*smoothstep(0.0,0.3,x)
			*(1.0-smoothstep(0.23,0.68,vane));
	color = mix(color,vec3(1.0,0.88,0.42),threads);
	alpha = max(alpha,threads);
	float edge = tip+0.52*contact;
	alpha *= smoothstep(0.0,0.076+0.21*fringe-0.047*spear,edge)*(1.0-smoothstep(outer*0.78,outer,lateral));
	return vec4(color,alpha*gate);
}

void fragment() {
	float x = along;
	float y = UV.y*2.0 - 1.0;
	vec4 fire = returning ? echo(x,y) : breath(x,y);
	float clear = smoothstep(0.54,1.44,length((SCREEN_UV-hero)*guard));
	fire.a *= power * (0.20 + 0.80*clear);
	COLOR = fire;
}
