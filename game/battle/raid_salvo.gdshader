shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// The mesh follows the arena. u and v are a frozen orthonormal basis, in world units.
// 0 falling embers, 1 parallel talons, 2 crossing fissures, 3 close blast, 4 outer ring.
uniform int pattern;
uniform vec2 center;
uniform vec2 axis = vec2(1.0, 0.0);
uniform float width;
uniform float spacing;
uniform float clock;
uniform float charge;
uniform float age;
uniform float strength;
uniform sampler2D lattice : filter_linear, repeat_enable;
#include "res://game/battle/raid_sigil.gdshaderinc"
#include "res://game/battle/raid_fire.gdshaderinc"
varying vec2 local_p;

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - center;
	local_p = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
}

float line(float x, float w) {
	return 1.0 - smoothstep(0.0, w, abs(x));
}

float noise_at(vec2 p) {
	vec2 f = fract(p);
	return textureLod(lattice, (floor(p) + f*f*(3.0-2.0*f) + 0.5) / 256.0, 0.0).r;
}

void fragment() {
	vec2 p = local_p;
	if (pattern < 2) {
		p.x -= sign(p.x) * spacing * step(spacing * 0.5, abs(p.x));
	}
	if (pattern == 2 && abs(p.y) < abs(p.x)) {
		p = vec2(-p.y, p.x);
	}
	bool ray = pattern == 1 || pattern == 2;
	float r = ray ? abs(p.x) : length(p);
	float d = pattern == 4 ? max(width-r,r-spacing) : r-width;
	float span = pattern == 4 ? (spacing-width)*0.5 : width;
	float edge = 1.0 - smoothstep(-0.038, 0.022, d);
	float reach = clamp(-d/span, 0.0, 1.0);
	float u = ray ? p.y*0.68 : atan(p.y,p.x+0.00001)*((pattern==0?12.0:24.0)/TAU);
	vec3 tint = vec3(0.0);
	float opacity = 0.0;
	if (age < 0.0 && (pattern == 0 || pattern == 3) && d < 0.12) {
		vec4 mark = impact_sigil(p/width,clock,charge,1.0);
		tint = mark.rgb;
		opacity = mark.a*edge;
	} else if (d < 0.24 && age < 0.0) {
		// Fixed rim and shrinking inner border. Flame points converge on the strike.
		float tooth = abs(fract(u)-0.5);
		float dash = 1.0 - smoothstep(0.3,0.38,tooth);
		float chevron = line(d+0.18+0.44*tooth+0.035*sin(clock*7.0),0.076) * dash;
		float fill = 1.0 - smoothstep(charge, charge+0.025, reach);
		float pulse = 0.5+0.5*sin(clock*7.0+charge*charge*10.0);
		float hatching = line(fract(u*2.0+reach*1.75-clock*0.5)-0.5,0.17);
		float fuse = line((reach-charge)*span,0.085)*smoothstep(0.01,0.15,charge);
		float border = line(d,0.084);
		float dark = line(d-0.07,0.104);
		float flare = smoothstep(0.76,1.0,charge);
		vec3 copper = mix(vec3(0.13,0.001,0.005),vec3(0.66,0.009,0.012),0.45*fill+0.26*pulse+0.21*hatching);
		copper = mix(copper,vec3(0.043,0.001,0.005),dark);
		vec3 hot = mix(vec3(0.98,0.017,0.012),vec3(1.67,0.45,0.18),0.47+flare*0.53);
		float gold = max(chevron,max(border,fuse*0.74));
		tint = mix(copper,hot,clamp(gold+0.12*flare,0.0,1.0));
		opacity = max(max(dark*0.82,gold),edge*(0.50+0.15*fill+0.052*hatching+0.091*flare+0.07*pulse));
		if (pattern == 2 && length(local_p) < width*1.57) {
			vec4 crossing = impact_sigil(local_p/(width*1.39),clock,charge,1.0);
			tint = mix(tint,crossing.rgb,crossing.a);
			opacity = max(opacity,crossing.a);
		}
		if (pattern == 4) {
			vec4 outer = impact_sigil(local_p/spacing,clock,charge,-1.0);
			tint += outer.rgb*edge*0.42;
		}
	} else if (d < 0.13 && age >= 0.0) {
		// A single flash at contact, the crest rolls off into a split seam and embers.
		float k = clamp(age/0.64,0.0,1.0);
		float travel = (pattern == 4) ? (spacing - r) / (spacing - width) : r/width;
		vec2 flow = ray ? vec2(p.x*2.5, p.y*1.65-clock*5.2) : p*1.68;
		float a = noise_at(flow+vec2(0.0, k*2.7));
		float b = noise_at(flow*2.9 + vec2(a*3.9, -k*4.4));
		float c = noise_at(flow*5.6 + b*1.7);
		float speck = 0.49*a+0.34*b+0.17*c;
		float split = ray ? p.x/width : fract(u*0.5)-0.5;
		float crack = line(split+(a-0.5)*0.36+(b-0.5)*0.19,0.12+0.055*b);
		float front = travel + 0.43*(speck-0.5) - (1.0-pow(1.0-k,3.0))*1.43;
		float crest = line(front,0.4);
		float flash = 1.0-smoothstep(0.0,0.23,k);
		float burn = (0.44*flash+0.68*crest+0.72*crack+0.32+1.24*(speck-0.5))*(1.0-k);
		vec3 fire = mix(vec3(0.14,0.003,0.012),vec3(1.07,0.071,0.008),smoothstep(0.07,0.45,burn));
		fire = mix(fire,vec3(1.8,0.65,0.041),smoothstep(0.4,0.85,burn));
		tint = mix(fire,vec3(2.1,1.55,0.76),smoothstep(0.89,1.26,burn));
		float dissolve = max(0.0,-d)/span + 0.46*(speck-0.5);
		float fringe = smoothstep(0.0,0.24+0.24*(1.0-speck),reach);
		opacity = smoothstep(-0.032,k*0.54+0.048,dissolve) * fringe * (1.0-smoothstep(0.33,1.0,k)) * (0.54+0.36*smoothstep(0.28,0.87,burn));
	}
	ALBEDO = tint;
	ALPHA = opacity*strength;
	ALBEDO = TO_SCREEN(ALBEDO);
}
