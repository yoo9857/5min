shader_type canvas_item;
render_mode blend_disabled, unshaded;

// Offline 2x master. Distances below are measured at a 720 px screen width.
uniform vec2 extent;
uniform vec4 tint : source_color;
uniform bool empty;
uniform bool banner;
uniform bool special;

float line(float d, float r) {
	return 1.0 - smoothstep(r-0.28,r+0.28,abs(d));
}

float noise_at(vec2 p){
	vec3 p3 = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	p3 += dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}

float cloud(vec2 p){
	vec2 z=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(noise_at(z),noise_at(z+vec2(1,0)),f.x),
			mix(noise_at(z+vec2(0,1)),noise_at(z+vec2(1,1)),f.x),f.y);
}

vec3 bronze(float l){
	vec3 m=mix(vec3(.13,.055,.069),vec3(.51,.236,.104),smoothstep(.01,.39,l));
	m=mix(m,vec3(.91,.57,.22),smoothstep(.32,.73,l));
	m=mix(m,vec3(1,.849,.48),smoothstep(.64,.91,l));
	return mix(m,vec3(1,.99,.86),smoothstep(.89,1.17,l));
}

vec3 cut_gem(vec3 bg,vec2 p,vec3 hue,float scale){
	p /= scale;
	float d=abs(p.x)*1.12+abs(p.y);
	vec3 c=mix(bg,vec3(.09,.038,.064),1.0-smoothstep(7.25,8.1,d));
	c=mix(c,bronze(.65-p.y*.05+.17*sign(-p.x)),1.0-smoothstep(5.3,6.2,abs(d-1.1)));
	c=mix(c,vec3(.13,.05,.05),1.0-smoothstep(4.8,5.6,d));
	float facet=step(p.y,p.x)*.32+step(p.y,-p.x)*.52;
	vec3 stone=hue*(.37+facet)+.36*smoothstep(3.2,4.6,p.y);
	stone+=vec3(.54,.66,.76)*line(p.y+1.8,.51)*line(p.x+.33,1.17);
	return mix(c,stone,1.-smoothstep(3.64,4.62,d));
}

float border(vec2 p){
	float edge = min(p.x,extent.x-p.x)-.95;
	float mid = abs(p.x-extent.x*.5);
	float top = p.y - (banner ? 7.0 : 13.0) - .087*mid;
	float bottom = extent.y-p.y-2.0;
	if (banner) bottom -= mid*.29;
	float upper = (edge+top-(banner?8.:11.))*.7071;
	float lower = (edge+bottom-(banner?3.:9.0))*.7071;
	return min(min(edge,top),min(bottom,min(upper,lower)));
}

