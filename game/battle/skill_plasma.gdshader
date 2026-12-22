shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// The hero's burning gas: the same turbulence volume and glow curve as the dragon's fire (raid_flames),
// drawn as camera-facing quads in the world. One batch holds comet heads (0), rising tongues (1),
// blade streaks (2), smoke (3), sparks (4), soft light shafts (5) and ink drops (6); 10 + kind = that fire kind painted in ink. Instance colour is the skill's light; its alpha blends
// toward the black-body fire curve (1 = real fire, 0 = elemental light); ink ignores it.
uniform sampler2D lattice : filter_linear, repeat_enable;
#include "res://game/battle/raid_fire.gdshaderinc"
uniform float clock;
uniform vec2 hero;
uniform vec2 protect;
varying flat vec4 fx;
varying flat vec4 ink;
varying vec2 uv;

void vertex() {
	fx = INSTANCE_CUSTOM;
	ink = COLOR;
	uv = UV;
}

float n(vec2 p) {
	vec2 b = fract(p);
	return textureLod(lattice,(floor(p)+b*b*(3.0-2.0*b)+0.5)/256.0,0.0).r;
}

// Shadowed rim, saturated body and a near-white core for any hue.
vec3 element(float fuel, vec3 hue) {
	float f = clamp(fuel,0.0,1.48);
	float body = 1.0-exp2(-5.6*f);
	float core = 1.0-exp2(-1.25*f*f*f);
	vec3 deep = hue*hue*0.62+hue*vec3(0.05,0.02,0.10);
	return mix(mix(deep,hue,body),mix(hue,vec3(1.0,0.99,0.95),0.88),core);
}

