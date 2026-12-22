shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// UV is the local section, vertex Y is the slice height. Each column has a
// radial axis, a tangent and a distinct response to the same contact time.
varying vec2 p;
varying flat vec3 dye;
varying flat vec4 layer;
varying flat vec3 lighting;

void vertex() {
	vec4 data = INSTANCE_CUSTOM;
	int k = int(data.x+.5);
	float h = VERTEX.y;
	float u = data.z;
	float t = clamp((data.y-u*.078)/(1.-.078*u), 0.,1.);
	vec3 axis = MODEL_MATRIX[0].xyz;
	float radius = length(axis);
	axis /= max(.01,radius);
	vec3 tangent = vec3(-axis.z,0.,axis.x);
	float height = length(MODEL_MATRIX[1].xyz);
	float lift = 1.-pow(1.-smoothstep(0.,.32,t),2.);
	float drop = 1.-smoothstep(.43,.85,t);
	float life = smoothstep(.0,.056,t)*drop;
	float reach = radius*(.52+.27*u)*(.24+.76*lift);
	float y = .055;
	float drift = 0.;
	vec2 half_size = vec2(.01);
	float lean = 0.;
	float tip = 1.-h;
	if(k==6 || k==7) {
		// Asymmetrical spears of ice, fractured into facets below the point.
		float length_y = k==6 ? 2.02 : 1.56;
		y += h*length_y*height*lift*drop;
		reach += (.28+.44*u)*h*lift;
		half_size = vec2(.46,.31)*(.90+u*.21)*mix(.84,1.,data.w);
		half_size *= (.49+.51*lift)*(.96-.94*smoothstep(.16,1.12,h))*sqrt(drop);
		lean = .25+.75*u;
	} else if(k==1) {
		// Stones launch from a fissure and settle back in their own shadow.
		float launch = smoothstep(.04,.4,t);
		float chunk = .28+.25*u;
		reach += .51*h+.09*launch;
		drift = u*.2*h;
		y += (h*1.14*height+1.46*launch*(1.-launch)*u)*lift*drop;
		half_size = vec2(chunk,chunk*.91)*(.78+.2*step(.13,h)-.53*smoothstep(.43,1.,h))*drop;
		lean = .26+u*.31;
	} else if(k==14) {
		float stem = h*lift;
		y += (1.3+u*.5)*height*stem*drop;
		drift = sin(stem*4.5+u*3.)*.35;
		reach += stem*.51+.19*sin(stem*5.8);
		half_size = vec2(.154,.13)*drop*(.07+tip+.76*pow(abs(sin(10.*h)),10.));
		lean = stem*3.;
	} else if(k==2 || k==3 || k==13) {
		// A curling plume with an incandescent core and a torn outer edge.
		float duration = k==13 ? .44 : .68;
		float rise = smoothstep(0.,duration,t);
		life = life*(1.-rise);
		float fire = k==3 ? 1. : (k==13 ? .45 : .74);
		y += fire*(.25+1.95*height)*h*(.35+.65*lift)+rise*rise*(.3+u);
		reach = radius*(.12+(.45+.22*u)*lift)*(.63+.38*h);
		drift = (.16+.27*rise)*h*sin(7.*h-15.*t+u*6.);
		half_size = vec2(.55,.48)*fire*tip*(.65+.36*u+.23*sin(h*11.+t*7.+u*19.))*(1.-rise);
	} else if(k==0 || k==15 || k==16) {
		// A stack of tangent sections forms one tapered arc in world space.
		float a = (h-.58)*(k==16 ? -1.16 : 1.04);
		float span = k==16 ? (.81-.61*smoothstep(.14,.78,t)) : (.31+.55*lift);
		float sweep = radius*span*(.76+.26*h+.11*data.w);
		reach = cos(a)*sweep;
		drift = sin(a)*sweep;
		y += (.23+.86*h+.52*data.w)*height*(.42+.58*lift);
		half_size = vec2(.28,.15)*(.13+.87*sin(h*PI))*drop;
		lean = a;
		if(k==0 || k==15) { life *= 1.-smoothstep(.33,.73,t); }
	} else {
		// Rising lighting, curved leaves and orbiting stardust.
		bool volley = k==4 || k==5;
		float bend = h*(1.-h)*4.;
		float unfurl = smoothstep(0.,.46,t);
		y += h*(volley ? .85 : 2.5)*height*lift + t*t*1.65;
		reach = radius*(volley ? (.33+.68*unfurl) : (.34+.24*u+.14*bend));
		drift = (k==11 ? -1. : 1.)*(h-.4)*(.54+u*.61);
		half_size = vec2(.10, .18)*(.24+.76*bend)*drop;
		if(volley) { life *= 1.-smoothstep(.12,.44,t); }
		if(k==12) { half_size *= vec2(1.42,1.92); }
		lean = h*1.4;
	}
	p=UV;
	float cs=cos(lean);
	float sn=sin(lean);
	vec2 point=UV*half_size;
	vec2 offset=vec2(cs*point.x-sn*point.y,sn*point.x+cs*point.y);
	vec3 world=MODEL_MATRIX[3].xyz + axis*(reach+offset.x)+tangent*(drift+offset.y)+vec3(0.,y,0.);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world,1.);
	dye = COLOR.rgb;
	layer = vec4(data.x,h,life,u);
	lighting = vec3(dot(axis,vec3(.64,0.,-.74)),t,data.w);
}

