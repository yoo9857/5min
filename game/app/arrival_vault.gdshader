shader_type canvas_item;
render_mode unshaded;

uniform sampler2D glyphs : filter_linear_mipmap, repeat_disable;
uniform vec2 frame_size;
uniform vec2 center;
uniform float side;
uniform float age;
uniform float power = 1.0;
uniform float curtain = 1.0;
uniform int display_mode = 0;
uniform vec4 accent : source_color = vec4(0.53,0.86,1.0,1.0);

float noise_key(vec2 p) {
	vec3 x = fract(p.xyx * vec3(.1031,.1030,.0973));
	x += dot(x,x.yzx+33.33);
	return fract((x.x+x.y)*x.z);
}

float mist(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(noise_key(cell),noise_key(cell+vec2(1,0)),f.x),
		mix(noise_key(cell+vec2(0,1)),noise_key(cell+vec2(1)),f.x),f.y);
}

float galaxy(vec2 p, float span) {
	vec2 tile = floor(p*span);
	float seed = noise_key(tile);
	vec2 delta = fract(p*span) - vec2(fract(31.73*seed),fract(8.56*seed));
	float d = dot(delta,delta)*900.0;
	return smoothstep(.61,.97,seed)*(.54+.42*sin(seed*98.0+3.2*age))/(1.0+d);
}

vec2 rotate_by(vec2 p, float a) {
	float s = sin(a);
	float c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c))*p;
}

float star(vec2 p) {
	vec2 d = abs(p);
	float r = length(d);
	float core = .00022/(.00006+r*r);
	float glint = .0014 / (.001+min(d.x,d.y)) * (1.0-smoothstep(.0,.15,r));
	return core+glint;
}

// Intersect a camera ray with a plane rotated around its local x axis.
// Return its unprojected coordinates plus signed depth for the occultation.
vec3 on_plane(vec2 point, float bank, float pitch) {
	vec2 here = rotate_by(point,bank);
	float s = sin(pitch);
	float c = cos(pitch);
	float v = here.y/max(.12,c+here.y*s*.20);
	return vec3(here.x*(1.-.20*v*s),v,v*s);
}

vec3 firmament(vec2 p, float r, float flight) {
	vec2 n = rotate_by(p,.16)*2.36 + vec2(.031,-.082)*age;
	float base = mist(n);
	n += vec2(.36,-.66)*base;
	float haze = mist(n*2.31);
	float dust = base*.5+haze*.25+mist(n*5.58+haze)*.17+mist(n*15.5)*.08;
	float hue = smoothstep(-.79,.94,dot(p,vec2(.46,-.61))+.32*dust);
	vec3 ice = vec3(.03,.47,1.);
	vec3 lilac = vec3(.65,.21,1.);
	vec3 gas = mix(ice,lilac,hue);
	vec3 col = vec3(.012,.018,.081)+gas*(.065+.25*dust*dust);
	float band = abs(p.x*.92+p.y*.51-.38*sin(p.y*1.91+base*2.) + (.55-dust)*1.3);
	float cloud = .052/(.068+band)*smoothstep(.22,.83,dust);
	float curl = abs(r-.987+.43*(dust-.50));
	col += gas*(cloud+.072/(curl+.068)*dust*dust);
	col += vec3(.45,.39,.92)*cloud*haze*.76;
	col *= mix(.34,1.,smoothstep(.45,1.,r));
	vec2 distant = p*vec2(1.,1.01)+vec2(.002,-.007)*age;
	float flecks = galaxy(distant,30.) + .64*galaxy(distant+vec2(.21,.03),69.);
	col += vec3(.78,.87,1.)*flecks*smoothstep(.47,1.,r)*(1.2+cloud*2.);
	vec2 close = p*(1.-flight*.38) + vec2(-.008,.031)*age;
	vec2 sector = floor(close*7.);
	float k = noise_key(sector);
	vec2 point = (fract(close*7.) - vec2(.23+.54*k,.26+.5*fract(k*83.)))*.27;
	col += star(point)*(1.-smoothstep(.023,.062,length(point)))*smoothstep(.77,1.,k)*(.45+.28*cos(age*4.3+k*86.))*smoothstep(.86,1.33,r)*vec3(.61,.80,1.);
	return col;
}