void fragment() {
	float x = uv.x*2.0-1.0;
	float h = 1.0-uv.y;
	float k = fx.y;
	float seed = fx.z*47.0;
	// 10 + kind = the same fire kind painted in ink (Rowen): the dragon's turbulent volume with an ink palette.
	float kind = fx.x;
	bool inked = kind > 9.5;
	if (inked) { kind -= 10.0; }
	vec3 hue = ink.rgb;
	float ember = ink.a;
	vec3 rgb;
	float alpha;
	float hot;
	if (kind > 5.5) {
		// Ink drop (Rowen): a crisp black shape warped by the turbulence (redrawn at 12 a second), a faint grey curve and
		// glint inside it so it reads as wet, and as it spends (k) it shrinks and breaks into pieces.
		float boil = floor(clock*12.0)/12.0;
		vec3 spin = eddies(vec3(h*5.3-boil*2.2+x*x, x*3.2+seed, seed+boil*0.9),boil);
		vec2 w = vec2(x, h*1.62);
		vec2 warp = vec2(n(w*2.2+seed*7.0+boil*0.7), n(w*2.2+vec2(5.2,1.3)+seed*7.0-boil*0.6))-0.5;
		vec2 q = w + warp*(0.36+0.5*k) + spin.xy*0.1;
		float rad = length(vec2(q.x*(1.0+0.15*spin.x), q.y-0.62));
		float sd = rad*1.05-0.62-0.15*spin.z+0.5*k;
		sd += smoothstep(0.4,1.0,k)*(0.25-n(q*4.0+seed*3.0)*0.5);
		float aa = max(fwidth(sd),0.004)*0.8;
		float core = 1.0-smoothstep(-aa,aa,sd);
		float arc = abs(rad-0.32)-0.035*(1.0-smoothstep(0.0,0.9,k));
		float side = smoothstep(-0.2,0.25,(q.x+0.2)*-1.0+(q.y-0.62)*0.6);
		float line = (1.0-smoothstep(-aa,aa,arc))*side*core;
		float glint = (1.0-smoothstep(0.05-aa,0.05+aa,length(q-vec2(-0.2,0.86))))*core;
		rgb = mix(vec3(0.012,0.01,0.018),vec3(0.15,0.145,0.17),clamp(line*0.6+glint,0.0,1.0));
		alpha = core*fx.w*(1.0-smoothstep(0.86,1.0,abs(x)))*smoothstep(0.0,0.05,h)*(1.0-smoothstep(0.94,1.0,h));
		float headroom = smoothstep(0.68,1.45,length((SCREEN_UV-hero)*protect));
		alpha *= mix(0.3,1.0,headroom);
		hot = 0.0;
	} else if (kind > 4.5) {
		// Light shaft standing on a magic circle: brightest at its foot, thinning to nothing as it rises.
		float w = abs(x);
		float rise = (1.0-smoothstep(0.0,1.0,h))*smoothstep(0.0,0.05,h);
		float beam = pow(1.0-w,2.2)*rise;
		float core = pow(1.0-w,7.0)*(1.0-smoothstep(0.0,0.7,h));
		rgb = mix(hue,mix(hue,vec3(1.0),0.8),core);
		alpha = (0.72*beam+0.5*core)*fx.w;
		hot = core;
	} else if (kind > 3.5) {
		// Spark: a hot needle in a soft coloured sheath that thins to a point at the tail. No turbulence lookups.
		float along = uv.y;
		float w = abs(x)/max(0.06,1.0-0.92*along);
		float sheath = (1.0-smoothstep(0.25,1.0,w))*(1.0-along);
		float core = (1.0-smoothstep(0.0,0.5,w))*(1.0-smoothstep(0.35,0.95,along));
		vec3 warm = mix(mix(hue,vec3(1.0),0.15),vec3(1.0,0.5,0.1),ember);
		vec3 white = mix(mix(hue,vec3(1.0),0.85),vec3(1.0,0.95,0.7),ember);
		rgb = mix(warm,white,core);
		alpha = max(sheath*0.7,core)*fx.w;
		hot = core;
	} else {
		bool smoke = kind > 2.5;
		bool streak = kind > 1.5 && !smoke;
		bool stone = kind < 0.5;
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
			float tip = smoothstep(0.0,0.18,k) - uv.y;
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
		float gas = smoothstep(-0.32,0.39,heat);
		vec3 lit = mix(element(heat*1.15+0.23,hue),radiance(heat*1.15+0.23),ember);
		vec3 rim = mix(hue*hue*0.7+hue*0.08,vec3(0.82,0.169,0.015),ember);
		vec3 fleck = mix(mix(hue,vec3(1.0),0.72),vec3(1.0,0.82,0.22),ember);
		float diffuse = smoothstep(-0.61,0.12,heat)*0.22;
		rgb = mix(mix(rim,lit,gas),fleck,speck);
		alpha = max(max(gas,0.52*glow+diffuse),speck);
		hot = smoothstep(0.55,1.25,heat);
		if (inked) {
			// Where the fire would burn hottest the ink keeps a white line (its core); the body is deep black and the
			// thin outer gas is a grey wash, so the same flowing shapes read as wet ink thrown by a brush.
			float body = smoothstep(-0.16,0.2,heat);
			float core = smoothstep(0.92,1.26,heat);
			rgb = mix(mix(vec3(0.24,0.235,0.27),vec3(0.012,0.01,0.018),body),vec3(0.95,0.95,0.96),core);
			alpha = max(body*0.98,max(gas,0.4*glow+diffuse)*0.5);
			hot = 0.0;
		}
		if (smoke) {
			// Spent gas spreads and rises, keeping only its last flecks of light.
			float ash = (1.0-length(vec2(v*1.13,(h-0.39)*1.94))) + spin.x*0.81 + spin.y*0.42;
			float density = smoothstep(-0.17,0.84,ash)*(1.0-smoothstep(0.41,0.97,k));
			vec3 cold = mix(hue*0.22+vec3(0.10,0.09,0.12),vec3(0.108,0.066,0.093),ember);
			vec3 warm = mix(hue*0.62+vec3(0.24),vec3(0.63,0.34,0.17),ember);
			vec3 soot = mix(cold,warm,clamp(0.85-k+spin.z,0.0,1.0));
			soot += mix(hue*0.5,vec3(0.8,0.19,0.02),ember)*(1.0-k)*(1.0-h);
			rgb = mix(soot,fleck,speck);
			alpha = max(density*0.62,speck);
			hot = 0.0;
			if (inked) {
				rgb = mix(vec3(0.2,0.195,0.23),vec3(0.02,0.018,0.03),smoothstep(0.15,0.7,density));
				alpha = density*0.62*(1.0-smoothstep(0.3,0.8,k))*(1.0-smoothstep(0.55,0.97,length(vec2(x,(h-0.45)*1.8))));
			}
		}
		float headroom = smoothstep(0.68,1.45,length((SCREEN_UV-hero)*protect));
		float visibility = stone ? 0.46 : 0.16;
		alpha *= gate*fx.w*(1.0-smoothstep(0.82,0.99,abs(x)))*mix(visibility,1.0,headroom);
	}
	ALBEDO = pow(rgb,vec3(2.2))*(1.0+0.6*hot);
	ALPHA = clamp(alpha,0.0,1.0);
}
