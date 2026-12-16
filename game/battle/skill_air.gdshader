shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// World-space centres; camera-facing fragments have independent width and height.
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
	if(fx.x<19.5) {v.y+=extent.y*.70;}
	else if(fx.x<31.5) {v.y+=.70;}
	POSITION=PROJECTION_MATRIX*v;
}

float silk(float d,float w,float aa){
	return 1.-smoothstep(max(0.,w-aa),w+aa,abs(d));
}

float star(vec2 p){
	p=abs(p);
	return max(0.,1.-.82*(p.x+p.y)-12.*p.x*p.y);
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

float bolt(float y, float seed){
	float q=floor(y);
	return mix(seed1(q+seed),seed1(q+1.+seed),fract(y))-.5;
}

void fragment() {
	int m=int(fx.x+.5);
	float t=fx.y;
	float seed=fx.z;
	vec2 p=xy;
	float aa=min(.08,fwidth(xy.x)*.65);
	float edge=1.-smoothstep(.83,1.,max(abs(p.x),abs(p.y)));
	vec3 ink=hue;
	float hot=0.;
	float mid=0.;
	float shade=0.;
	float fade=1.-smoothstep(.46,1.,t);
	float fall=1.-smoothstep(.0,.42,t);
	float r=length(p);
	if(m>=32) {
		int k=m-32;
		float spin=fx.w+3.3*t;
		vec2 z=turn(p,spin);
		if(k==1 || k==3 || k==6 || k==7 || k==14) {
			float d=(k==1 || k==3) ? max(abs(z.y)*1.22,abs(z.x)*1.52) : abs(z.x)*2.2+abs(z.y);
			mid=1.-smoothstep(.67,.93,d);
			shade=silk(d-.84,.19,.11);
			hot=mid*(.19+.81*step(z.x+.18*z.y,0.));
			if(k==1 || k==3){ink*=.38;hot*=.44;}
		} else if(k==8 || k==9) {
			float d=max(min(abs(p.x),abs(p.y))-.17,max(abs(p.x),abs(p.y))-.64);
			hot=silk(max(0.,d),.05,.1);
			mid=silk(r,.45,.48);
		} else {
			hot=star(turn(p,k==5 ? spin : .03))*1.94;
			mid=1.2*pow(max(0.,1.-r),2.);
		}
		fade=1.-smoothstep(.7,1.,t);
	} else if(m==25) {
		vec2 z=turn(p,fx.w);
		float ray=pow(.5+.5*cos(5.*atan(z.y,z.x+.0001)),5.);
		float tips=smoothstep(.035,.47,r)*(1.-smoothstep(.43,.93,r));
		float dist=r-.17-.56*t;
		hot=star(z*1.5)*fall+ray*silk(dist,.21,aa)*tips;
		mid=ray*silk(dist,.24,.11)*tips+.56*silk(r,.07,.23)*fall;
		shade=.43*ray*tips;
	} else if(m>=20) {
		// Hostile contact reads along the attack direction, clear of the target's head.
		vec2 z=turn(p,-fx.w);
		z.x+=.25-.54*t;
		float d=abs(z.x)+abs(z.y)*2.52;
		if(m==20 || m==24) {
			float b=length(z*vec2(1.,1.32));
			float a=atan(z.y,z.x+.0001);
			float rad=.11+.53*(1.-pow(1.-t,2.));
			d=abs(b-rad-.07*sin(7.*a))*(m==20?4.:7.);
		} else {
			float n=m==22 ? .28 : .45;
			d=min(abs(z.y+n*z.x),abs(z.y-n*z.x))*6.+z.x*z.x*1.52;
		}
		hot=1.-smoothstep(.12,.54,d);
		hot+=star(z*1.2)*fall;
		mid=.87*(1.-smoothstep(.22,1.14,d));
		shade=.56*(1.-smoothstep(.8,1.34,d));
	} else if(m==2 || m==3) {
		// A hot rising plume, cooling ember rim and diagonal re-entry tail.
		float h=p.y+.66;
		vec2 z=vec2(p.x,h-.36-.32*t);
		vec2 noise=vec2(p.x*5.2+seed*17.,h*3.9-t*5.1);
		float ch=vapor(noise)+.42*vapor(noise*2.37);
		float b=length(z*vec2(1.15,1.11));
		float skin=.26+.29*sin(PI*pow(t,.68))+.31*(ch-.73);
		float base=smoothstep(-.03,.16,h);
		float tongue=1.-smoothstep(skin-.20,skin+.09,b+.12*z.y);
		float fire=base*(1.-.56*t)*tongue;
		mid=fire*(.56+.34*ch);
		float sheet=silk(b-skin+.15,.075,.09);
		hot=fire*(.12+.59*sheet+.12*clamp(ch,0.,1.));
		shade=base*(1.-smoothstep(skin-.03,skin+.112,b))*.49;
		ink=mix(vec3(.61,.019,.001),vec3(1.,.21,.004),clamp(.68*ch+.1,0.,1.));
		if(m==3) {
			// The exposed volcanic core and its incandescent wake share one axis.
			float ray=p.x-h*.455;
			float hit=1.-smoothstep(.055,.47,t);
			float trail=hit*base*silk(ray+.057*(ch-.6),.106,.143);
			mid+=trail;
			hot+=.61*hit*silk(ray,.035,.042)*base;
			float rock=length(vec2(p.x-.093,h-.42+.43*t));
			float inside=1.-smoothstep(.165,.239,rock+.074*(ch-.7));
			float vein=silk(ch-.67,.016,.057);
			float shell=inside*(1.-smoothstep(.2,.46,t));
			ink=mix(ink,vec3(.11,.036,.042),shell);
			hot=mix(hot,vein*.62,shell);
			mid=mix(mid,1.,shell);
		} else {
			float arc=length(vec2(p.x,(h-.32)*1.29));
			float crown=silk(arc-.42-.13*t,.027,.042);
			hot+=crown*fire*.39;
		}
		hot+=star(vec2(p.x,h-.22)*vec2(2.,3.6))*.9*fall;
	} else if(m==13) {
		float y=p.y+.69;
		float st=floor(t*8.)+seed*8.;
		float main=bolt(y*6.,st)*.28+bolt(y*14.,st)*.13;
		float d=abs(p.x-main);
		float fork=abs(abs(p.x+main*.43)-.57*abs(y-.84));
		float life=smoothstep(-.1,.0,y)*(.41+.59*pow(cos(t*12.),2.));
		hot=(silk(d,.027,aa)+silk(fork,.006,aa)*.73)*life;
		mid=(silk(d,.087,.128)+silk(fork,.034,.058)*.68)*life;
		hot+=star(vec2(p.x,y-.16)*vec2(2.9,4.4))*.93;
		hot*=.86;
		mid*=.82;
		shade=silk(d,.15,.09)*.48;
	} else if(m==16) {
		vec2 z=turn(p+vec2(0,.247),-.22);
		float b=length(z);
		float disk=length(z*vec2(.97,3.4));
		float radius=.19+.21*sin(PI*t);
		float a=atan(z.y,z.x+.001);
		float swirl=sin(3.*a+18.*b+13.*t)*.044;
		float rim=b-radius;
		shade=1.-smoothstep(.0,.07,rim);
		mid=silk(rim,.082,.164)+silk(disk+.14*swirl-.69,.12,.25);
		hot=.94*silk(rim,.015,aa)+.73*silk(disk+swirl-.69,.027,aa);
		mid*=smoothstep(-.095,.001,rim);
		hot*=smoothstep(-.039,.004,rim);
		ink=mix(vec3(.11,.008,.69),vec3(.92,.035,1.43),smoothstep(-.28,.37,z.x));
	} else if(m==6 || m==7 || m==14 || m==1) {
		// Faceted ice, volcanic upheaval and curved shoots grow from separate roots.
		vec2 q=p+vec2(0,.66);
		float spread=m==7 ? .63 : .88;
		float open=.36+.64*smoothstep(0.,.28,t);
		for(int j=0;j<7;j++){
			float i=float(j)-3.;
			float rnd=seed1(seed+float(j)*1.63);
			float base=i*spread*.246;
			float u=q.y+.11*cos(i*1.5);
			float tall=(.62+.61*rnd)*open;
			if(m==1){tall*=.66;}
			if(m==7){tall*=1.12;}
			float lean=i*.138;
			float x=q.x-base-u*lean;
			float width=(m==1?.142:.109)*(.87+.23*rnd);
			if(m==14) {
				x+=.10*sin(u*5.-i+t*3.)-.03*sin(i*3.);
				width=.041+.057*max(.0,sin(u*16.+i*4.));
			}
			float h=u/max(.01,tall);
			float blade=abs(x)*(.69+.45*h)+max(0.,h-.56)*.264;
			float mask=smoothstep(-.03,.17,h)*(1.-smoothstep(.83,1.,h));
			float face=mask*silk(blade,width,aa);
			shade=max(shade,mask*silk(blade,width+.028,aa)*.89);
			mid=max(mid,face*(.57+.4*step(x,0.)));
			hot=max(hot,mask*silk(x+.16*width,.008,aa)*step(blade,width)+face*smoothstep(.41,.89,h)*.69);
		}
		if(m==1 || m==14){hot*=.54;ink*=.75;}
		if(m==1){mid*=.69;fade*=1.-smoothstep(.3,.77,t);}
	} else if(m==0 || m==15) {
		vec2 z=turn(p+vec2(0,.23),m==15?-.70:.30);
		float d=m==15 ? min(abs(z.y),abs(z.x)) : abs(z.y+.31-.71*z.x*z.x);
		float g=1.-smoothstep(.46,.96,length(z));
		float trail=1.-smoothstep(.01,.43,abs(d));
		hot=silk(d,.022+.036*fall,aa)*g;
		mid=trail*g;
		shade=g*silk(d,.162,.08);
		fade=1.-smoothstep(.12,.66,t);
	} else if(m==8 || m==9 || m==12) {
		float h=p.y+.7;
		float beam=abs(p.x);
		float lift=.5+.5*cos(p.x*37.+seed*18.);
		float col=(.18+.29*lift)*silk(beam,.32,.24)*smoothstep(.0,.47,h);
		mid=col;
		if(m==12) {
			// Layered golden feathers rise in a fan from the hero's shoulders.
			float open=smoothstep(0.,.36,t);
			float x=beam*(1.21-.28*open);
			for(int i=0;i<5;i++) {
				float n=float(i);
				float u=(x-.10)/(.83-.071*n);
				float arc=.58-.075*n+(.79-.135*n)*u*(.23+.77*u);
				float w=sin(PI*clamp(u,0.,1.))*(.068-.006*n);
				float feather=(1.-smoothstep(w,w+.022,abs(h-arc)))*step(.0,u)*step(u,1.);
				hot=max(hot,feather*(.19+.39*u+.16*step(arc,h)));
				mid=max(mid,feather*.88);
				shade=max(shade,silk(h-arc,w+.015,.023)*step(.0,u)*step(u,1.)*.57);
			}
			hot+=.36*silk(beam,.026,aa)*smoothstep(.44,.99,h);
			hot+=star(vec2(p.x*2.94,(h-1.18)*2.3))*1.01;
		} else if(m==9) {
			float altar=length(vec2(p.x,(h-1.27)*3.4));
			hot+=silk(altar-.32,.025,aa)*.84;
			mid+=silk(altar-.32,.06,.12)*.54;
			hot+=star(vec2(p.x*3.7,(h-1.26)*2.47))*.9;
			float veil=abs(beam-.52+.09*sin(h*3.-t*5.));
			mid+=silk(veil,.054,.14)*.45;
			hot+=silk(veil,.009,.016)*.48;
		} else {
			float helix=abs(p.x-.58*sin(h*5.6-7.*t));
			hot+=silk(helix,.025,aa)*smoothstep(.01,.46,h);
			mid+=silk(helix,.061,.08)*smoothstep(.01,.46,h);
		}
	} else {
		float h=p.y+.18;
		float a=atan(h,p.x+.0001);
		float radius=length(vec2(p.x,h));
		float waves=m==4 ? 8. : (m==5 ? 12. : 6.);
		float tooth=pow(.5+.5*cos(a*waves+seed*TAU),5.);
		float d=radius-.35-tooth*.43-.14*t;
		mid=.76*silk(d,.081,.163);
		hot=.93*silk(d,.031,aa)*(.44+.56*tooth);
		shade=silk(d,.12,.055)*.48;
		if(m==10 || m==11) {
			float x=abs(p.x);
			float f=p.y+.67;
			float drift=vapor(vec2(p.x*7.,f*3.6-t*5.));
			float flare=x-.48-.18*sin(2.81*f)-.105*(drift-.55);
			float life=smoothstep(.0,.2,f)*(1.-smoothstep(.71,1.48,f+.38*(.5-drift)));
			float flame=silk(flare,.074,.17)*life;
			mid=flame+.24*mid;
			hot=.36*hot+life*.63*silk(flare,.027,.048);
			if(m==11) {
				float horn=f-.39-(x-.31)*(1.56+.55*sin(3.*x));
				hot+=.69*silk(horn,.027,.044)*smoothstep(.19,.54,x);
			} else {
				float chevron=abs(f+.82*x-1.39);
				hot+=silk(chevron,.021,.023)*smoothstep(.34,.54,x);
			}
		}
	}
	vec3 core=mix(ink*1.34+vec3(.145),vec3(1.76,1.7,1.49),clamp(hot,0.,1.));
	if(m==2 || m==3) {core=mix(vec3(1.4,.24,.005),vec3(1.92,1.21,.26),clamp(hot,0.,1.));}
	vec3 color=mix(vec3(.026,.008,.042),ink*1.07,clamp(mid*1.26,0.,1.));
	if(m==16 && shade>.92){color*=.22;}
	ALBEDO=mix(color,core,clamp(hot,0.,1.));
	ALPHA=clamp(max(shade,mid+hot)*fade*edge,0.,.97);
}