// A pair of inclined brass meridians, each with a travelling star.
// The rear semicircle is hidden by the dial. A raised rim catches the light.
vec3 meridian(vec2 p, float r, float bank, float pitch, float radius, float phase, vec3 gold) {
	vec3 local = on_plane(p,bank,pitch);
	float wide = length(local.xy);
	float d = wide-radius;
	float back = smoothstep(-.17,.19,local.z);
	float visible = mix(.07+.30*back,.93,smoothstep(.92,1.1,r));
	float shine = .0016/(.0019+abs(d));
	vec2 polar = rotate_by(local.xy,-phase);
	float t = atan(polar.y,polar.x+.00001);
	float second = .00052/(.0013+abs(d+.032));
	float ticks = smoothstep(.91,.998,cos(60.*t))*(1.-smoothstep(.014,.021,abs(d+.015)));
	float beam = 1./(1.+t*t*31.);
	float rim = smoothstep(.72,.98,cos(t*5.))*(1.-smoothstep(.002,.009,abs(d)));
	float flare = star((polar-vec2(radius,0.))*.69);
	float tail = smoothstep(-1.,0.,t)*(1.-smoothstep(.0,.05,t));
	vec3 res = gold*((shine+.67*second)*(.41+beam*1.26) + .36*ticks+.35*rim);
	res += gold*(flare+tail*.002/(.003+abs(d)))*1.5;
	res += vec3(1.,.92,.75)*flare*.58;
	return res*visible*(.55+.5*back);
}

// Spark trails follow independent ellipses near the two outer threads.
// Fade the tail before it wraps past the next star.
float shower(float a, float r, float drift, float nodes, float band) {
	float phase = (a + drift)*nodes/6.2831853;
	float t = fract(phase+.5)-.5;
	float wave = sin(3.*a+drift*.5);
	float offset = (r-band-.052*wave-.013*cos(7.*a-drift))*168.;
	float head = 1.35/(1.+offset*offset+4100.*t*t);
	float tail = smoothstep(-.024,0.,t)*(1.-smoothstep(0.,.45,t));
	return head + tail*.36/(1.+offset*offset);
}

