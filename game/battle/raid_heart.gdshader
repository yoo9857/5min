shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/raid_heart.gdshaderinc"

uniform vec4 magic : source_color = vec4(0.35,0.9,1.0,1.0);
uniform vec3 state = vec3(0.0,1.0,0.0);
uniform float tree_size;
uniform float strike_age = -1.0;
varying flat float kind;
varying flat float opacity;
varying float heat;

vec2 pivot(vec2 p, float a) {
	float s = sin(a), c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c))*p;
}

void vertex() {
	float t = state.x;
	float alive = smoothstep(0.0,0.3,state.y);
	vec2 p = VERTEX.xy / tree_size;
	float seed = UV2.x;
	kind = 0.0;
	opacity = 1.0;
	heat = 0.0;
	if (seed < 0.5) {
		// The roots and the jewel sit still. The tips bend after their supporting branch.
		float spread = abs(p.x);
		float branch = smoothstep(0.14,0.42,spread);
		float cover = smoothstep(0.40-0.22*branch,0.76-0.26*branch,p.y);
		float wind = sin(1.56*t - p.y*3.6) + 0.46*sin(2.54*t+p.x*7.8);
		float flick = sin(3.1*t + p.x*11.6 - p.y*5.7);
		float flex = 0.015*wind;
		float bow = 0.011*flick;
		float age = strike_age - 0.07*spread;
		if (age > 0.0 && age < 1.45) {
			float swell = sin(age*19.0)*exp(-4.6*age);
			float lag = max(0.0,age-0.034);
			float shiver = sin(lag*27.0)*exp(-6.7*lag);
			bow -= 0.104*swell + 0.035*branch*shiver;
			flex += (p.x*0.18+0.029)*swell + 0.037*shiver;
			heat = smoothstep(0.0,0.053,age)*(1.0-smoothstep(0.09,0.43,age));
		}
		p += alive*cover*vec2(flex, bow);
	} else {
		bool burst = UV2.y > 0.5;
		bool leaf = mod(seed,5.0) < 0.5;
		float a = fract(seed*0.618034);
		float b = fract(seed*0.414214);
		float d = fract(seed*0.754878);
		float life = burst ? 0.52+0.74*d : 1.28+1.15*d;
		float k = burst ? (strike_age-0.012-0.11*b)/life : fract(t/life+a);
		kind = leaf ? 2.0 : 1.0;
		opacity = 0.0;
		if (k > 0.0 && k < 1.0 && alive > 0.0) {
			float side = sign(p.x + 0.15*(b-0.5));
			float age = k*life;
			float sweep = k*(1.68-0.68*k);
			float breeze = sin(4.6*age+seed*3.0)-sin(seed*3.0);
			float turn = 0.26*sin(age*4.1+seed);
			if (burst) {
				p.x += side*(0.18+0.45*a)*sweep + 0.04*breeze;
				p.y += k*(0.55+0.73*b-k*(leaf ? 1.36 : 0.71)) - 0.046;
				turn += side*atan(0.24+0.48*a,0.56+0.75*b-1.42*k);
			} else {
				p.x += (0.09+0.17*a)*sweep + 0.048*breeze;
				p.y += k*(0.32+0.20*b-(leaf ? 0.55*k : 0.0));
			}
			vec2 span = leaf ? vec2(0.022,0.041) : vec2(0.020,0.041);
			if (leaf) {
				turn += 6.4*age + seed;
				span.x *= 0.31+0.69*abs(cos(8.3*age+seed));
			}
			float size = (burst ? 0.8 : 0.88)*(0.72+0.61*d)*(1.0-0.38*k);
			p += pivot((UV-0.5)*2.0*span*size, -turn);
			opacity = alive*smoothstep(0.0,burst ? 0.055 : 0.16,k)*(1.0-smoothstep(0.41,1.0,k));
			opacity *= (0.8 + 0.2*sin(19.0*age+seed))* (burst ? 1.0 : 0.86);
		}
	}
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	vec4 point = base + vec4(p*tree_size,0.0,0.0);
	point.xyz *= 1.0 - 0.65 / max(1.0,-base.z);
	POSITION = PROJECTION_MATRIX * point;
}

void fragment() {
	if (kind < 0.5) {
		vec4 guardian = ward_heart(UV,state.x,LINEAR4(magic).rgb,state.y,state.z);
		vec3 lit = guardian.rgb;
		if (heat > 0.0) {
			float red = smoothstep(0.04,0.34,lit.r-lit.b);
			float core = 1.0-smoothstep(0.04,0.19,length(UV-vec2(0.493,0.539)));
			lit += heat*(red*vec3(0.39,0.094,0.008)+core*vec3(0.022,0.23,0.32));
		}
		ALBEDO = lit;
		ALPHA = guardian.a;
	} else {
		vec2 q = 2.0*UV-1.0;
		if (kind > 1.5) {
			float vein = abs(q.x + 0.19*q.y);
			float edge = vein + abs(q.y) + 0.09*sin(13.0*q.y);
			vec3 ember = mix(vec3(0.53,0.015,0.025),vec3(1.8,0.36,0.024),UV.x);
			ALBEDO = ember + vec3(1.2,0.62,0.11)*(1.0-smoothstep(0.0,0.26,vein));
			ALPHA = opacity*(1.0-smoothstep(0.82,1.0,edge));
		} else {
			float r = dot(q,q);
			q.y += 0.15;
			q.x *= 1.0+0.21*q.y;
			float tip = 1.0-smoothstep(0.03,0.45,abs(q.x)*0.91+abs(q.y)*0.79);
			ALBEDO = mix(vec3(1.6,0.14,0.008),vec3(2.5,1.43,0.32),tip);
			ALPHA = opacity*(tip*0.84 + 0.27*max(0.0,1.0-r));
		}
	}
	ALBEDO = TO_SCREEN(ALBEDO);
}
