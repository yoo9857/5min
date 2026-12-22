shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// One world-aligned plane per cast, submitted behind the characters.
// Every skill stands on the hero's magic circle: rims, a belt of rune strokes, a trimmed middle band and an inner
// figure with a heart, drawn as glowing lines whose bands turn against each other. The figure, the trim and the
// heart are the skill's own (design). Nothing runs outward
// across the ground: the circle is written in while the hero winds up (mode 30), burns while the skill lasts
// and dims out. Blades, fissures, vines and the void's whirl are laid over it.
uniform float clock;
uniform sampler2D lattice : filter_linear, repeat_enable;
varying flat vec4 fx;
varying flat vec3 hue;
varying flat float strength;

void vertex() {
	fx=INSTANCE_CUSTOM;
	hue=COLOR.rgb;
	strength=COLOR.a;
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

// Ink wash (Rowen, styles 17 · 18): value noise from the shared lattice, a few octaves of it, and one filled ink shape.
float vnoise(vec2 q) {
	vec2 b=fract(q);
	return textureLod(lattice,(floor(q)+b*b*(3.-2.*b)+.5)/256.,0.).r;
}

float fbm(vec2 q) {
	return (.5*vnoise(q)+.25*vnoise(q*2.03+vec2(1.7,9.2))+.125*vnoise(q*4.12+vec2(5.1,3.3)))/.875;
}

// sd = signed distance to the painted shape (negative inside), wet = how far the ink has crept into the ground.
// Pigment gathers at the edge (darker rim), the body is a little lighter and grainy, and a thin diluted wash
// bleeds out past the edge in uneven fingers.
float ink_fill(float sd, vec2 p, float wet, float seed) {
	// Far from the shape nothing is drawn: skip every lookup there (most of the plane).
	if(sd>.16) { return 0.; }
	vec2 drift=vec2(clock*.32,-clock*.21);
	float s=sd+(fbm(p*9.+seed*13.+drift)-.5)*.045+(vnoise(p*31.+seed*5.-drift*1.7)-.5)*.012;
	float core=1.-smoothstep(-.004,.003,s);
	float rim=core*(1.-smoothstep(0.,.03,-s));
	float wash_w=(.018+.08*wet)*(.4+vnoise(p*5.+seed*3.+drift*.6));
	float wash=(1.-smoothstep(0.,wash_w,s))*(1.-core);
	float fingers=smoothstep(.45,.7,vnoise(p*14.+seed*9.+drift));
	float grain=.88+.16*vnoise(p*36.+seed*7.);
	return clamp(core*(.88+.12*rim)*grain+wash*(.16+.18*fingers),0.,1.);
}

// The ink does not fade evenly: it breaks up into dry islands and is gone (gone = 0 → 1).
float ink_dry(vec2 p, float gone, float seed) {
	float th=gone*1.25-.12;
	return smoothstep(th-.07,th+.07,fbm(p*2.7+seed*5.));
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa=p-a;
	vec2 ba=b-a;
	return length(pa-ba*clamp(dot(pa,ba)/dot(ba,ba),0.,1.));
}

// One of n mirrored sectors around the axis: x runs along the axis, y is the distance from it.
vec2 wedge(float r, float a, float n) {
	float s=TAU/n;
	float f=mod(a+s*.5,s)-s*.5;
	return vec2(cos(f),abs(sin(f)))*r;
}

// One mirrored wedge with its sign kept: y is negative on one flank (for strokes that are not symmetric).
vec2 wedge_raw(float r, float a, float n) {
	float s=TAU/n;
	float f=mod(a+s*.5,s)-s*.5;
	return vec2(cos(f),sin(f))*r;
}

// The circle of each skill: x = points, y = inner figure, z = middle band, w = heart.
// Figures: 0 laced star, 1 snowflake, 2 sun, 3 pinwheel, 4 cross, 5 chevrons, 6 lightning, 7 leaves, 8 crescents,
// 9 sights, 10 masonry. Bands: 0 teeth, 1 waves, 2 flames, 3 beads, 4 arrows. Hearts: 0 ring, 1 eye, 2 gem.
vec4 design(int style) {
	if(style==0) { return vec4(4.,3.,1.,0.); }
	if(style==1) { return vec4(4.,10.,0.,2.); }
	if(style==2) { return vec4(8.,2.,2.,0.); }
	if(style==3) { return vec4(6.,2.,2.,2.); }
	if(style==4) { return vec4(8.,9.,4.,0.); }
	if(style==5) { return vec4(5.,0.,3.,0.); }
	if(style==6) { return vec4(6.,1.,3.,2.); }
	if(style==7) { return vec4(6.,1.,1.,0.); }
	if(style==8) { return vec4(4.,7.,1.,0.); }
	if(style==9) { return vec4(4.,4.,3.,0.); }
	if(style==10) { return vec4(4.,5.,0.,2.); }
	if(style==11) { return vec4(6.,5.,2.,1.); }
	if(style==13) { return vec4(6.,6.,0.,0.); }
	if(style==14) { return vec4(6.,7.,1.,2.); }
	if(style==15) { return vec4(3.,8.,4.,1.); }
	if(style==16) { return vec4(3.,3.,3.,1.); }
	return vec4(8.,0.,3.,0.);
}

// The figure between the heart and the middle band. x = bold line distance, y = thin line distance.
// s = wedge on the figure's axes, z = the wedge half a step round, raw = s with its sign kept, a = the figure's own angle.
vec2 figure(int kind, vec2 s, vec2 z, vec2 raw, float r, float a, float n) {
	float h=PI/n;
	if(kind==1) {
		// Snowflake: an arm on every axis with two barbs and a diamond at its tip, a polygon round the heart.
		float arm=length(vec2(s.y,max(abs(s.x-.42)-.17,0.)));
		float barb=min(seg(s,vec2(.36,0.),vec2(.43,.09)),seg(s,vec2(.47,0.),vec2(.53,.075)));
		float cusp=abs(abs(s.x-.6)+s.y*1.4-.03);
		return vec2(min(arm,barb),min(cusp,abs(z.x-.3)));
	}
	if(kind==2) {
		// Sun: a long ray on every axis and a short one between, standing on a disc.
		float ray=seg(s,vec2(.6,0.),vec2(.31,.075));
		float low=seg(z,vec2(.47,0.),vec2(.31,.055));
		return vec2(min(ray,abs(r-.3)),min(low,abs(r-.265)));
	}
	if(kind==3) {
		// Pinwheel: arms that curl as they run out, each trailed by a finer one.
		vec2 c=wedge(r,a-r*2.7,n);
		vec2 d=wedge(r,a-r*2.7+h*.55,n);
		float blade=length(vec2(c.y,max(abs(r-.42)-.18,0.)));
		float wake=length(vec2(d.y,max(abs(r-.44)-.13,0.)));
		return vec2(blade,min(wake,abs(r-.275)));
	}
	if(kind==4) {
		// Cross: flared arms with a diamond between each pair.
		float flank=seg(s,vec2(.27,.035),vec2(.58,.105));
		float cap=length(vec2(s.x-.58,max(s.y-.105,0.)));
		float jewel=abs(abs(z.x-.43)+z.y-.04);
		return vec2(min(flank,cap),min(jewel,abs(r-.27)));
	}
	if(kind==5) {
		// Chevrons marching outward along every axis.
		float first=max(abs(s.x-.59+s.y*.9),s.y-.115);
		float second=max(abs(s.x-.46+s.y*.9),s.y-.1);
		float third=max(abs(s.x-.34+s.y*.9),s.y-.08);
		return vec2(min(first,second),min(third,length(vec2(z.x-.52,max(z.y-.05,0.)))));
	}
	if(kind==6) {
		// Lightning: a broken stroke on every axis, a short dash between.
		float bolt=min(min(seg(raw,vec2(.25,-.025),vec2(.41,.05)),seg(raw,vec2(.41,.05),vec2(.38,-.035))),seg(raw,vec2(.38,-.035),vec2(.6,0.)));
		return vec2(bolt,min(abs(r-.27),length(vec2(z.x-.55,max(z.y-.04,0.)))));
	}
	if(kind==7) {
		// Leaves: a pointed leaf on every axis with its midrib.
		float leaf=max(abs(length(s-vec2(.43,-.1714))-.2414),abs(s.x-.43)-.17);
		float rib=length(vec2(s.y,max(abs(s.x-.43)-.14,0.)));
		return vec2(leaf,min(rib,abs(r-.265)));
	}
	if(kind==8) {
		// Crescents: a moon on every axis with its horns turned outward, a small star between.
		vec2 c1=s-vec2(.44,0.);
		vec2 c2=s-vec2(.5,0.);
		float outer=max(abs(length(c1)-.135),.115-length(c2));
		float inner=max(abs(length(c2)-.115),length(c1)-.135);
		return vec2(min(outer,inner),min(abs(r-.27),abs(length(z-vec2(.5,0.))-.025)));
	}
	if(kind==9) {
		// Sights: a line and an arrowhead on every axis, a fine ring through them and a bead between.
		float shaft=length(vec2(s.y,max(abs(s.x-.4)-.13,0.)));
		float head=max(abs(s.x-.6+s.y*1.1),s.y-.07);
		return vec2(min(shaft,head),min(abs(r-.43),abs(length(z-vec2(.43,0.))-.03)));
	}
	if(kind==10) {
		// Masonry: two squares set across each other, a smaller pair inside, a joint on every axis.
		float wall=min(abs(s.x-.6*cos(h)),abs(z.x-.6*cos(h)));
		float core=min(abs(s.x-.36*cos(h)),abs(z.x-.36*cos(h)));
		return vec2(wall,min(core,length(vec2(s.y,max(abs(s.x-.5)-.09,0.)))));
	}
	// Laced star: an n-pointed star through its own polygon, with spokes.
	float valley=n==4. ? .5 : (n==5. ? .382 : (n==6. ? .5774 : .7654));
	float star=seg(s,vec2(.6,0.),vec2(cos(h),sin(h))*.6*valley);
	float poly=abs(s.x-.6*valley*cos(h));
	float spoke=length(vec2(s.y,max(abs(r-.43)-.16,0.)));
	return vec2(star,min(poly,spoke));
}

// x = line ink, y = soft halo around the lines, z = the light of the pens while the circle is being written.
// etch runs 0 to 1: the outer band is written from the far side round both flanks, the middle band comes
// back the other way and the figure opens from the heart. Lines come in three weights: bold forms, thin
// secondary strokes and hairline ornament (a shadow line along the figure, dashes, beads, facets). The lighter
// weights drop out as the circle gets small on screen, so a small circle stays a clean emblem.
vec3 magic_circle(vec2 p, float r, float a, int style, float etch, float aa) {
	vec4 plan=design(style);
	float n=plan.x;
	int band_kind=int(plan.z+.5);
	int heart_kind=int(plan.w+.5);
	float fine=1.-smoothstep(.008,.015,aa);
	float micro=1.-smoothstep(.0052,.0085,aa);
	float wb=max(.0115,aa*1.15);
	float wt=max(.0055,aa*.85);
	float wm=max(.0038,aa*.7);
	float coarse=1.-fine;
	float crude=1.-micro;
	// Outer band: rims, a belt of six kinds of rune strokes broken by a studded roundel on every axis,
	// a diamond outside each roundel and a ring of dashes under the outer rim.
	float a1=a+clock*.42;
	vec2 s1=wedge(r,a1,n<3.5 ? 6. : n);
	float seat=length(s1-vec2(.885,0.));
	float belt=n==5. ? 20. : 24.;
	float cell=a1*belt/TAU;
	float kind=hash(floor(cell)+n+float(style));
	float u=(fract(cell)-.5)*TAU/belt*.885;
	float v=r-.885;
	vec2 g=vec2(abs(u),v);
	float bar=length(vec2(u,max(abs(v)-.026,0.)));
	float loop=abs(length(g)-.021);
	float hook=max(abs(v-g.x*1.3+.018),g.x-.03);
	float plus=min(bar,length(vec2(v,max(g.x-.02,0.))));
	float twin=length(vec2(g.x-.012,max(abs(v)-.024,0.)));
	float fork=min(seg(g,vec2(0.,-.026),vec2(0.,.004)),seg(g,vec2(0.,.004),vec2(.02,.026)));
	float rune=kind<.2 ? bar : (kind<.38 ? loop : (kind<.55 ? hook : (kind<.7 ? plus : (kind<.85 ? twin : fork))));
	rune=max(rune,.062-seat);
	float gem=abs(abs(s1.x-.985)+s1.y*1.5-.045);
	float b1=min(abs(r-.93),gem);
	float t1=min(min(min(abs(r-.985),abs(r-.84)),rune),abs(seat-.043))+coarse;
	float m1=abs(r-.957)+step(.5,fract(a1*18./PI))+crude;
	float d1=seat-.014;
	// Middle band, turning the other way: twin rims, the skill's own trim, a moon with a pip between the axes
	// and a string of beads along its inner edge.
	float a2=a-clock*.6;
	float steps=n<5.5 ? n*2. : n;
	float trim;
	if(band_kind==1) {
		trim=abs(r-.728-.03*sin(a2*steps*2.));
	} else if(band_kind==2) {
		trim=abs(r-.70-.07*pow(fract(a2*steps/PI),1.6));
	} else if(band_kind==3) {
		trim=abs(length(wedge(r,a2,steps*2.)-vec2(.735,0.))-.024);
	} else if(band_kind==4) {
		vec2 w=wedge(r,a2,steps*2.);
		trim=max(abs(w.x-.77+w.y*1.2),w.y-.05);
	} else {
		trim=abs(r-.70-.06*abs(fract(a2*steps/PI)-.5)*2.);
	}
	float orb=length(wedge(r,a2+PI/steps,steps)-vec2(.805,0.));
	float b2=abs(r-.685);
	float t2=min(min(abs(r-.65),trim),abs(orb-.028))+coarse;
	float m2=min(abs(length(wedge(r,a2,steps*6.)-vec2(.622,0.))-.005),abs(r-.668))+crude;
	float d2=orb-.009;
	// Inner figure: the skill's own form with a hairline shadowing it on both flanks, a ray along every axis
	// and a stud on every tip. Then the heart.
	float a3=a+clock*.18;
	float h=PI/n;
	vec2 s3=wedge(r,a3,n);
	vec2 art=figure(int(plan.y+.5),s3,wedge(r,a3+h,n),wedge_raw(r,a3,n),r,a3,n);
	float heart;
	float detail;
	float d3;
	if(heart_kind==1) {
		// An eye: lids, iris and a slit pupil.
		heart=min(abs(max(length(p-vec2(0.,.16))-.25,length(p+vec2(0.,.16))-.25)),abs(r-.062));
		detail=abs(r-.088);
		d3=abs(p.x)*4.+abs(p.y)-.05;
	} else if(heart_kind==2) {
		// A cut gem: two nested diamonds and the facets between them.
		float facet=abs(p.x)+abs(p.y);
		heart=min(abs(facet-.13),abs(facet-.068));
		detail=max(min(abs(p.x),abs(p.y)),max(facet-.13,.068-facet));
		d3=r-.018;
	} else {
		// A ring holding a small star of the circle's own count.
		heart=abs(r-.115);
		detail=seg(wedge(r,-a3*2.,n),vec2(.092,0.),vec2(cos(h),sin(h))*.04);
		d3=r-.02;
	}
	float b3=min(min(art.x,abs(r-.245)),heart);
	float t3=min(art.y,abs(r-.205))+coarse;
	float m3=min(min(abs(art.x-.03),length(vec2(s3.y,max(abs(r-.445)-.195,0.)))),detail)+crude;
	d3=min(d3,length(s3-vec2(.6,0.))-.013);
	float top=abs(atan(p.x,-p.y+.00001))/PI;
	float w1=etch*1.9-top;
	float w2=(etch-.18)*1.9-(1.-top);
	float w3=(etch-.34)*1.25-r;
	float e1=smoothstep(-.02,.03,w1);
	float e2=smoothstep(-.02,.03,w2);
	float e3=smoothstep(-.03,.05,w3);
	float i1=max(max(pen(b1,wb,aa),.8*pen(t1,wt,aa)),max(.55*pen(m1,wm,aa),fine*(1.-smoothstep(-aa,aa,d1))));
	float i2=max(max(pen(b2,wb,aa),.8*pen(t2,wt,aa)),max(.55*pen(m2,wm,aa),fine*(1.-smoothstep(-aa,aa,d2))));
	float i3=max(max(pen(b3,wb,aa),.8*pen(t3,wt,aa)),max(.55*pen(m3,wm,aa),1.-smoothstep(-aa,aa,d3)));
	float ink=max(i1*e1,max(i2*e2,i3*e3));
	float halo=max(exp2(-min(b1,t1)*30.)*e1,max(exp2(-min(b2,t2)*30.)*e2,exp2(-min(min(b3,t3),max(d3,0.))*30.)*e3));
	float writing=1.-step(.995,etch);
	float tip=writing*(i1*exp2(-abs(w1)*22.)+i2*exp2(-abs(w2)*22.)+i3*exp2(-abs(w3)*16.));
	return vec3(ink,halo,tip);
}

void fragment() {
	int m=int(fx.x+.5);
	float t=fx.y;
	float seed=fx.z;
	vec2 p=(UV-.5)*2.70;
	float r=length(p);
	if (r>1.34) { discard; }
	float aa=max(.003,min(.027,fwidth(r)*.7));
	float a=atan(p.y,p.x+.00001);

	// The circle itself. 30 = being written under the hero, 31 = let go, anything else = burning under a skill.
	int style=m>=30 ? int(fx.w+.5) : m;
	// Rowen's brush circle is written by the cast itself (the ink circle is the first act of 一筆), not before it
	float etch=m==30 ? clamp(t,0.,1.) : (m==18 ? smoothstep(0.,.33,t) : 1.);
	float presence=m==30 ? smoothstep(0.,.1,t) : (m==31 ? (1.-t)*(1.-t) : smoothstep(0.,.06,t)*(1.-smoothstep(.58,1.,t)));
	bool inked=style==17 || style==18;
	vec2 pc=p;
	if(inked) { pc+=(vec2(vnoise(p*3.5+seed*4.),vnoise(p*3.5+vec2(7.1,2.3)+seed*4.))-.5)*.045; }
	vec3 art=magic_circle(pc,length(pc),atan(pc.y,pc.x+.00001),style,etch,aa);
	float breath=.86+.14*sin(clock*6.3-r*7.);
	float orbit=pow(.5+.5*cos(a-clock*2.6),10.)+pow(.5+.5*cos(a+clock*1.9+2.),14.);
	float flicker=.93+.07*sin(clock*31.+seed*40.);
	vec3 lamp=mix(hue,vec3(1.),.42)*1.95;
	vec3 lit=mix(hue*1.4,lamp,clamp(art.x*(.62+.6*orbit)+art.z,0.,1.));
	float lines=clamp(max(art.x,art.y*.7*breath)+art.z,0.,1.)*flicker;
	float bed=(1.-smoothstep(.66,1.07,r))*.4*smoothstep(0.,.5,etch);
	vec3 soil=mix(vec3(.012,.008,.02),hue*.13,.5);
	float seal_weight=lines+bed*(1.-lines);
	vec3 seal_color=mix(soil,lit+vec3(1.6,1.5,1.3)*art.z,lines/max(.0001,seal_weight));
	seal_weight*=presence;
	if(inked) {
		// Rowen's circle is painted, not lit: the same figure in brushed ink that bleeds a little into the ground.
		// Under 一筆 (18) the ink leaves the ground as it rises into columns (SkillPlasma._ink_rise), so it drains
		// away in islands from the first rise on. Under the flick (17) only the splat is drawn: no circle at the target.
		float line=-log2(max(art.y,.0001))/30.;
		float wet=m==30 ? etch : clamp(t*2.4,0.,1.);
		float gone=m==30 ? 0. : (m==31 ? t : (m==18 ? smoothstep(.38,.7,t) : smoothstep(.55,1.,t)));
		float dens=line<.17 ? ink_fill(line-.018,p,wet*.35,seed)*ink_dry(p,gone,seed) : 0.;
		seal_color=mix(vec3(.022,.017,.038),vec3(.006,.004,.012),clamp(art.z,0.,1.));
		seal_weight=clamp(dens*.95+art.z*.4,0.,1.)*(m==30 ? smoothstep(0.,.1,t) : smoothstep(0.,.05,t))*(m==17 ? 0. : 1.);
	}

	// Marks laid over the circle. They grow from the centre and fade; none of them carries a rim of its own.
	vec3 mark_color=vec3(0.);
	float mark_weight=0.;
	if(m==0 || m==15 || m==1 || m==2 || m==3 || m==13 || m==14 || m==16) {
		float sweep=1.-pow(1.-smoothstep(0.,.49,t),2.45);
		float wave=.16+.84*sweep;
		float fade=1.-smoothstep(.46,1.,t);
		float light=0.;
		float glow=0.;
		float shade=0.;
		vec3 ink=hue;
		vec3 dark=mix(vec3(.009,.004,.022),hue*.115,.58);
		if(m==0 || m==15) {
			// Two rising blades. Their sharp ends run ahead of the trailing ink.
			float start=fx.w-.66+5.6*(1.-pow(1.-t,2.7));
			float f=fract((a-start)/PI+.08);
			float axis=.39+.54*f+.045*sin(PI*f);
			float blade=sin(PI*pow(f,1.7));
			float h=r-axis;
			light=pen(h,.078*blade,aa)*(.35+f)*smoothstep(.01,.14,f);
			light+=pen(h-.086*blade,.010,aa)*f;
			light+=pen(h+.155*blade,.013,aa)*blade;
			shade=.76*pen(h+.036,.135*blade,.025);
			float cut=sin(17.*a+14.*r-12.*t)+.44*sin(35.*a-18.*r+11.*t);
			glow+=.71*pen(h,.13,.19)*blade;
			light+=pen(h+.19*blade+.021*cut,.022,aa)*blade*smoothstep(-.82,.2,cut);
			shade+=pen(h+.10*blade,.076*blade,.095)*blade*.37;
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
			light=pen(fissure,size*.74,aa)*mask*(1.12-.93*t);
			shade=(.50+.42*pen(fissure,size+.05,aa))*mask;
			glow+=mask*(.09+.65*pen(fissure,size*1.0,.046))*(1.-t);
			if(m==2 || m==3) {
				glow+=.44*mask;
				ink=mix(hue,vec3(1.,.38,.014),smoothstep(.0,.78,r));
			} else if(m==1) {
				shade+=.34*mask;
				ink=mix(vec3(.32,.049,.01),hue,.32+.41*pen(fissure,.027,.044));
			}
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
		}
		float bound=(1.-smoothstep(.99,1.09,r));
		vec3 color=mix(dark,ink*1.16,clamp(.25*light+1.6*glow,0.,1.));
		color=mix(color,ink*1.85+vec3(.63,.69,.82),smoothstep(.23,1.05,light));
		mark_weight=clamp(max(shade,glow+light)*bound,0.,1.)*fade;
		mark_color=color;
	}
	if(m==17 || m==18) {
		// Ink on the ground (Rowen): dark wash that bleeds and never glows.
		vec3 inkc=vec3(.02,.016,.036);
		if(m==17) {
			// The splat where the blot landed: a body with a crown of flung arms, drops that trail back to it,
			// spreading wet for a moment and then drying away in islands.
			float grow=(1.-pow(1.-smoothstep(0.,.12,t),3.))*(.62+.5*smoothstep(.05,.6,t));
			float arms=pow(clamp(.5+.5*sin(a*7.+seed*9.)+(fbm(vec2(a*1.7,seed*5.))-.5)*1.2,0.,1.),3.);
			float edge=(.27+.11*(fbm(vec2(a*1.3+seed*7.,seed))-.5)+.3*arms)*grow;
			float sd=r-edge;
			for(int i=0;i<10;i++) {
				float fi=float(i);
				float ang=hash(fi+seed*7.)*TAU;
				vec2 dir=vec2(cos(ang),sin(ang));
				float dist=(.5+.42*hash(fi*3.1+seed))*grow;
				float rad=(.022+.04*hash(fi*5.7+seed))*(1.-.3*dist);
				sd=min(sd,length(p-dir*dist)-rad);
				sd=min(sd,seg(p,dir*dist*.72,dir*dist)-rad*.32);
			}
			float wet=smoothstep(0.,.35,t);
			mark_weight=ink_fill(sd,p,wet,seed)*ink_dry(p,smoothstep(.45,1.,t),seed);
			mark_color=inkc;
		} else {
			// 一筆: one brush stroke round the hero, as calligraphy. A pressed blot where the brush goes in, a wide wet
			// body, then it thins and dries: the bristles split into flying-white streaks and the tail ends in a fine
			// flick. Drops fly off the outside. The ring stays open.
			float draw=smoothstep(0.,.35,t);
			float head=(1.-pow(1.-draw,1.6))*.93;
			float along=fract((a-fx.w)/TAU);
			float on=step(along,head);
			float press=(.12*pow(1.-along,.7)+.012)*(1.+.25*(fbm(vec2(along*24.,seed*3.))-.5));
			float center=1.1+.02*sin(along*TAU*2.+seed*5.)-.03*along;
			float d=r-center;
			float across=d/max(.001,press);
			float dryness=smoothstep(.3,.95,along)+(1.-smoothstep(0.,.07,head-along))*.0;
			float streak=fbm(vec2(across*3.2,along*2.2+seed*9.));
			float split=smoothstep(.62-.3*dryness,.72-.3*dryness,streak)*dryness;
			float sd=abs(d)-press;
			sd=max(sd,mix(-1.,.03,split));
			sd=sd+(1.-on)*9.;
			vec2 entry=vec2(cos(fx.w),sin(fx.w))*1.1;
			sd=min(sd,length(p-entry)-.12);
			for(int i=0;i<7;i++) {
				float fi=float(i);
				float u=fract(hash(fi*7.3+seed)*.6+fi*.09);
				float ang=fx.w+u*TAU;
				vec2 c=vec2(cos(ang),sin(ang))*(1.24+.06*hash(fi*2.1+seed));
				float rad=.012+.02*hash(fi*4.4+seed);
				sd=min(sd,length(p-c)-rad+(1.-step(u,head))*9.);
			}
			float behind=head-along;
			float wet=1.-smoothstep(0.,.35,behind);
			// Layered like the dragon's fire: a pale wash creeping out under the stroke, the dense black body whose edge
			// keeps flowing, and dry bristle streaks combed along the stroke (more of them towards the tail).
			float gone=smoothstep(.38,.7,t);
			float dens=sd<.16 ? ink_fill(sd,p,wet,seed)*ink_dry(p,gone,seed) : 0.;
			vec2 comb=vec2(across*6.5+seed*3.,along*95.-clock*1.2);
			float bristle=sd<.02 ? fbm(comb) : .5;
			float streaks=mix(1.,.42+.58*smoothstep(.3,.6,bristle),.12+.75*dryness);
			float wash_sd=abs(d)-press*(1.5+.6*(vnoise(p*4.+seed+vec2(clock*.25,0.))-.5));
			float wash=wash_sd<.04 ? (1.-smoothstep(-.03,.04,wash_sd))*on*(.13+.09*vnoise(p*12.+seed*5.))*ink_dry(p,gone,seed) : 0.;
			float body=dens*streaks;
			mark_color=mix(vec3(.08,.075,.095),inkc,smoothstep(.12,.45,body));
			mark_weight=clamp(max(body,wash),0.,1.);
		}
	}
	float cover=mark_weight+seal_weight*(1.-mark_weight);
	ALBEDO=(mark_color*mark_weight+seal_color*seal_weight*(1.-mark_weight))/max(.0001,cover);
	ALPHA=min(.96,cover)*strength;
}