void fragment() {
	vec2 screen = (UV*frame_size-center)*2.0/side;
	vec2 p = screen;
	float distance_to_eye = length(screen);
	float flight = 1.-curtain;
	float charge = 0.;
	float rise = 0.;
	if (display_mode==0) {
		charge = pow(max(0.,cos(1.80*(age-1.17))),8.);
		rise = .54*sin(age*2.15);
		vec3 plane = on_plane(screen,-.4+.36*sin(age*1.29),.26*rise);
		p = rotate_by(plane.xy,.4-.36*sin(age*1.29));
		p /= 1. - .052*charge + 2.38*flight*flight;
	}
	float r = length(p);
	float a = atan(p.y,p.x+0.000001);
	float spin = age + .135*(1.0-exp(-3.5*age)) + .35*flight + .10*charge;
	float turn = r>.824 ? -.82*spin : r>.566 ? .54*spin : r>.496 ? -1.08*spin :
		r>.28 ? .94*spin : -.35*spin;
	vec2 uv = rotate_by(p,turn)*.5+.5;
	float pixels = max(0.0,log2(1152.0/side));
	float core = 0.0;
	float aura = 0.0;
	if (r<1.09) {
		float bleed = 1.0-smoothstep(.94,1.08,r);
		// Short exposure along the tangent keeps the smallest writing legible in motion.
		vec2 shutter = vec2(-uv.y+.5,uv.x-.5)*.0014;
		core = .5*(textureLod(glyphs,uv-shutter,pixels).a + textureLod(glyphs,uv+shutter,pixels).a);
		aura = (textureLod(glyphs,uv,pixels+1.55).a*.59 +
			textureLod(glyphs,uv,pixels+3.1).a*.69 + textureLod(glyphs,uv,pixels+4.7).a*.66) * bleed;
	}
	float sweep = pow(.5+.5*cos(a*3.0+age*4.9-r*3.5),9.0);
	float filament = .0011/(.0017+abs(r-.945-.013*sin(8.0*a+age*2.1)-.009*sin(a*15.0-age*4.2)));
	filament *= .5+.5*sin(5.0*a-age*4.0);
	float ring = .0022/(.0038+abs(r-.927));
	float halo = (.53+.51*sweep)*ring + filament*.62;
	vec2 comet = rotate_by(p,-age*1.08-1.74);
	float s = star(p*.72)*(.8+.17*sin(5.6*age)) + star(comet-vec2(.924,0)) + star(comet+vec2(.924,0))*.65;
	vec2 pin = abs(rotate_by(p,.54*spin));
	s += .47 * star(vec2(min(pin.x,pin.y),max(pin.x,pin.y)-.805));
	float luminous = core*1.16;
	vec3 light = mix(vec3(.17,.61,1),vec3(.61,.37,1),.5+.49*sin(a+.45*age-r*3.));
	vec3 bg = vec3(0);
	float alpha = 1.0;
	if(display_mode==0) {
		bg = firmament(screen,distance_to_eye,flight);
		vec2 orbit = screen/(1.+flight*.76);
		if (distance_to_eye>.42) {
			float drift = sin(age*.67);
			bg += meridian(orbit,r,1.13+.23*drift,1.02+.045*rise,1.385,age*1.46-.91,vec3(1.,.63,.25));
			bg += meridian(orbit,r,2.02+.21*drift,-.935+.067*rise,1.264,-age*1.79+2.84,vec3(.47,.84,1.));
		}
		if(r>.78 && r<1.18) {
			float sparks = shower(a,r,-age*.81,5.,.981) + .75*shower(-a,r,-age*.48,7.,.959);
			float falloff = smoothstep(.78,.88,r)*(1.-smoothstep(1.06,1.18,r));
			bg += vec3(.55,.8,1.)*sparks*falloff;
		}
		bg += vec3(.06,.09,.28)*pow(1.0-smoothstep(0.0,.58,r),2.0);
		vec2 key = abs(rotate_by(p,.54*spin));
		vec2 anchor = vec2(min(key.x,key.y),max(key.x,key.y)-.692);
		float seal = dot(anchor,anchor);
		bg += charge*vec3(1.,.52,.13)*.008/(.006+seal);
		float diamond = abs(p.x)+abs(p.y);
		s += (1.-smoothstep(.014,.044,diamond))*(1.05+charge*.4);
		s += charge*(star(anchor)*1.21 + star(p*.48)*1.16);
		float shaft = .0026/(.0024+abs(p.y)) * (1.-smoothstep(.03,.90,abs(p.x)));
		bg += vec3(.64,.78,1.)*shaft*charge*1.47;
		float open = flight*max(2.45,length(frame_size)/side+.28);
		float boundary = distance_to_eye+.016*sin(8.0*a-age*4.)-.019*sin(4.0*a+age*3.);
		alpha = 1.;
		if (open>.001) {
			float edge = boundary - open;
			float ignition = smoothstep(.0,.15,open);
			float wave = .021/(.018+abs(edge));
			float ray = pow(mist(vec2(sin(a),cos(a))*34.+age*.08),4.);
			vec3 glow_edge = mix(vec3(.42,.86,1.),vec3(.90,.52,1.),.5+.5*cos(a*3.+age*2.));
			bg += glow_edge*(wave*1.26+ray*.047/(.09+abs(edge)))*ignition;
			bg += vec3(1.,.87,.6)*ignition*.005/(.006+abs(edge-.056));
			float cover = smoothstep(-.185,.06,edge);
			float luminous_edge = smoothstep(-.15,-.013,edge);
			alpha = mix(1.,max(cover,luminous_edge),ignition)*smoothstep(.0,.16,curtain);
		}
	} else {
		light = accent.rgb;
		s *= .55;
	}
	float bloom = (aura*(.76+.64*sweep)+halo)*power;
	vec3 glow = light*bloom + mix(light,vec3(.89,.99,1),.75)*(luminous+s)*power;
	if(display_mode!=0) {
		alpha = clamp(max(max(glow.r,glow.g),glow.b),.0,1.)*(1.0-smoothstep(1.0,1.12,r));
		glow /= max(.001,alpha);
	}
	COLOR = vec4(bg + glow,alpha*COLOR.a);
}
