shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Flight is the displacement since the tail sample and age. Aim holds heading and lifetime.
instance uniform vec4 flight;
instance uniform vec4 palette;
instance uniform vec4 aim;
// Combo form: x scales the drawing (the finisher is larger), y mirrors the cut to the other side.
instance uniform vec2 form = vec2(1., 1.);
varying vec2 pos;
varying float reveal;
varying flat vec2 trail;
varying flat float fade;

void vertex() {
	vec3 origin = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec2 step_uv = (VIEW_MATRIX * vec4(flight.xyz, 0.)).xy;
	vec2 forward = (VIEW_MATRIX * vec4(aim.xyz, 0.)).xy;
	vec2 axis = forward / max(.001, length(forward));
	vec2 side = vec2(-axis.y, axis.x) * form.y;
	reveal = smoothstep(0., .069, flight.w);
	fade = 1.-smoothstep(.75,1.,flight.w/max(aim.w,.001));
	float k = palette.w;
	float radius = ((k == 10. || k == 11.) ? .66 : 1.06) * form.x;
	// Keep the blade aligned with the swing while the ribbon runs back to the previous tip.
	trail = clamp(vec2(dot(axis,step_uv),dot(side,step_uv))/radius, vec2(.09,-.67), vec2(2.42,.67));
	float span = max(1.34,trail.x+.16);
	vec2 p = vec2(mix(-span,.59,UV.x), (1.-2.*UV.y)*1.075);
	pos = p;
	vec2 bill = (axis * p.x + side * p.y) * radius;
	POSITION = PROJECTION_MATRIX * vec4(origin - normalize(origin) * 1.08 + vec3(bill,0.),1.);
}

float band(float d, float width) {
	return 1. - smoothstep(width - .018, width + .018, abs(d));
}

float glint(vec2 p) {
	p = abs(p);
	float s = max(0., 1. - 33. * p.x * p.y - 1.95 * (p.x + p.y));
	return s * s;
}

vec2 spin(vec2 p, float angle) {
	vec2 n = vec2(cos(angle), sin(angle));
	return vec2(dot(n,p), dot(vec2(-n.y,n.x),p));
}

