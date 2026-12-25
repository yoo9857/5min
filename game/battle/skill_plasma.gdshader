shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// The hero's burning gas: the same turbulence volume and glow curve as the dragon's fire (raid_flames),
// drawn as camera-facing quads in the world. One batch holds comet heads (0), rising tongues (1),
// blade streaks (2), smoke (3), sparks (4), soft light shafts (5), ink drops (6), and for monsters flying chips (7) and
// ground dust (8), both plain matter that does not glow; lightning (9), blade wind circling the hero (20), a pillar of
// light (21), a black sphere that swallows light (22), round motes (23) and a tower's steady beam (24); 10 + kind = that fire kind painted in ink. Instance colour is the skill's light; its alpha blends
// toward the black-body fire curve (1 = real fire, 0 = elemental light); ink ignores it.
uniform sampler2D lattice : filter_linear, repeat_enable;
#include "res://game/battle/raid_fire.gdshaderinc"
#include "res://game/battle/skill_fire.gdshaderinc"
uniform float clock;
uniform vec2 hero;
uniform vec2 protect;
// How much stays visible right over the hero: the hero's own skills thin out there, a monster's blow must be seen landing.
uniform float show_over_hero = 0.0;
varying flat vec4 fx;
varying flat vec4 ink;
varying vec2 uv;
// World length of the quad: the beam reads its turbulence per unit of length, however far the target stands.
varying flat float reach_len;

void vertex() {
	fx = INSTANCE_CUSTOM;
	ink = COLOR;
	uv = UV;
	reach_len = length(MODEL_MATRIX[1].xyz);
}

float n(vec2 p) {
	vec2 b = fract(p);
	return textureLod(lattice,(floor(p)+b*b*(3.0-2.0*b)+0.5)/256.0,0.0).r;
}

float hash1(float p) {
	return fract(sin(p*48.21)*1547.51);
}

// Straight pieces between random offsets: what makes lightning turn at sharp corners.
float kink(float q, float key) {
	float i = floor(q);
	return mix(hash1(i+key),hash1(i+1.0+key),q-i)-0.5;
}

float spine(float h, float key) {
	float leash = smoothstep(0.0,0.3,h);
	return leash*(kink(h*5.0,key)*0.56+kink(h*13.0,key+7.0)*0.24)+kink(h*33.0,key+3.0)*0.07*smoothstep(0.0,0.06,h);
}

