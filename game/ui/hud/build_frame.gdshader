shader_type canvas_item;
render_mode unshaded;

// The 2x trim sheet holds the bevels, gemstones and contact shadows.
// Only the painted grain, current state and moving reflections change in battle.
uniform sampler2D trim : source_color, filter_linear, repeat_disable;
uniform vec4 slice;
uniform vec2 extent;
uniform bool banner = false;
uniform float ready = 1.0;
uniform float picked = 0.0;
uniform float shine = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float star(vec2 p) {
	p=abs(p);
	float core=max(0.,1.-.089*(p.x+p.y)-.52*p.x*p.y);
	return core*core+.35*max(0.,1.-dot(p,p)*.023);
}

void fragment() {
	vec4 paint=texture(trim,slice.xy+UV*slice.zw);
	vec2 base = banner ? vec2(.19,.32)+UV*vec2(.62,.36) : vec2(.04,.07)+UV*.92;
	vec3 stone=texture(TEXTURE,base).rgb;
	float grain=dot(stone,vec3(.28,.45,.27))-.24;
	vec3 color=paint.rgb*(.98+.185*grain);
	if (ready<.5) {
		color=mix(color,vec3(dot(color,vec3(.3,.56,.14))),.27)*vec3(.63,.64,.74);
	}
	if (shine>0.) {
		float sweep=max(0.,1.-abs(UV.x+UV.y*.35+.43-2.15*(1.-shine))*3.3);
		color+=vec3(.98,.84,.59)*sweep*sweep*(.12+.39*smoothstep(.53,.95,paint.r));
	}
	if (picked>.5) {
		vec2 p=UV*extent;
		float side=min(p.x,extent.x-p.x);
		float head=p.y-13.-.087*abs(p.x-.5*extent.x);
		float foot=extent.y-p.y-2.;
		float edge=min(side-1.,min(head,foot));
		float d=min(edge,(side+min(head-11.,foot-9.)-1.)*.707);
		float pulse=sin(TIME*4.7)*.5+.5;
		float hot=max(0.,1.-abs(d-3.4)*.102);
		color+=vec3(1.,.64,.115)*hot*(.38+.22*pulse);
		color+=vec3(.88,.54,.18)*max(0.,1.-abs(d-6.9))*.6;
		color+=vec3(.09,.34,.255)*smoothstep(100.,111.,p.y)*(1.-smoothstep(121.,132.,p.y));
		color+=vec3(1.,.93,.63)*star(vec2(side-10.,head-10.))*(.8+sin(TIME*5.+UV.x*3.1)*.68);
		paint.a=max(paint.a,hot*.82);
	}
	COLOR=tint*vec4(color,paint.a);
}
