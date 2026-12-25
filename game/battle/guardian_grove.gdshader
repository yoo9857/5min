shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D grove : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D sprig_0 : source_color, filter_linear, repeat_disable;
uniform sampler2D sprig_1 : source_color, filter_linear, repeat_disable;
uniform sampler2D sprig_2 : source_color, filter_linear, repeat_disable;
uniform sampler2D sprig_3 : source_color, filter_linear, repeat_disable;
uniform sampler2D sprig_4 : source_color, filter_linear, repeat_disable;
uniform vec4 sun : source_color;
uniform vec4 shade : source_color;
uniform float power = 1.0;
uniform bool winter = false;
uniform vec3 life = vec3(1.,0.,0.);
varying flat vec3 style;
varying flat float flutter;

void vertex(){
	style=COLOR.rgb;
	int k=int(style.r*16.+.5);
	float phase=style.b*TAU;
	float b=sin(TIME*1.40+phase*.52+VERTEX.x*.74);
	float gust=.63*b+.37*sin(TIME*2.12+phase+.37*VERTEX.y);
	float live=smoothstep(0.,.3,life.x);
	vec3 offset=VERTEX;
	flutter=gust;
	if(k==0){
		float sway=(.3+.7*(1.-UV.y))*live;
		offset.xy+=vec2(gust*.080,.043*b)*sway;
	} else if(k==6 || k==7){
		float end=k==7 ? UV.y : 1.;
		offset.x+=.052*live*end*sin(TIME*1.73+VERTEX.x*2.);
	} else if(k==8) {
		offset.x+=.03*b;
	} else if(k==9) {
		float t=fract(TIME*(.093+.054*style.b)+style.g);
		float a=phase+TAU*t*.66;
		offset.x+=2.34*cos(a)+t*.68;
		offset.y+=1.72-4.51*t+.21*b;
		flutter=smoothstep(0.,.15,t)*(1.-smoothstep(.76,1.,t));
	} else {
		offset.x+=.045*(1.-UV.y)*gust;
	}
	vec4 center=VIEW_MATRIX*MODEL_MATRIX[3];
	vec4 pos=center+vec4(offset,0.);
	pos.xyz*=1.-.65/max(1.,-center.z);
	POSITION=PROJECTION_MATRIX*pos;
}