void fragment() {
	float x = uv.x*2.0-1.0;
	float h = 1.0-uv.y;
	float k = fx.y;
	float seed = fx.z*47.0;
	// 10 + kind = the same fire kind painted in ink (Rowen): the dragon's turbulent volume with an ink palette.
	float kind = fx.x;
	bool inked = kind > 9.5 && kind < 19.5;
	if (inked) { kind -= 10.0; }
	vec3 hue = ink.rgb;
	float ember = ink.a;
	vec3 rgb;
	float alpha;
	float hot;
	if (kind > 23.5) {
		// Beam: a white-hot core in a sheath of gas that streams from the crystal (h = 1) into the target (h = 0).
		// k is how far it has heated up: the core widens, the sheath tears more and brighter lumps race down it.
		float s = h*reach_len;
		vec3 spin = eddies(vec3(s*1.25+clock*8.5,x*1.7+seed,seed+clock*1.3),clock);
		float y = abs(x+spin.z*0.1);
		float lump = pow(n(vec2(s*0.85+clock*13.0,seed)),3.0)*1.9;
		float swell = 1.0+0.22*lump;
		float core = 1.0-smoothstep((0.05+0.06*k)*swell,(0.15+0.11*k)*swell,y);
		float body = exp2(-y*y*(15.0-7.0*k)/swell);
		float heat = body*1.2-0.5+(spin.x+0.5*spin.y)*(0.42+0.3*k)+0.24*lump*body;
		float gas = smoothstep(-0.18,0.46,heat);
		rgb = mix(element(heat*1.1+0.24,hue),radiance(heat*1.1+0.24),ember);
		rgb = mix(rgb,mix(vec3(1.0),hue,0.06),core*0.94);
		float ends = smoothstep(0.0,0.22,s)*smoothstep(0.0,0.2,reach_len-s);
		alpha = max(max(core,gas*0.88),exp2(-y*4.2)*0.3)*ends*(1.0-smoothstep(0.8,1.0,abs(x)))*fx.w;
		hot = core;
	} else if (kind > 22.5) {
		// Mote: a round drop of light with a soft air around it.
		float r = length(vec2(x,h*2.0-1.0));
		float core = 1.0-smoothstep(0.12,0.34,r);
		float air = pow(max(0.0,1.0-r),2.4);
		rgb = mix(mix(hue,vec3(1.0,0.6,0.2),ember),vec3(1.0,0.99,0.94),core);
		alpha = max(core,air*0.75)*fx.w;
		hot = core;
	} else if (kind > 21.5) {
		// Black sphere: a dark heart with a burning edge, light wound into a spiral around it. The noise is read in a frame that
		// turns with the distance from the centre, so there is no seam and no drawn arm.
		vec2 p = vec2(x,h*2.0-1.0);
		float r = length(p);
		float turn = 2.6*log(max(r,0.03))+clock*4.6;
		vec2 q = mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*p;
		vec3 spin = eddies(vec3(q*2.4+seed,seed+clock*0.5),clock);
		float gas = spin.x+0.55*spin.y;
		float edge = 0.4+0.03*gas;
		float out_ = max(0.0,r-edge);
		float heat = 0.92-out_*3.9+gas*(0.5+1.5*out_);
		float stream = smoothstep(-0.12,0.5,heat)*(1.0-smoothstep(0.78,1.0,r));
		float core = 1.0-smoothstep(edge*0.93,edge,r);
		float rim = exp2(-abs(r-edge)*30.0);
		rgb = element(heat*0.95,hue);
		vec3 deep = mix(vec3(0.012,0.004,0.035),hue*vec3(0.34,0.2,0.42)+0.12*max(0.0,gas)*hue,smoothstep(0.35,1.0,r/edge));
		rgb = mix(rgb,deep,core);
		rgb = mix(rgb,mix(hue,vec3(1.0),0.6),rim*0.85);
		alpha = max(core*0.98,max(stream*0.92,rim*0.9))*fx.w;
		hot = rim*0.8;
	} else if (kind > 20.5) {
		// Pillar of light: fine rays drift inside it, it opens in a few frames and closes to a thread.
		float open = smoothstep(0.0,0.1,k)*(1.0-0.72*smoothstep(0.42,1.0,k));
		float ax = x/max(0.05,open*(0.66+0.5*smoothstep(0.16,0.0,h)+0.1*h));
		float rays = 0.55*n(vec2(x*8.0+seed,h*1.4-clock*2.1))+0.45*n(vec2(x*21.0-seed,h*2.2-clock*3.4));
		float body = exp2(-ax*ax*5.2)*(0.16+1.5*rays*rays);
		float core = exp2(-ax*ax*22.0)*(0.2+0.95*rays);
		float fall = smoothstep(1.0-k/0.07-0.05,1.0-k/0.07+0.02,h);
		// It stands on a round spot of ground: the foot bows down in the middle.
		float foot = 0.05*min(1.0,ax*ax*1.4);
		float gate = fall*smoothstep(foot,foot+0.05,h)*(1.0-smoothstep(0.7,1.0,h))*(1.0-smoothstep(0.55,1.0,k))*(1.0-smoothstep(0.86,1.0,abs(x)));
		rgb = mix(mix(hue,vec3(1.0),0.3*rays),vec3(1.0,0.99,0.95),clamp(core*0.8,0.0,1.0));
		alpha = clamp(body*0.78+core*0.42,0.0,0.92)*gate*fx.w;
		alpha *= mix(0.36,1.0,smoothstep(0.68,1.45,length((SCREEN_UV-hero)*protect)));
		hot = core;
	} else if (kind > 19.5) {
		// Blade wind: a crescent of cutting air that runs round the hero, sharp on its outer side, torn gas behind it.
		vec2 p = vec2(x,h*2.0-1.0);
		float r = length(p);
		float a = atan(p.y,p.x+0.00001);
		float head = seed+6.6*(1.0-pow(1.0-k,2.3));
		float f = fract((head-a)/TAU);
		float axis = 0.83-0.13*f;
		vec3 spin = eddies(vec3(f*5.5-clock*2.2,r*8.0+seed,seed+clock*0.8),clock);
		float wide = 0.2*smoothstep(0.0,0.13,f)*(1.0-smoothstep(0.16,0.78,f));
		float off = r-axis+spin.y*0.05;
		float heat = 1.0-abs(off)/max(0.008,wide*(off > 0.0 ? 0.55 : 1.3))+(spin.x+0.5*spin.y)*0.98-0.34*k-0.62*f;
		float trail = 1.0-smoothstep(0.2,0.72,f);
		float glow = exp2(-abs(off)*15.0)*smoothstep(0.0,0.05,f)*trail;
		float gas = smoothstep(-0.22,0.42,heat)*smoothstep(0.004,0.03,wide);
		float speck = smoothstep(0.38,0.54,spin.y)*smoothstep(0.21,0.45,spin.z)*glow;
		rgb = mix(element(heat*1.15+0.2,hue),radiance(heat*1.15+0.2),ember);
		rgb = mix(rgb,mix(hue,vec3(1.0),0.7),speck);
		alpha = max(max(gas,0.34*glow),speck)*trail*(1.0-smoothstep(0.5,1.0,k))*(1.0-smoothstep(0.9,1.0,r))*fx.w;
		alpha *= mix(1.0,0.62,smoothstep(0.1,0.5,p.y));
		alpha *= mix(0.34,1.0,smoothstep(0.68,1.45,length((SCREEN_UV-hero)*protect)));
		hot = smoothstep(0.6,1.25,heat);
	} else if (kind > 8.5 && !inked) {
		// Lightning: a jagged spine with four twigs that is drawn anew twenty times a second. A white thread, its sheath, and the
		// air glowing around it. Ember is its thickness here.
		float beat = floor(clock*20.0)*3.7+seed;
		float fat = mix(0.6,3.4,ember);
		float d = abs(x-spine(h,beat));
		for (int i = 0; i < 4; i++) {
			float key = beat+float(i)*11.3;
			float hb = 0.24+0.62*hash1(key);
			float dn = (hb-h)/(0.12+0.3*hash1(key+1.0));
			if (dn > 0.0 && dn < 1.0) {
				float way = hash1(key+2.0) > 0.5 ? 1.0 : -1.0;
				float bx = spine(hb,beat)+way*(hb-h)*(1.2+1.3*hash1(key+4.0))+kink(h*21.0,key)*0.15*smoothstep(0.0,0.2,dn);
				d = min(d,abs(x-bx)/(0.62-0.5*dn)+0.004);
			}
		}
		float thick = 0.016*fat;
		float core = (1.0-smoothstep(thick*0.7,thick*1.25,d))*(1.0-smoothstep(0.3,0.72,k));
		float sheath = exp2(-d/(thick*1.9));
		float halo = exp2(-d/(thick*9.0))*0.42;
		float fall = smoothstep(1.0-k/0.08-0.04,1.0-k/0.08+0.01,h);
		float torn = mix(1.0,smoothstep(k-0.3,k+0.1,n(vec2(h*13.0,beat))),smoothstep(0.35,0.7,k));
		float gate = fall*torn*(1.0-smoothstep(0.35,1.0,k))*(0.78+0.22*hash1(beat+9.0))*(1.0-smoothstep(0.8,1.0,abs(x)))*(1.0-smoothstep(0.88,1.0,h));
		float white = clamp(core+0.55*sheath,0.0,1.0);
		rgb = mix(hue,vec3(1.0,0.99,1.0),white*white);
		alpha = clamp(core+0.8*sheath+halo,0.0,1.0)*gate*min(fx.w,1.0);
		hot = 1.6*core;
	} else if (kind > 7.5) {
		// Dust and powder snow: a rolling matte cloud, lit from the upper left and shaded underneath.
		vec3 spin = eddies(vec3(h*2.3-clock*1.4, x*1.9+seed, seed+clock*0.6),clock);
		float puff = 1.04-length(vec2(x*1.04,(h-0.44)*1.92))+spin.x*0.44+spin.y*0.26;
		float density = smoothstep(0.02,0.62+0.3*k,puff);
		float lit = smoothstep(-0.55,0.75,(h-0.42)*1.7-x*0.34+spin.z*0.9);
		rgb = mix(hue*0.6,min(hue*1.16+vec3(0.05),vec3(1.0)),lit);
		alpha = density*fx.w*(1.0-smoothstep(0.3,1.0,k))*(1.0-smoothstep(0.8,0.98,abs(x)));
		alpha *= mix(max(0.2,show_over_hero*0.5),1.0,smoothstep(0.68,1.45,length((SCREEN_UV-hero)*protect)));
		hot = 0.0;
	} else if (kind > 6.5) {
		// Chip: a small faceted flake of stone, ice, bark or petal; ember rounds it into a glossy drop of jelly.
		vec2 p = vec2(x*(1.0+0.55*fx.z),h*2.0-1.0);
		float cut = max(abs(p.x+0.22*p.y)*1.08,max(abs(p.y),abs(p.x*0.72-p.y*0.78)*1.06));
		float d = mix(cut,length(p)*1.02,ember);
		float aa = max(fwidth(d),0.01);
		float body = 1.0-smoothstep(0.88-aa,0.88,d);
		float rim = smoothstep(0.7-aa,0.74+aa,d);
		float facet = smoothstep(-0.05,0.05,p.y*0.8-p.x*0.45+0.12);
		vec3 stone = mix(hue*0.62,min(hue*1.22+vec3(0.05),vec3(1.0)),facet);
		float glint = 1.0-smoothstep(0.16,0.26,length(p-vec2(-0.26,0.3)));
		vec3 gel = mix(hue*(0.78+0.3*p.y),vec3(1.0),glint*0.9);
		rgb = mix(mix(stone,gel,ember),hue*0.46,rim*0.8);
		alpha = body*fx.w;
		hot = 0.0;
	} else if (kind > 5.5) {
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
		alpha = (0.62*beam+0.2*core)*fx.w;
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
			// The root of a tongue is round and torn: cut straight, two tongues leaning apart left a clean wedge between them.
			gate = smoothstep(-0.02,0.2,h-0.24*x*x+0.09*curls)*(1.0-smoothstep(0.73,1.0,h));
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
		float visibility = max(stone ? 0.46 : 0.16,show_over_hero);
		alpha *= gate*fx.w*(1.0-smoothstep(0.82,0.99,abs(x)))*mix(visibility,1.0,headroom);
	}
	ALBEDO = pow(rgb,vec3(2.2))*(1.0+0.6*hot);
	ALPHA = clamp(alpha,0.0,1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
