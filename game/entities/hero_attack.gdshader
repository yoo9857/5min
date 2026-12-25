shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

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
	// A blow from the hand passes in front of the foe it cuts; a shot stays at its own depth.
	float near = k > .5 && k < 5.5 ? 2.3 : 1.08;
	POSITION = PROJECTION_MATRIX * vec4(origin - normalize(origin) * near + vec3(bill,0.),1.);
}

float band(float d, float width) {
	return 1. - smoothstep(width - .018, width + .018, abs(d));
}

float seed1(float v) {
	return fract(sin(v*41.57)*1463.91);
}

float vapor(vec2 p) {
	vec2 f = fract(p);
	vec2 u = f*f*(3.-2.*f);
	float base = dot(floor(p),vec2(1.,57.));
	return mix(mix(seed1(base),seed1(base+1.),u.x),mix(seed1(base+57.),seed1(base+58.),u.x),u.y);
}

float gas(vec2 p) {
	return .62*vapor(p+40.)+.38*vapor(p*2.13+vec2(43.7,49.1));
}

// A bead of light. Not a star: nothing in the game shines in four even points.
float glint(vec2 p) {
	float s = max(0., 1. - 2.35 * length(p));
	return s * s;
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
	float night = 0.;
	float dist = r - .182;
	float core = 1. - smoothstep(.085,.155,r);
	float lateral = p.y + trail.y*u*(1.48-.48*u);
	float tail = wake * max(0., 1. - abs(lateral)/wake_width);
	float curl = sin(27.*t - x*6.);
	float drift = lateral - curl * (.09-x*.08);
	float motes = wake * band(drift,.022);
	if (k == 1 || k == 2) {
		// A convex leading edge, with an inner return cut on the axe.
		float span = (k == 2 ? .90 : .96) * (.3 + .7*reveal);
		float blade = x - .21 + p.y*p.y*(k == 2 ? .71 : .99) + p.y*.14;
		float h = max(0., 1. - y/span);
		float thick = (k == 2 ? .13 : .085)*h;
		dist = max(y-span, abs(blade+thick)-thick);
		core = band(blade+.041,h*.048)*smoothstep(0.,.22,h);
		glow = max(0.,1.-abs(blade+.03)*4.4)*smoothstep(0.,.33,h);
		glow *= glow*(.55+.9*gas(vec2(blade*9.,p.y*4.-t*9.)));
		tail = max(tail*.5, smoothstep(-1.27,-.28,x)*h*(1.-smoothstep(-.51,.0,blade))*.59);
		// Behind the cutting edge the light burns off as gas that streams back along the arc.
		float behind = -blade;
		float depth = (.12+(k == 2 ? .98 : .82)*h)*(.4+.6*reveal);
		float flow = gas(vec2(behind*4.6-t*13.,p.y*3.1+form.y*2.));
		float fine = gas(vec2(behind*11.-t*21.,p.y*7.4));
		float body = 1.-behind/max(.02,depth)+(flow-.5)*1.5+(fine-.5)*.6;
		float under = smoothstep(-.015,.03,behind)*smoothstep(.0,.16,h);
		tail = smoothstep(.08,.95,body)*under;
		motes = 0.;
		spark = smoothstep(.93,1.32,body)*under*smoothstep(.02,.1,behind)*.75;
		// The wave does not fade like a picture: the gas eats it from the horns inward.
		float spent = smoothstep(.35,1.,flight.w/max(aim.w,.001));
		float left = smoothstep(-.12,.16,h*.75+gas(vec2(p.y*5.,blade*7.+t*3.)+form.y)*.7-spent*1.45);
		dist = max(dist,.06*(1.-left));
		glow *= left;
		tail *= left;
		spark *= left;
		core = max(core,smoothstep(.72,1.2,body)*under*(1.-smoothstep(.0,.26,behind))*.8);
		core *= left;
	} else if (k == 3 || k == 5 || k == 12) {
		// A thrust: a lance of light, widest just behind the point and frayed towards the tail. The daggers fly as a pair.
		float shaft = k == 5 ? abs(y-.105+.14*x) : y;
		float s = clamp((.36-x)/(.36+trail.x),0.,1.);
		float w = (k == 3 ? .19 : (k == 5 ? .085 : .16))*smoothstep(0.,.2,s)*pow(1.-s,.8);
		float flow = gas(vec2(x*4.2+t*15.,p.y*8.));
		float body = 1.-shaft/max(.004,w)+(flow-.5)*1.7*smoothstep(.04,.5,s);
		float whole = smoothstep(.0,.03,s)*reveal;
		core = smoothstep(.3,.95,body)*(1.-smoothstep(.12,.8,s))*whole;
		tail = smoothstep(-.1,.65,body)*whole;
		glow = pow(max(0.,1.-shaft*2.9),2.)*e;
		dist = .06;
		motes = 0.;
	} else {
		// A ball of burning gas: it boils, and its skin peels off backwards. No outline, no emblem inside.
		float boil = gas(vec2(x*5.+t*15.,p.y*5.4+t*3.));
		float fine = gas(vec2(x*11.+t*27.,p.y*10.));
		float size = k == 4 ? .31 : (k == 10 || k == 11 ? .205 : .27);
		float peel = k == 9 ? .46 : (k == 8 ? .5 : .62);
		float body = 1.-length(vec2(x*(x < 0. ? peel : 1.12),p.y))/size+(boil-.5)*1.5+(fine-.5)*.7-max(0.,-x)*.5;
		core = smoothstep(.6,1.2,body)*reveal;
		tail = max(tail,smoothstep(-.05,.6,body)*reveal);
		glow = pow(max(0.,1.-r*(size < .25 ? 2.5 : 1.8)),2.)*1.1;
		dist = .06;
		motes = 0.;
		if (k == 7) {
			// The void burns only at its rim: the heart swallows the light.
			night = smoothstep(.5,.95,body)*reveal;
			core = smoothstep(.18,.42,body)*(1.-smoothstep(.45,.75,body))*reveal;
		}
	}
	// The path behind the shot, torn by the same gas. The first bead of light stays at the muzzle until the tail starts travelling.
	float wave = sin(8.*u+24.*t);
	float width = (k == 2 || k == 4 ? .32 : .215)*back;
	float filigree = abs(lateral + .055*wave*u);
	float mist = gas(vec2(u*7.-t*16.,lateral*8.));
	float flecks = smoothstep(.66,.86,gas(vec2(u*15.-t*23.,lateral*15.)))*(1.-smoothstep(width*.7,width+.16,filigree));
	// A blade carries its own gas (above); everything else drags a torn ribbon of it.
	bool cut = k == 1 || k == 2;
	float ribbon = cut ? 0. : smoothstep(.0,.42,back)*reveal*(1.-smoothstep(-.19,.04,x));
	// Volley shots leave their trail to the plasma layer: only a faint thread stays behind the head.
	if (k == 10 || k == 11) {
		ribbon *= .28;
		tail *= .4;
		motes *= .5;
	}
	motes = max(motes*(cut ? 1. : .4),ribbon*flecks);
	tail = max(tail*(cut ? 1. : .55),ribbon*smoothstep(.1,.85,1.-filigree/(width+.13)+(mist-.5)*1.3)*.85);
	float flare = glint((p+trail)*vec2(.86,1.1))*(1.-smoothstep(.01,.122,t))*(cut ? 0. : 1.);
	spark = max(spark,flare);
	// The finisher burns brighter. It is larger already (form.x).
	float heavy = step(1.2,form.x);
	glow *= 1.+.45*heavy;
	float mask = 1.-smoothstep(-.024,.014,dist);
	float contour = 1.-smoothstep(.022,.056,dist);
	float white = max(core,max(spark,motes*.8));
	vec3 color = mix(hue * (1.24+.55*glow), vec3(.015,.012,.05), contour*(1.-mask)*.84);
	color = mix(color,vec3(1.,.995,.9),clamp(white+.14*mask+.24*tail,0.,1.));
	color = mix(color,hue*.05,night);
	float alpha = max(max(max(contour*.93,night*.9),max(tail*.76,motes)),max(glow*.64,spark));
	ALBEDO = color;
	ALPHA = min(alpha,1.) * (1.-smoothstep(.435,.54,x)) * fade;
	ALBEDO = TO_SCREEN(ALBEDO);
}
