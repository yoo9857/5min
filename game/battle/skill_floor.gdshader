shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// One world-aligned plane per cast, submitted behind the characters.
varying flat vec4 fx;
varying flat vec3 hue;

void vertex() {
	fx=INSTANCE_CUSTOM;
	hue=COLOR.rgb;
}

float pen(float d,float w,float aa) {
	return 1.-smoothstep(max(0.,w-aa),w+aa,abs(d));
}

vec2 fold(vec2 p, float theta, float n) {
	float s=TAU/n;
	float a=mod(theta+s*.5,s)-s*.5;
	return vec2(cos(a),sin(a))*length(p);
}

float hash(float p) { return fract(sin(p*48.21)*1547.51); }

void fragment() {
	int m=int(fx.x+.5);
	float t=fx.y;
	float seed=fx.z;
	vec2 p=(UV-.5)*2.22;
	float r=length(p);
	float aa=max(.003,min(.027,fwidth(r)*.7));
	if (r>1.10) { discard; }
	float a=atan(p.y,p.x+.00001);
	float sweep=1.-pow(1.-smoothstep(0.,.64,t),2.);
	float wave=.16+.84*sweep;
	float fade=1.-smoothstep(.46,1.,t);
	float rim=pen(r-wave,.015,aa);
	float light=0.;
	float glow=.16*pen(r-wave,.09,.09);
	float shade=0.;
	vec3 ink=hue;
	vec3 dark=mix(vec3(.009,.004,.022),hue*.115,.58);

	if(m==0 || m==15) {
		// Two rising blades. Their sharp ends run ahead of the trailing ink.
		float f=fract(a/PI+seed-1.92*(1.-pow(1.-t,2.4)));
		float axis=.39+.54*f+.045*sin(PI*f);
		float blade=sin(PI*pow(f,1.7));
		float h=r-axis;
		light=pen(h,.078*blade,aa)*(.35+f)*smoothstep(.01,.14,f);
		light+=pen(h-.086*blade,.010,aa)*f;
		light+=pen(h+.155*blade,.013,aa)*blade;
		shade=.76*pen(h+.036,.135*blade,.025);
		glow+=.49*pen(h,.11,.115)*blade+rim*.46;
		if(m==15){ ink=mix(hue,vec3(1.,.03,.36),f); }
	} else if(m==1 || m==2 || m==3 || m==13) {
		// Jagged fissures split in two. A dark scar remains after the shock.
		float n=m==13 ? 7. : 11.;
		float sector=(a/TAU+.5)*n+seed;
		float rnd=hash(floor(sector)+seed);
		float z=(fract(sector)-.5)*r;
		float kink=.042*sin(r*28.+rnd*10.)+.024*sin(52.*r+seed*8.)+.05*sin(14.*r);
		float fissure=abs(z-kink);
		fissure=min(fissure,abs(z+kink*.53+(r-.52)*.58)+.011);
		float size=(.024+.032*rnd)*(1.-r*.79);
		float outer=.75+.23*rnd;
		float mask=1.-smoothstep(min(outer,wave)-.14,min(outer,wave),r);
		light=pen(fissure,size,aa)*mask*(1.18-.71*t)+rim*.52;
		shade=(.50+.42*pen(fissure,size+.05,aa))*mask;
		glow+=mask*(.17+.74*pen(fissure,size*1.3,.067))*(1.-t);
		float shock=wave+.036*sin(a*9.+seed)+.015*sin(a*26.);
		if(m==2 || m==3) {
			float flame=sin(a*13.+r*8.-t*13.)*.039+sin(a*21.+t*14.)*.061;
			light+=pen(r-shock+.065+flame,.045,.029)*(.77+.41*sin(a*9.+t*9.));
			glow+=.44*mask;
			ink=mix(hue,vec3(1.,.38,.014),smoothstep(.0,.78,r));
		} else {
			light+=pen(r-shock,.018,aa)*(.63+.41*cos(a*6.));
		}
	} else if(m==6 || m==7) {
		vec2 q=fold(p,a+seed,6.);
		float b=abs(q.y);
		float twig=min(abs(q.x-b-.34),min(abs(q.x-b-.56),abs(q.x-b-.74)));
		float flake=max(pen(b,.018,aa),pen(twig,.016,aa)*(1.-smoothstep(.09,.20,b)));
		float diamond=abs(q.x-.755)+b*1.47;
		float crystal=pen(diamond-.139,.018,aa)+.36*step(diamond,.138);
		float mask=1.-smoothstep(wave-.066,wave,r);
		light=mask*max(flake,crystal)+rim*.93;
		light+=pen(q.x-.809,.009,aa)*mask;
		light+=pen(r-.964,.008,aa)*mask*(.67+.33*cos(a*36.));
		glow+=mask*(.18+.36*pen(b,.04,.106));
		shade=mask*(.19+.43*pen(b,.044,.039));
	} else if(m==14) {
		vec2 q=fold(p,a+.65*r+.46*t,9.);
		float stem=abs(q.y+.049*sin(q.x*9.));
		float leaf=abs(q.y)-.32*abs(sin(r*9.))*(.54-.35*r);
		float grow=1.-smoothstep(wave-.18,wave,r);
		shade=grow*(.26+.64*pen(stem,.082,aa));
		light=grow*(.96*pen(stem,.019,aa)+.69*pen(leaf,.035,aa));
		glow+=grow*pen(stem,.06,.14)*.43;
	} else if(m==16) {
		float f=fract(a/TAU*3.+r*1.26+t*1.73);
		float width=.045+.075*sin(PI*r);
		shade=1.-smoothstep(.44,1.,r);
		glow+=.44*pow(max(f,.001),4.)+.72*pen(r-.61,.035,.13);
		light=pen(f-.76,width,.052)*smoothstep(.07,.60,r)*(1.-smoothstep(.70,1.,r));
		light+=pen(r-.59-.04*sin(a*5.+t*6.),.015,aa);
		ink=mix(vec3(.096,.019,.54),hue,f);
		glow*=smoothstep(.11,.29,r);
	} else {
		// Constellation, restorative sigil, holy seal or war chevrons.
		float n=m==4 ? 8. : (m==5 ? 12. : (m==9 || m==12 ? 4. : 6.));
		vec2 q=fold(p,a+((m==9||m==12) ? .7854 : seed+.7*t),n);
		float b=abs(q.y);
		float gate=smoothstep(.01,.22,t);
		float arrow=pen(q.x+.74*b-.89,.023,aa)*(1.-smoothstep(.10,.22,b));
		float gem=abs(q.x-.76)+b*1.62;
		float dots=pen(gem-.126,.015,aa);
		float glyph=arrow+dots+.66*pen(q.x-.62,.009,aa);
		if(m==8 || m==9 || m==12) {
			float lobe=abs(length(vec2(q.x-.57,q.y*1.18))-.29);
			glyph=pen(lobe,.015,aa)+pen(gem-.17,.014,aa)+.87*pen(b,.013,aa)*step(.63,r);
		} else if(m==10 || m==11) {
			glyph=arrow+pen(q.x+.69*b-.72,.055,aa)*(1.-smoothstep(.06,.31,b));
		}
		float band=pen(r-.91,.012,aa)+pen(r-.985,.008,aa);
		light=rim*.72+gate*(glyph+band)*smoothstep(.25,.65,r)*(1.-smoothstep(.975,1.02,r));
		glow+=.34*gate*pen(r-.80,.126,.15);
		shade=gate*.4*pen(r-.78,.19,.10);
	}
	float bound=(1.-smoothstep(1.,1.10,r))*fade;
	vec3 color=mix(dark,ink*1.16,clamp(.25*light+1.6*glow,0.,1.));
	color=mix(color,ink*1.85+vec3(.63,.69,.82),smoothstep(.23,1.05,light));
	ALBEDO=color;
	ALPHA=clamp(max(shade,glow+light)*bound,0.,.94);
}