void fragment() {
	int k = int(layer.x+.5);
	float h=layer.y;
	float life=layer.z;

	float d=max(abs(p.x)*.88+abs(p.y)*.40,abs(p.y));
	float face=step(.02,p.x+lighting.x*.38);

	vec3 col=dye;
	float opacity=1.;
	if(k==6 || k==7 || k==1 || k==14) {
		vec3 deep=vec3(.011,.048,.24);
		vec3 pale=vec3(.76,1.15,1.38);
		if(k==1) {
			deep=vec3(.043,.01,.009);
			pale=vec3(1.33,.52,.089);
		} else if(k==14){
			deep=vec3(.008,.062,.014);
			pale=vec3(.86,1.24,.18);
		}
		float ridge=1.-smoothstep(.011,.17,abs(p.x+lighting.x*.38));
		float edge=smoothstep(.76,.88,d);
		float q=clamp(.18+.51*h+.26*face,0.,1.);
		if(k==1) { q=.08+.14*face+.19*h+.59*smoothstep(.88,.95,h); }
		col=mix(deep,dye*1.1,q);
		col=mix(col,pale,clamp(q*h+ridge*.54+edge*.28+.23*lighting.z*h,0.,1.));
		if(k==1) {
			float chip=step(.65+.23*p.x+.16*p.y,h);
			col=mix(vec3(.115,.038,.022),vec3(.41,.182,.064),.61*face+.28*h);
			col=mix(col,vec3(.64,.37,.13),chip*.91);
			col+=vec3(.92,.28,.018)*(ridge*.14+smoothstep(.83,.98,h)*.27);
		}
		col=mix(col,deep,.84*smoothstep(.66,.91,d));
		opacity=smoothstep(.0,.75,life)*(1.-smoothstep(.79,.98,d));
	} else if(k==2 || k==3 || k==13) {
		col=mix(dye*1.1,vec3(1.28,.81,.085),1.-smoothstep(.12,.89,h+.32*d));
		if(k==13) {col=mix(dye,vec3(.95,1.38,1.8),1.-h);}
		opacity=life*(1.-smoothstep(.16,1.,length(p)))*.29;
	} else {
		float highlight=pow(max(0.,1.-abs(p.x)),3.);
		col=mix(dye*(.57+.96*h),vec3(1.52,1.67,1.7),(.34+.58*h)*highlight);
		if(k==16){col=mix(vec3(.035,.003,.14),col,.47+.53*h);}
		opacity=life*(1.-smoothstep(.02,1.,length(p)))*(.13+.34*h);
		if(k==0 || k==15 || k==16) {opacity*=1.47;}
	}
	ALBEDO=col;
	ALPHA=clamp(opacity,0.,.99);
}
