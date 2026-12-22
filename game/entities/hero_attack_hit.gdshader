shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

varying flat vec2 phase;
varying flat float boost;

void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec2 heading = (VIEW_MATRIX * vec4(INSTANCE_CUSTOM.x, 0., INSTANCE_CUSTOM.y, 0.)).xy;
	heading /= max(.001, length(heading));
	phase = INSTANCE_CUSTOM.zw;
	int shape = int(phase.y);
	float size = shape == 2 || shape == 4 ? 1.56 : 1.4;
	if (shape == 10 || shape == 11) {
		size = .92;
	}
	// Instance alpha holds half the size multiplier (a finisher lands larger).
	boost = COLOR.a*2.;
	size *= boost;
	vec2 out_pos = heading*VERTEX.x + vec2(-heading.y,heading.x)*VERTEX.y;
	POSITION = PROJECTION_MATRIX * vec4(center - normalize(center)*1.17 + vec3(out_pos * (phase.x < 1. ? size*2. : 0.),0.),1.);
}

float stroke(float d, float w) {
	return 1.-smoothstep(max(.0,w-.017),w+.017,abs(d));
}

float slash(vec2 p, float tilt, float w, float reach) {
	float edge = max(.0, 1.-abs(p.y)/reach);
	return stroke(p.x - p.y*tilt, w*edge)*smoothstep(.0,.14,edge);
}

void fragment() {
	vec2 p = (UV*2.-1.) * vec2(1.,-1.);
	float t = phase.x;
	int shape = int(phase.y);
	float seed = fract(phase.y);
	float turn = seed * 6.28318;
	float travel = t*(2.-t);
	float contact = 1.-smoothstep(.04,.43,t);
	float dissipate = 1.-smoothstep(.46,.98,t);
	float r = length(p);
	float a = atan(p.y,p.x+.00001);
	vec3 ink = COLOR.rgb;
	// Bright contact compresses at the front, leaving a streak back along the line of fire.
	vec2 q = abs(vec2(p.x+.32*p.y,p.y));
	float burst = max(0.,1.-48.*q.x*q.y-1.17*q.x-1.73*q.y);
	float flare = max(burst,1.-smoothstep(.0,.265,r))*contact;
	float sweep = stroke(p.y,.071*(1.-t)*(1.-abs(p.x))) * smoothstep(-.99,-.28,p.x)
			* (1.-smoothstep(.12,.52,p.x)) * contact;
	float halo = (1.-smoothstep(.0,.63,r))*contact;
	float lead = .165+.68*travel;
	float envelope = 1.-smoothstep(.14,.74,t);
	float mark = 0.;
	float edge = 0.;
	float rays = 6.;
	float spin = .0;

	if (shape == 1 || shape == 2 || shape == 5) {
		// Continue the arc across the surface instead of stamping a circular flash.
		bool heavy = shape == 2;
		float reach = .53+.39*travel;
		float tilt = heavy ? .64 : -.50;
		vec2 cut = vec2(p.x + .2*p.y*p.y - .19*travel,p.y);
		mark = slash(cut,tilt,heavy ? .115 : .068,reach);
		edge = slash(cut+vec2(.106,.02),tilt,.025,reach*.78);
		if (shape == 5) {
			mark = max(mark,slash(p,.76,.048,reach*.94)*smoothstep(.0,.23,t));
		}
		rays = heavy ? 8. : 5.;
	} else if (shape == 3) {
		// A piercing point pulls the burst forward.
		mark = slash(p.yx,0.,.096,.92) + .56*slash(vec2(abs(p.y)-.13+.14*p.x,p.x),.0,.026,.73);
		edge = stroke(length(p*vec2(2.1,1.))-.72*lead,.034);
		rays = 5.;
	} else if (shape == 4 || shape == 12) {
		// Squared facets carry the hammer head through to a split shock front.
		vec2 g = abs(p);
		float oct = max(max(g.x,g.y),(g.x+g.y)*.707);
		float d = shape == 4 ? oct : max(g.x,g.y*.866+.5*g.x);
		mark = stroke(d-.81*lead,.06*(1.-t));
		edge = stroke(d-.56*lead,.017);
		rays = shape == 4 ? 8. : 6.;
	} else if (shape == 6 || shape == 11) {
		float petals = max(.0,1.-abs(sin(a*2.+.22))*(1.16+2.4*r));
		mark = petals*(1.-smoothstep(.13,.54+.31*travel,r));
		edge = stroke(r-.64*lead,.023)*petals;
		rays = 4.;
	} else if (shape == 7) {
		lead = .84-.62*travel;
		spin = -2.7*travel;
		mark = stroke(r-.78*lead,.03);
		edge = stroke(r-.55*lead,.052)*smoothstep(-.6,.3,sin(3.*a+spin));
	} else if (shape == 8 || shape == 9) {
		float lobes = sin(5.*a+turn+2.4*travel);
		mark = stroke(r-(.57+.12*lobes)*lead,.066);
		edge = stroke(r-(.76+.18*lobes)*lead,.027);
		spin = shape == 8 ? travel : .21;
		rays = shape == 8 ? 5. : 9.;
	} else {
		mark = stroke(r-.82*lead,.046*(1.-t));
		edge = stroke(r-.99*lead,.017)*smoothstep(-.7,.21,sin(3.*a+turn));
		spin = .66*travel;
	}

	// Slivers keep their direction throughout the impact. Each has a different reach and falls away.
	vec2 drift = p - vec2(.14*travel,.0);
	float angle = atan(drift.y,drift.x+.00001);
	float sector = (angle+turn+spin)*rays*.159155;
	float width = abs(fract(sector+.5)-.5);
	float len = lead*(.81+.17*cos(3.*angle+turn));
	float dr = abs(length(drift)-len);
	float cut = dr/(.019+.18*(1.-t)) + width * (5.+5.*t);
	float shards = 1.-smoothstep(.52,1.18,cut);
	// A finisher throws a second shock front past the first and holds its flash a little longer.
	float heavy = step(1.2,boost);
	float front = .5*stroke(r-.30-.62*travel,.034*(1.-t)+.004)*(1.-smoothstep(.5,.95,t))*smoothstep(-.3,.6,p.x/max(r,.001));
	// Closed outlines that widen from the contact (rings, facets) stay faint: the burst itself is drawn by the plasma layer.
	if (shape == 0 || shape == 4 || shape == 6 || shape >= 7) {
		mark *= .45;
		edge *= .45;
	}
	float beams = pow(.5+.5*cos(4.*a+turn),18.)*(1.-smoothstep(.08,.9-.25*t,r))*contact;
	edge = max(edge,heavy*front);
	flare = max(flare,heavy*beams*.9);
	float accent = max(mark,.79*edge)*envelope;
	float core = max(max(1.4*flare,sweep),.94*accent);
	float shine = max(core,shards*.72);
	vec3 tint = mix(ink*1.52,vec3(1.,.995,.88),clamp(shine*shine+.27*flare,0.,1.));
	float opacity = max(max(halo*.79,core),max(accent,shards));
	ALBEDO = tint;
	ALPHA = min(1.,opacity*1.23)*dissipate*(1.-smoothstep(.91,.999,r));
}
