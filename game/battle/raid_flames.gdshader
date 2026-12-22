shader_type canvas_item;
render_mode unshaded;

// All descending fireballs, rising jets and streaks share one batch and one noise texture.
uniform sampler2D lattice : filter_linear, repeat_enable;
#include "res://game/battle/raid_fire.gdshaderinc"
uniform float clock;
uniform vec2 hero;
uniform vec2 protect;
varying vec4 fx;

void vertex() {
	fx = INSTANCE_CUSTOM;
	VERTEX = UV - 0.5;
}

float n(vec2 p) {
	vec2 b = fract(p);
	return textureLod(lattice,(floor(p)+b*b*(3.0-2.0*b)+0.5)/256.0,0.0).r;
}

vec4 flame(float heat, float fog, float sparks) {
	float gas = smoothstep(-0.32,0.39,heat);
	vec3 rgb = mix(vec3(0.82,0.169,0.015), radiance(heat*1.15+0.23),gas);
	float diffuse = smoothstep(-0.61,0.12,heat)*0.22;
	return vec4(mix(rgb,vec3(1.0,0.82,0.22),sparks),max(max(gas,0.52*fog+diffuse),sparks));
}

void fragment() {
	float x = UV.x*2.0-1.0;
	float h = 1.0-UV.y;
	float k = fx.y;
	float seed = fx.z*47.0;
	bool smoke = fx.x > 2.5;
	bool streak = fx.x > 1.5 && !smoke;
	bool stone = fx.x < 0.5;
	vec3 spin = eddies(vec3(h*6.1-clock*8.1+x*x, x*3.66+seed, seed+clock*1.72),clock);
	float curls = spin.x+0.35*spin.y;
	float v = abs(x+spin.z*h*0.61);
	float gate = smoothstep(0.0,0.12,h)*(1.0-smoothstep(0.73,1.0,h));
	float heat;
	float glow;
	if (streak) {
		float cut = abs(x-0.07*sin(h*PI)*sin(seed) + 0.14*curls);
		float reach = max(0.0, sin(h*PI));
		float edge = max(0.04,reach*(0.48+0.25*curls));
		float tip = smoothstep(0.0,0.18,k) - UV.y;
		float blade = smoothstep(-0.1,0.02,tip);
		heat = (1.12-0.88*k-cut/edge+0.64*curls)*blade-(1.0-blade);
		glow = (1.0-smoothstep(0.0,0.91,cut))*blade*reach;
		gate = smoothstep(0.0,0.44,reach);
	} else if (stone) {
		vec2 orb = vec2(x,(h-0.16)*4.1);
		vec2 swirl = orb*3.9+seed+clock*vec2(1.2,2.6);
		float crust = n(swirl+0.71*spin.xy);
		float molten = n(swirl*2.45+vec2(crust,spin.z)*2.6);
		float body = 1.23-length(orb)*2.46+0.94*(crust-0.5)+spin.z*0.50+0.48*(molten-0.5);
		float tail = 0.98-v*1.86-h*1.09+curls*1.06+spin.y*0.44;
		heat = max(body,tail-1.6*(1.0-smoothstep(0.07,0.21,h)));
		glow = 0.81*(1.0-smoothstep(0.0,1.0,length(vec2(v,(h-0.19)*2.0))+0.25*spin.z));
		gate = smoothstep(0.0,0.074,h)*(1.0-smoothstep(0.62,1.0,h));
	} else {
		heat = 1.19-v*1.55-h*1.43+curls*(0.69+0.53*h)-k*0.65;
		glow = max(0.0,1.1-v-h*0.97);
	}
	float speck = smoothstep(0.38,0.54,spin.y)*smoothstep(0.21,0.45,spin.z);
	vec4 result = flame(heat,glow,speck);
	if (smoke) {
		// 충돌해 퍼진 연소 가스가 떠오르면서 불씨만 남긴다.
		float ash = (1.0-length(vec2(v*1.13,(h-0.39)*1.94))) + spin.x*0.81 + spin.y*0.42;
		float density = smoothstep(-0.17,0.84,ash)*(1.0-smoothstep(0.41,0.97,k));
		vec3 soot = mix(vec3(0.108,0.066,0.093),vec3(0.63,0.34,0.17),clamp(0.85-k+spin.z,0.0,1.0));
		soot += vec3(0.8,0.19,0.02)*(1.0-k)*(1.0-h);
		result = vec4(mix(soot,vec3(1.0,0.68,0.20),speck),max(density*0.62,speck));
	}
	float headroom = smoothstep(0.68,1.45,length((SCREEN_UV-hero)*protect));
	float visibility = stone ? 0.46 : 0.16;
	result.a *= gate*fx.w*(1.0-smoothstep(0.82,0.99,abs(x)))*mix(visibility,1.0,headroom);
	COLOR = result;
}