void fragment(){
	vec2 p=UV*extent;
	float d=border(p);
	float y=p.y;
	float w=extent.x;
	float x=p.x-w*.5;
	float side=w*.5-abs(x);
	float u=x/(w*.5);
	float f=extent.y-y;
	float head=y-(banner?7.:13.)-.087*abs(x);
	float foot=f-2.-(banner?abs(x)*.29:0.);
	vec2 normal=vec2(border(p+vec2(.25,0))-border(p-vec2(.25,0)),
			border(p+vec2(0,.25))-border(p-vec2(0,.25)))*2.;
	float sun=dot(normal,vec2(.42,.84));
	float grain=(cloud(p*.35)-.5)*.098+(cloud(p*.16)-.5)*.075+(noise_at(floor(p*2.))-.5)*.052;
	float wave=.104*sin(.128*y+.039*x)+.097*cos(.224*x+.067*y)+.073*sin(.32*y-.11*x);
	float shine=exp(-abs(y-31.)*.15)+exp(-abs(y-109.)*.23)+exp(-abs(y-152.)*.12);
	float l=.48+.19*sun+wave+.14*shine+grain;
	vec3 rim=vec3(.095,.041,.07);
	rim=mix(rim,bronze(.22+.12*sun+wave),smoothstep(.85,1.38,d));
	rim=mix(rim,bronze(l+.25+.19*sun),smoothstep(1.58,2.1,d));
	rim=mix(rim,bronze(l-.05),smoothstep(2.64,3.37,d));
	rim=mix(rim,bronze(.33-.17*sun+wave+grain),smoothstep(4.66,5.25,d));
	rim=mix(rim,bronze(.1),smoothstep(5.54,6.1,d));
	rim=mix(rim,bronze(l+.16-.23*sun),line(d-6.99,.58));
	rim+=vec3(.37,.28,.22)*line(d-2.17,.27);
	// Raised outer corner mounts with a dark engraved seam.
	float pad=min(side+head,side+foot+3.0);
	float endcap=1.-smoothstep(25.5,26.2,pad);
	rim*=1.-.76*line(pad-26.65,.61);
	rim+=vec3(.48,.37,.14)*line(pad-25.03,.55);
	float joint=min(abs(y-49.),abs(y-133.0));
	rim*=1.-.71*line(joint-.65,.56);
	rim+=vec3(.31,.22,.14)*line(joint-1.89,.48);
	vec3 hue=tint.rgb;
	vec2 rel=vec2(x*2.2/w,(y-76.)*.019);
	float rad=length(rel);
	float halo=max(0.,1.09-.91*rad);
	float a=atan(rel.y,rel.x+.0001);
	float rays=pow(.5+.5*cos(16.*a+.68*sin(5.*a)),5.)*.28;
	float backlight=(.12+.93*halo+rays*halo+.15*smoothstep(60.,99.,y));
	vec3 paint=vec3(.06,.062,.134)+hue*backlight+.68*grain;
	paint+=hue*line(rad-.731,.009)*.34+hue*line(rad-.793,.003)*.31;
	paint+=vec3(.21,.12,.04)*smoothstep(.34,.97,halo);
	if (banner) {
		float satin=.52+.15*cos(u*8.)+.08*cos(18.*u+.5);
		paint=vec3(.07,.04,.09)+hue*(satin+.19*halo-.21*smoothstep(65.,127.,y))+grain*.69;
		paint+=hue*line(side-11.,.78)*.56;
		paint+=bronze(.64)*line(foot-10.,.43)*.72;
		paint*=1.-.3*smoothstep(67.,87.,y);
	} else if (empty) {
		paint=vec3(.095,.087,.163)+vec3(.146,.139,.182)*halo+grain*.59;
		vec2 v=vec2(x,y-75.);
		float r=length(v);
		float angle=atan(v.y,v.x+.0001);
		float badge=abs(x)+abs(v.y)*.78;
		float motif=max(line(badge-22.,1.3),line(badge-27.,.56));
		motif+=line(r-32.,.8)*smoothstep(.26,.53,abs(cos(angle)));
		motif+=line(r-36.,.67)*smoothstep(.34,.43,abs(cos(angle)))*step(.3,cos(29.*angle));
		motif+=line(abs(x)*.33+abs(v.y)-18.,.66)*step(27.,abs(x))*step(abs(x),54.);
		motif+=1.-smoothstep(2.96,3.46,sqrt(abs(v.x*v.y))*.59+r*.17);
		paint+=vec3(.51,.47,.65)*motif*.72;
		paint+=vec3(.42,.37,.57)*line(abs(x)-54.,2.6)*line(v.y,1.3);
	} else {
		// Rounded ledge under the illustration and dark inset for the price.
		float shelf=y-101.-2.9*u*u;
		vec3 wood=vec3(.105,.067,.114)+.065*hue+.04*cos(x*.088)+.53*grain;
		wood+=vec3(.09,.06,.047)*exp(-abs(shelf)*.15);
		paint=mix(paint,wood,smoothstep(-6.,.0,shelf));
		paint=mix(paint,bronze(.56+.16*cos(.2*x)),line(shelf-.75,1.07));
		paint+=vec3(.46,.37,.13)*line(shelf+.66,.39);
		float contact=length(vec2(x/43.,(y-100.)*.12));
		paint*=.29+.71*smoothstep(.04,1.08,contact);
		float coin=y-130.+min(0.,side-19.)*.38;
		paint=mix(paint,vec3(.063,.043,.083)+.046*hue+.28*grain,smoothstep(-.52,.8,coin));
		paint+=bronze(.64)*line(coin-.49,.45)*(.72-.37*abs(u));
		paint+=hue*.14*exp(-abs(coin-1.)*.19);
	}
	paint*=.45+.55*smoothstep(7.,16.,d);
	paint+=hue*.27*exp(-abs(d-9.)*.45);
	vec3 rgb=mix(rim,paint,smoothstep(7.14,7.88,d));
	// Dressed binding at the shoulders and foot, jewel held between the bevels.
	float corners=max(0.,min(endcap,smoothstep(6.0,8.,d)));
	rgb=mix(rgb,bronze(.48+.25*sun+wave+grain),corners);
	if (d>0.) {
		if (head<30.) rgb=cut_gem(rgb,vec2(side-9.94,head-9.9),hue,.94);
		if (!banner && !empty) {
			vec2 jewel=vec2(side-13.,y-144.);
			if (special) {
				rgb+=bronze(.68)*.76*line(jewel.y,.51)*smoothstep(0.,6.,jewel.x)*(1.-smoothstep(28.,40.,jewel.x));
				jewel.x-=14.;
			}
			rgb=cut_gem(rgb,jewel,hue,.76);
		}
	}
	if (empty) {
		float mono=dot(rgb,vec3(.30,.54,.16));
		rgb=mix(rgb,vec3(.77,.77,1.)*mono,.77);
		rgb*=.84;
	}
	float alpha=smoothstep(-.23,.41,d);
	COLOR=vec4(rgb,alpha);
}
