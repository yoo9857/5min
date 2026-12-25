shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"
uniform sampler2D basalt : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 beat;
uniform vec3 seals;
varying vec3 pos;
varying vec2 lighting;
varying flat int kind;

void vertex() {
	pos = VERTEX;
	kind = int(UV2.x+0.5);
	if (kind < 3) {
		float pulse = beat.z*beat.z;
		float t = 1.0-beat.z;
		float sway = 0.092*sin(12.5*t)*pulse;
		sway += 0.028*(seals.x-seals.y)*sin(beat.x*4.3);
		if (kind == 2) { sway += 0.19*sin(18.0*t)*pulse; }
		vec2 pivot = vec2(0.0,3.53);
		VERTEX.xy = mat2(vec2(cos(sway),sin(sway)),vec2(-sin(sway),cos(sway)))*(pos.xy-pivot)+pivot;
	}
	lighting = vec2(max(0.0,dot(NORMAL,normalize(vec3(-0.55,0.76,0.4)))), max(0.0,NORMAL.z));
}

void fragment() {
	float v = pos.y;
	vec3 chip = LINEAR4(texture(basalt,(pos.xy+pos.z*vec2(0.47,0.18))*0.63)).rgb;
	float polish = clamp(0.26+5.3*chip.g,0.29,1.2);
	float f = lighting.x;
	float rim = pow(1.0-lighting.y,3.0);
	float fire = (0.17+beat.y*0.16+beat.z*0.61+beat.w*0.13)*(1.0-seals.z);
	float reflection = smoothstep(0.32,0.38,f)*(1.0-smoothstep(0.42,0.55,f));
	vec3 c = COLOR.rgb*(0.072+0.87*f*f+reflection*0.27)*polish;
	c += vec3(0.033,0.017,0.021)*rim*polish;
	vec3 echo = vec3(0.078,0.66,0.94)*seals.x + vec3(1.0,0.44,0.05)*seals.y;
	if (kind == 0) {
		float a = atan(pos.x,pos.z);
		float x = abs(fract(1.27324*a+0.5)-0.5);
		float lozenge = x+abs(v-1.52)*0.53;
		float spear = abs(x-0.5)+abs(v-1.51)*0.21;
		float cut = min(abs(lozenge-0.36),min(abs(lozenge-0.23),abs(spear-0.126)));
		float edge = min(cut,abs(abs(v-1.50)-0.62)*0.6);
		float bevel = 1.0-smoothstep(0.01,0.05,edge);
		c *= (0.34+0.66*smoothstep(0.04,0.10,edge))*(0.56+0.44*smoothstep(0.0,0.16,min(v-0.55,2.27-v)));
		c += vec3(0.27,0.104,0.018)*(0.24+f+0.28*reflection)*polish*bevel;
		float coal = 1.0-smoothstep(0.06,0.17,lozenge);
		c += (vec3(0.96,0.17,0.018)*fire+0.55*echo)*(coal+0.11*bevel+0.028);
		float face = smoothstep(0.08,0.82,pos.z);
		float rune_angle = atan(pos.x,pos.z);
		float rune_line = abs(fract(rune_angle*1.75+0.5)-0.5);
		float rune_spine = 1.0-smoothstep(0.035,0.085,rune_line);
		float rune_band = 1.0-smoothstep(0.08,0.19,abs(v-1.52));
		float rune_tip = 1.0-smoothstep(0.04,0.13,abs(abs(pos.x)-0.32)+abs(v-1.91)*0.38);
		c += (vec3(0.96,0.33,0.06)+0.42*echo)*(rune_spine*rune_band*0.72+rune_tip*0.48)*face;
		float band_light = 1.0-smoothstep(0.035,0.12,min(abs(v-0.54),min(abs(v-2.34),abs(v-2.91))));
		c += vec3(0.94,0.42,0.10)*band_light*(0.28+0.42*f+0.34*face);
	} else if (kind < 3) {
		c += (vec3(0.82,0.16,0.01)*fire+echo*0.5)*(0.042+0.35*(1.0-smoothstep(0.0,0.56,abs(v-0.15))));
		c *= 0.43+0.57*polish;
	} else if (kind == 4) {
		c *= vec3(0.36,0.37,0.52)*polish;
		vec2 q = vec2(abs(pos.x)-6.62,v-4.21);
		float lamp = 1.0-smoothstep(0.29,0.35,length(q));
		float seal = pos.x < 0.0 ? seals.x : seals.y;
		vec3 tint = pos.x < 0.0 ? vec3(0.07,0.55,0.81) : vec3(0.97,0.392,0.06);
		if (pos.x < 0.0) {
			lamp *= smoothstep(0.22,0.30,length(q+vec2(0.135,-0.104)));
		}
		float notch = abs(q.x)+abs(q.y+2.17)*0.44;
		float lead = min(abs(abs(q.x)-0.35),abs(notch-0.305));
		float face = smoothstep(-3.79,-3.55,pos.z);
		c += tint*lamp*face*(0.62+seal+0.38*beat.z);
		c += vec3(0.15,0.068,0.023)*face*(1.0-smoothstep(0.01,0.052,lead))*polish;
		c += tint*face*(1.0-smoothstep(0.06,0.18,notch))*(0.29+seal);
	} else if (kind == 5) {
		c += vec3(0.43,0.108,0.009)*fire*max(0.0,v-5.32);
	}
	float gloss = smoothstep(0.26,0.60,lighting.y)*smoothstep(0.85,0.97,f);
	ALBEDO = vec3(0.004,0.003,0.012)+c*mix(0.82,0.23,rim)+vec3(0.36,0.162,0.042)*gloss*polish;
	ALBEDO = TO_SCREEN(ALBEDO);
}