void fragment(){
	int k=int(style.r*16.+.5);
	float warm=style.g;
	float ph=style.b*TAU;
	float alive=smoothstep(0.,.38,life.x);
	float lamp=(.73+.27*sin(TIME*2.15+ph))*(1.+.42*life.y);
	vec2 q=2.*UV-1.;
	vec3 ink=vec3(0.);
	float coverage=0.;
	if(k==0){
		vec4 src=LINEAR4(texture(grove, UV2/vec2(textureSize(grove,0)),-.25));
		float l=dot(src.rgb,vec3(.24,.65,.11));
		float green=smoothstep(-.008,.06,src.g-.73*src.r);
		float crop=length(q*vec2(.97,.99));
		float cut=.75+.24*smoothstep(.11,.58,l);
		float local=(1.-smoothstep(cut-.15,cut,crop))*(1.-smoothstep(.61,.97,UV.y));
		coverage=local*green*smoothstep(.16,.78,src.a);
		vec3 deep=vec3(.004,.052,.072);
		vec3 jade=mix(vec3(.007,.263,.25),vec3(.07,.58,.24),warm);
		vec3 gold=mix(vec3(.36,.89,.46),vec3(1.15,1.39,.32),warm);
		vec3 leaf=mix(deep,jade,smoothstep(.032,.41,l));
		leaf=mix(leaf,gold,smoothstep(.36,.81,l)*(.54+.46*warm));
		float uplight=(1.-UV.y)*(.53+.41*warm);
		ink=leaf*(.30+.53*l+.36*uplight+.063*flutter);
		ink*=mix(LINEAR4(shade).rgb,LINEAR4(sun).rgb,.45+uplight*.51)*clamp(power,.50,1.09);
		ink+=vec3(.74,.42,.055)*pow(max(0.,l),4.)*warm*(.32*lamp+.28*life.y);
	} else if(k<6){
		vec4 herb;
		if(k==1){ herb=LINEAR4(texture(sprig_0,UV2)); }
		else if(k==2){ herb=LINEAR4(texture(sprig_1,UV2)); }
		else if(k==3){ herb=LINEAR4(texture(sprig_2,UV2)); }
		else if(k==4){ herb=LINEAR4(texture(sprig_3,UV2)); }
		else { herb=LINEAR4(texture(sprig_4,UV2)); }
		coverage=smoothstep(.14,.92,herb.a)*(1.-smoothstep(.81,1.,UV.y));
		ink=herb.rgb*vec3(.64,.81,.82)*(.38+.62*(1.-UV.y))*mix(LINEAR4(sun).rgb,LINEAR4(shade).rgb,.5);
		ink+=vec3(.012,.069,.045)*herb.g;
	} else if(k==6) {
		float d=length(vec2(q.x*1.58,q.y+.10))+.20*abs(q.x);
		float petal=1.-smoothstep(.17,.36,d);
		float halo=pow(max(0.,1.-length(q)),2.);
		coverage=petal+.43*halo;
		ink=mix(vec3(1.65,.51,.016),vec3(2.3,1.72,.42),petal)*lamp;
	} else if(k==7) {
		float n=UV.y*(5.+style.b*3.);
		float curve=.16*sin(n*1.23+ph);
		float x=q.x-curve;
		float side=sign(fract(n*.5)-.5);
		float u=x*side;
		float v=fract(n)-.46;
		float shape=abs(u-.27)*1.62+abs(v-u*.37);
		float leaf=(1.-smoothstep(.29,.46,shape))*(1.-smoothstep(.80,1.,UV.y));
		float strand=1.-smoothstep(.055,.20,abs(x));
		coverage=max(leaf,strand);
		ink=mix(vec3(.036,.13,.038),vec3(.96,.61,.045)*lamp,smoothstep(.19,.99,UV.y)*(.5+.5*leaf));
	} else if(k==8) {
		float d=length(q);
		float a=atan(q.y,q.x+.0001);
		float petal=1.-smoothstep(.53,.74,d+.18*cos(5.*a));
		coverage=petal;
		ink=mix(vec3(1.18,.59,.06),vec3(1.53,1.31,.59),smoothstep(.08,.56,d))*lamp;
	} else {
		float t=TIME*2.+ph;
		float flip=.4+.6*abs(cos(t*1.9));
		vec2 r=mat2(vec2(cos(t),sin(t)),vec2(-sin(t),cos(t)))*q;
		float shape=abs(r.x+.30*r.y*r.y)/flip*1.7+pow(abs(r.y),1.57);
		coverage=(1.-smoothstep(.49,.77,shape))*flutter;
		ink=mix(vec3(.19,.58,.08),vec3(1.67,1.03,.14),style.b)*(.62+.63*step(0.,r.x));
	}
	if(coverage<.018){discard;}
	float l=dot(ink,vec3(.26,.65,.09));
	if(winter && (k<6 || k==9)) {
		vec3 blue=mix(vec3(.006,.038,.14),vec3(.062,.46,.72),smoothstep(.0,.24,l));
		float snow=smoothstep(.058,.36,l+.12*(.53-UV.y));
		ink=mix(blue,vec3(.91,1.1,1.35),snow)*(.84+.25*flutter);
	}
	vec3 faded=vec3(.62,.32,.14)*l;
	if(life.x<=0.){faded=vec3(.38,.34,.41)*l;}
	ink=mix(faded,ink,alive);
	ink+=abs(life.z)*l*(life.z>0. ? vec3(.62,.035,.008) : vec3(.05,.96,.38));
	ALBEDO=ink;
	ALPHA=clamp(coverage,0.,1.)*(k>=6?alive:1.);
	ALBEDO = TO_SCREEN(ALBEDO);
}