void fragment() {
	vec2 p = pos;
	float x = p.x;
	float y = abs(p.y);
	float r = length(p);
	float t = flight.w;
	int k = int(palette.w);
	vec3 hue = palette.rgb;
	float u = clamp(-x/trail.x,0.,1.);
	float back = 1.-u;
	float e = smoothstep(-trail.x,.0,x) * (1.-smoothstep(.04,.31,x));
	float wake = e * reveal;
	float wake_width = .085 + .12 * e;
	float glow = max(0., 1.-r*1.8);
	float spark = 0.;
	float dist = r - .182;
	float core = 1. - smoothstep(.085,.155,r);
	float lateral = p.y + trail.y*u*(1.48-.48*u);
	float tail = wake * max(0., 1. - abs(lateral)/wake_width);
	float curl = sin(27.*t - x*6.);
	float drift = lateral - curl * (.09-x*.08);
	float motes = wake * band(drift,.022);
	if (k == 1 || k == 2) {
		// A convex leading edge, with an inner return cut on the axe.
		float span = (k == 2 ? .90 : .96) * (.72 + .28*reveal);
		float blade = x - .21 + p.y*p.y*(k == 2 ? .71 : .99) + p.y*.14;
		float h = max(0., 1. - y/span);
		float thick = (k == 2 ? .29 : .18)*h;
		dist = max(y-span, abs(blade+thick)-thick);
		core = band(blade+.041,h*.048)*smoothstep(0.,.22,h);
		glow = max(0.,1.-abs(blade)*3.35)*smoothstep(0.,.33,h);
		tail = max(tail*.5, smoothstep(-1.27,-.28,x)*h*(1.-smoothstep(-.51,.0,blade))*.59);
		motes = reveal*band(blade+.44-.18*y,.018)*smoothstep(.13,.33,y)*smoothstep(0.,.23,h);
		if (k==2) {
			motes = max(motes, h*band(blade+.27,.026));
			motes = max(motes, band(y-.46,.018)*band(blade+.23,.10));
		}
		spark = glint(vec2(blade+.04,p.y+.14)*1.35);
		// Split the trailing edge into a bright cutting rim and a broken bevel.
		float bevel = band(blade+.12*h,.028*h)*smoothstep(.03,.39,h);
		float chip = smoothstep(-.52,.44,sin(29.*p.y-22.*t)+.54*sin(61.*p.y+38.*t));
		core = max(core,bevel*.72);
		motes = max(motes,band(blade+.23+.08*h,.036)*h*chip);
		spark = max(spark,glint(vec2(blade+.04,p.y-.46+.18*curl)*1.85));
	} else if (k == 3 || k == 5) {
		float shaft = k == 3 ? y : abs(y-.105+.14*x);
		float w = k==3 ? .158 : .072;
		dist = max(shaft-w+max(x*.46,-x*.225),x-.35);
		core = band(shaft,.033)*e;
		glow = max(0.,1.-shaft*3.6)*e;
		tail = wake*band(shaft,.043);
		motes = wake*band(shaft-.14-.10*x,.018);
		if(k==3) {
			float barb = band(y+.49*x-.141,.030)*smoothstep(-.32,-.11,x);
			core=max(core,barb);
			spark=barb;
		}
		spark = max(spark,glint(vec2(x-.21,shaft)*1.65));
	} else if (k == 4 || k == 10) {
		vec2 q = spin(p, t * 9.);
		float b = max(max(abs(q.x),abs(q.y)),(abs(q.x)+abs(q.y))*.72);
		dist = k==4 ? b-.273 : r-.216;
		core = k==4 ? max(band(b-.226,.017),glint(q)*1.65) : max(band(r-.168,.019),glint(q)*1.65);
		spark = band((k==4 ? b : r)-.337,.016)*(.62+.3*curl);
		motes = wake * band(y+.12*x, .025);
	} else if (k == 7) {
		vec2 q = spin(p,t*8.);
		dist = r-.227;
		core = band(r-.173,.035);
		spark = band(length(q*vec2(.60,1.9))-.23,.023);
		hue *= mix(.09,1.,smoothstep(.10,.17,r));
	} else if (k == 8) {
		vec2 q = spin(p,.26+.3*curl);
		dist = abs(q.y + .06 - .45*q.x*q.x)+1.5*q.x*q.x-.17;
		core = band(q.y-.08*q.x,.022)*band(q.x,.285);
		spark = band(p.y-.26*sin(4.8*x+t*12.),.024)*wake*.63;
	} else if (k == 9) {
		float flame = abs(drift*.69 + p.y*.31) - .16*e;
		dist = min(dist, max(max(flame,-min(.94,trail.x)-x),x-.06) + .16*(1.-reveal));
		core = max(core,band(p.y-.047*curl,.055)*wake);
		motes = wake*band(p.y+.25*curl,.042);
	} else if (k == 6 || k == 11 || k == 12) {
		vec2 q = k == 12 ? p : spin(p, t*5.);
		vec2 g = abs(q);
		dist = k==12 ? y+abs(x)*.52-.172 : min(g.x,g.y)*1.7+max(g.x,g.y)*.48-.185;
		core = k==12 ? band(p.y,.038)*band(x,.26) : glint(q)*2.;
		motes = wake * band(drift, .022);
		spark = k==12 ? wake*band(y+.28*x,.03) : glint(q.yx+vec2(.21,.44))*.88;
	} else {
		spark = glint(spin(p,t*4.));
		motes = max(motes, wake*band(p.y+curl*.12,.021));
	}
	// A pair of calligraphic strands thins down to the sampled path. The first
	// glint stays at the muzzle until the tail starts travelling with the shot.
	float wave = sin(8.*u+24.*t);
	float width = (k == 2 || k == 4 ? .32 : .215)*back;
	float filigree = abs(lateral + .055*wave*u);
	float fiber = band(filigree-width*(.83+.19*wave),.011+.022*back);
	float stipple = smoothstep(.14,.68,sin(u*31.+t*26.)+.39*sin(54.*u-29.*t));
	float flecks = band(abs(lateral-.095*wave)-width-.076,.026)*stipple;
	float ribbon = smoothstep(.0,.42,back)*reveal*(1.-smoothstep(-.19,.04,x));
	// Volley shots leave their trail to the plasma layer: only a faint thread stays behind the head.
	if (k == 10 || k == 11) {
		ribbon *= .28;
		tail *= .4;
		motes *= .5;
	}
	motes = max(motes,ribbon*max(fiber*.88,flecks));
	tail = max(tail,ribbon*(1.-smoothstep(.0,width+.09,filigree))*.80);
	float flare = glint((p+trail)*vec2(.86,1.1))*(1.-smoothstep(.01,.122,t));
	spark = max(spark,flare);
	// The finisher carries a second, thinner front and a bright shell ahead of the shape.
	float heavy = step(1.2,form.x);
	float shell = band(dist-.085-.03*sin(21.*t),.016)*reveal;
	float echo = ribbon*band(filigree-width*1.62,.02+.03*back)*smoothstep(.2,.7,sin(u*19.-t*31.)+.6);
	spark = max(spark,heavy*max(shell*.9,echo*.8));
	glow *= 1.+.45*heavy;
	float mask = 1.-smoothstep(-.024,.014,dist);
	float contour = 1.-smoothstep(.022,.056,dist);
	float white = max(core,max(spark,motes*.8));
	vec3 color = mix(hue * (1.24+.55*glow), vec3(.015,.012,.05), contour*(1.-mask)*.84);
	color = mix(color,vec3(1.,.995,.9),clamp(white+.14*mask+.24*tail,0.,1.));
	float alpha = max(max(contour*.93,max(tail*.76,motes)),max(glow*.64,spark));
	ALBEDO = color;
	ALPHA = min(alpha,1.) * (1.-smoothstep(.435,.54,x)) * fade;
}
