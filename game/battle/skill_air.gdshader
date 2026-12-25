shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// Short lights in the air, one camera-facing quad each: impact flash (51), the push of a blow (27), critical (25) and the
// small blows of a crowd (20 - 24). The scenes of the skills themselves are drawn by hero_fx.gd.
varying flat vec4 fx;
varying flat vec3 hue;
varying vec2 xy;

void vertex(){
	fx=INSTANCE_CUSTOM;
	hue=COLOR.rgb;
	xy=VERTEX.xy;
	vec2 extent=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	vec4 v=VIEW_MATRIX*MODEL_MATRIX[3];
	v.xy+=VERTEX.xy*extent;
	if(fx.x<24.5) {v.y+=.70;}
	POSITION=PROJECTION_MATRIX*v;
}

vec2 turn(vec2 p,float a){
	return vec2(p.x*cos(a)-p.y*sin(a),p.y*cos(a)+p.x*sin(a));
}

float seed1(float v) {return fract(sin(v*41.57)*1463.91);}

float vapor(vec2 p){
	vec2 f=fract(p);
	vec2 u=f*f*(3.-2.*f);
	float base=dot(floor(p),vec2(1.,57.));
	return mix(mix(seed1(base),seed1(base+1.),u.x),mix(seed1(base+57.),seed1(base+58.),u.x),u.y);
}

float gas(vec2 p){
	return .62*vapor(p)+.38*vapor(p*2.13+vec2(3.7,9.1));
}

// Uneven tongues around a centre: noise read along the direction, so it closes on itself without a seam or a pattern.
// It shifts with the distance too, otherwise the tongues would be straight rays.
float lick(vec2 p,float r,float key,float n){
	return gas(p/max(r,.001)*n+vec2(r*2.6,-r*1.9)+vec2(key*17.3,key*7.1)+40.);
}

void fragment() {
	int m=int(fx.x+.5);
	float t=fx.y;
	vec2 p=xy;
	float edge=1.-smoothstep(.83,1.,max(abs(p.x),abs(p.y)));
	float hot=0.;
	float mid=0.;
	float shade=0.;
	float fade=1.-smoothstep(.46,1.,t);
	float fall=1.-smoothstep(.0,.42,t);
	float r=length(p);
	if(m==51) {
		// Impact flash: a bloom that tears into uneven tongues and collapses in a few frames. No star, no even rays.
		float tongue=lick(p,r,fx.w+t*.2,3.3);
		float len=.24+.72*smoothstep(.40,.84,tongue)*(1.-.35*t);
		float torn=1.-smoothstep(.05,len,r);
		mid=(pow(max(0.,1.-r),2.4)*.95+torn*.45)*(1.-t);
		hot=((1.-smoothstep(.0,.32-.18*t,r))*1.2+torn*torn*.55)*(1.-t);
		fade=1.-smoothstep(.25,1.,t);
	} else if(m==27) {
		// The push of a blow: a ragged front of gas thrown the way the blow went.
		vec2 z=turn(p,-fx.w);
		float rush=t*(2.-t);
		float nose=.15+.66*rush;
		float ahead=smoothstep(-.15,.8,z.x/max(r,.01));
		float flow=gas(z/max(r,.01)*2.7+vec2(r*5.-t*8.,fx.w*5.)+40.)-.5;
		float front=1.-abs(r-nose*(1.+.45*flow))/(.045+.12*(1.-t));
		float wisps=smoothstep(.02,.34,flow)*smoothstep(.04,.3,r)*(1.-smoothstep(nose*.62,nose*1.15,r));
		hot=(max(0.,front)*.7*(1.-t)+wisps*.55*fall)*ahead;
		mid=(smoothstep(-1.4,1.,front)*.55*(1.-.5*t)+wisps*.8)*ahead+(1.-smoothstep(.0,.42,r))*fall*.7;
		fade=1.-smoothstep(.12,.98,t);
	} else if(m==25) {
		// Critical: one torn flare of gas, long along the cut and thin across it, with a white-hot seam.
		vec2 z=turn(p,-fx.w);
		float rush=t*(2.-t);
		float span=.42+.56*rush;
		float flow=gas(vec2(z.x*3.6-t*4.,z.y*8.4)+vec2(fx.w*7.,40.))-.5;
		float body=1.-length(z*vec2(1./span,mix(4.6,2.5,rush)))+flow*1.25;
		hot=smoothstep(.5,1.05,body)*(1.-smoothstep(.1,.72,t))*1.15;
		mid=smoothstep(-.02,.72,body);
		shade=.4*smoothstep(-.2,.2,body);
	} else {
		// A small blow in a crowd: one torn puff of light thrown along the attack, clear of the target's head.
		vec2 z=turn(p,-fx.w);
		float rush=t*(2.-t);
		z.x+=.36-.66*rush;
		float flow=gas(vec2(z.x*4.4-t*7.,z.y*7.6)+vec2(fx.x*5.3,fx.w*3.)+40.)-.5;
		float body=1.-length(z*vec2(mix(2.7,1.35,rush),mix(3.4,2.1,rush)))+flow*1.5*(.35+rush);
		float grain=gas(vec2(z.x*13.-t*16.,z.y*19.)+vec2(fx.w*5.,40.));
		hot=smoothstep(.5,1.15,body+.5*(grain-.5))*(1.-smoothstep(.1,.8,t));
		mid=smoothstep(-.05,1.02,body)*(.45+.75*grain);
	}
	vec3 core=mix(hue*1.34+vec3(.145),vec3(1.76,1.7,1.49),clamp(hot,0.,1.));
	vec3 color=mix(vec3(.026,.008,.042),hue*1.07,clamp(mid*1.26,0.,1.));
	ALBEDO=mix(color,core,clamp(hot,0.,1.));
	ALPHA=clamp(max(shade,mid+hot)*fade*edge,0.,.97);
	ALBEDO = TO_SCREEN(ALBEDO);
}
