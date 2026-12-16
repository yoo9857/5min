shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// XYZ is the displacement to the leading edge over the last 85 ms. W is age.
instance uniform vec4 flight;
instance uniform vec4 palette;
varying vec2 pos;
varying float reveal;

void vertex() {
	vec3 origin = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec2 step_uv = (VIEW_MATRIX * vec4(flight.xyz, 0.)).xy;
	float dist = length(step_uv);
	vec2 axis = dist < 0.0001 ? vec2(1., 0.) : step_uv / dist;
	reveal = smoothstep(0., .085, flight.w);
	vec2 p = (UV * 2. - 1.) * vec2(1., -1.) - vec2(.46, 0.);
	float k = palette.w;
	float radius = (k == 10. || k == 11.) ? .54 : .82;
	float length_scale = mix(.63, 1.06, smoothstep(.08, 1.25, dist));
	vec2 local = p * vec2(p.x < 0. ? length_scale : 1., 1.) * radius;
	pos = p;
	vec2 bill = axis * local.x + vec2(-axis.y, axis.x) * local.y;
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
	float e = smoothstep(-1.42, -.28, x) * (1.-smoothstep(.04,.31,x));
	float wake = e * reveal;
	float wake_width = .085 + .12 * e;
	float glow = max(0., 1.-r*1.8);
	float spark = 0.;
	float dist = r - .182;
	float core = 1. - smoothstep(.085,.155,r);
	float tail = wake * max(0., 1. - y/wake_width);
	float curl = sin(27.*t - x*6.);
	float drift = p.y - curl * (.09-x*.08);
	float motes = wake * band(drift,.022);
	if (k == 1 || k == 2) {
		// A convex leading edge, with an inner return cut on the axe.
		float span = (k == 2 ? .73 : .84) * (.62 + .38*reveal);
		float blade = x - .18 + p.y*p.y*(k == 2 ? .72 : 1.18) + p.y*.11;
		float h = max(0., 1. - y/span);
		float thick = (k == 2 ? .28 : .15)*h;
		dist = max(y-span, abs(blade+thick)-thick);
		core = band(blade+.041,h*.048)*smoothstep(0.,.22,h);
		glow = max(0.,1.-abs(blade)*3.35)*smoothstep(0.,.33,h);
		tail = max(tail*.5, smoothstep(-1.15,-.35,x)*h*(1.-smoothstep(-.56,.0,blade))*.54);
		motes = reveal*band(blade+.44-.18*y,.018)*smoothstep(.13,.33,y)*smoothstep(0.,.23,h);
		if (k==2) {
			motes = max(motes, h*band(blade+.27,.026));
			motes = max(motes, band(y-.46,.018)*band(blade+.23,.10));
		}
		spark = glint(vec2(blade+.04,p.y+.14)*1.35);
	} else if (k == 3 || k == 5) {
		float shaft = k == 3 ? y : abs(y-.105+.17*x);
		float w = k==3 ? .158 : .072;
		dist = max(shaft-w+max(x*.46,-x*.225),x-.35);
		core = band(shaft,.033)*e;
		glow = max(0.,1.-shaft*3.6)*e;
		tail = wake*band(shaft,.043);
		motes = wake*band(shaft-.14-.10*x,.018);
		spark = glint(vec2(x-.21,shaft)*1.65);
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
		dist = min(dist, max(flame,-.94-x));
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
	float mask = 1.-smoothstep(-.024,.014,dist);
	float contour = 1.-smoothstep(.022,.056,dist);
	float white = max(core,max(spark,motes*.8));
	vec3 color = mix(hue * (1.24+.55*glow), vec3(.015,.012,.05), contour*(1.-mask)*.84);
	color = mix(color,vec3(1.,.995,.9),clamp(white+.14*mask+.24*tail,0.,1.));
	float alpha = max(max(contour*.93,max(tail*.76,motes)),max(glow*.64,spark));
	ALBEDO = color;
	ALPHA = min(alpha,1.) * (1.-smoothstep(.435,.54,x));
}
