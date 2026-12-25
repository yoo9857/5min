shader_type canvas_item;
render_mode blend_add, unshaded;

uniform int kind;
uniform float clock;
uniform vec2 screen;
uniform vec4 picture;
uniform vec2 focus;
uniform vec2 badge;
uniform vec4 hue : source_color;
uniform bool wide;
varying vec4 radiance;
varying vec3 form;
const vec3 AMBER = vec3(1.,.56,.18);
const vec3 ICE = vec3(.17,.72,1.);

float seed(float id) {
	return fract(52.982*fract(.06711056*id+.00583715*id*id));
}

vec2 at(vec2 uv) {
	return picture.xy+picture.zw*uv;
}

vec2 spot(vec2 tall, vec2 broad) {
	return at(wide ? broad : tall);
}

// The filaments share two tangents at the sword tip and settle in the dial.
vec2 ribbon(float t,float index) {
	vec2 hilt = spot(vec2(.557,.516),vec2(.672,.838));
	vec2 tip = spot(vec2(.916,.68),vec2(.824,.985));
	vec2 start = mix(screen*.5,hilt,smoothstep(.0,.16,t));
	vec2 f = normalize(tip-hilt);
	vec2 n = vec2(-f.y,f.x);
	float run = clamp((t-.10)/.49,0.,1.);
	vec2 strand = n * ((index-1.)*13.+9.*sin(11.*run+index*2.)) * sin(3.14159*run);
	vec2 p = mix(start,tip,run)+strand;
	float u = clamp((t-.59)/.56,0.,1.);
	vec2 a = mix(tip,tip+f*117.,u);
	vec2 b = mix(tip+f*117.,badge+vec2(150.,129.),u);
	vec2 c = mix(badge+vec2(150.,129.),badge,u);
	vec2 bow = mix(mix(a,b,u),mix(b,c,u),u);
	bow += vec2(sin(u*6.2),cos(u*6.2))*(index-1.)*21.*sin(3.14159*u);
	return mix(p,bow,step(.59,t));
}

void vertex(){
	float id = VERTEX.x;
	vec2 corner = UV*2.-1.;
	vec2 pos = vec2(0.);
	vec2 radius = vec2(0.);
	vec3 light = hue.rgb;
	float alpha = 0.;
	float blade = 0.;
	float halo = 0.;
	float angle = 0.;
	float launch = kind==0 ? clock : clock+1.43;
	if(id<144.) {
		if(kind==0 && clock<1.6) {
			float lane = floor(id/48.);
			float v = (mod(id,48.)+UV.x)/48.;
			float t = clock-.36*(1.-v)-abs(lane-1.)*.016;
			vec2 point = ribbon(t,lane);
			vec2 tangent = normalize(ribbon(t+.002,lane)-ribbon(t-.002,lane)+vec2(.0001));
			vec2 side = vec2(-tangent.y,tangent.x);
			float fade = smoothstep(.0,.12,t)*(1.-smoothstep(1.08,1.19,t));
			pos = point+side*corner.y*(9.+7.*v);
			light = lane<.5 ? ICE : (lane>1.5 ? AMBER : vec3(1.,.94,.77));
			alpha = (.09+.88*v*v)*fade*(1.-smoothstep(1.15,1.49,clock));
			blade = 1.;
		}
	} else {
		float k = id-144.;
		float a = seed(k+7.);
		float b = seed(k+32.32);
		float c = seed(k+13.57);
		bool party = kind<2;
		if(k<4. && party) {
			float t = clamp(launch,0.,1.15);
			float beam = smoothstep(.015,.13,launch)*(1.-smoothstep(1.12,1.44,launch));
			if (kind==1) beam = 0.;
			pos = ribbon(t,1.);
			light = mix(ICE,AMBER,smoothstep(.54,.96,t));
			alpha = beam*.76;
			radius = vec2(92.);
			halo = 1.;
			if(k>0.5) {
				angle = (k-1.)*1.047+.32*clock;
				light = vec3(1.,.95,.83);
				radius = vec2(78.,3.8);
				halo = 0.;
			}
		} else if(k<12. && party) {
			float t = clock*3.1;
			float pulse = .61+.35*sin(t+k*1.37);
			float size = 60.;
			light = AMBER;
			if(k<4.5) { pos = spot(vec2(.086,.455),vec2(.353,.62)); light = ICE; }
			else if(k<5.5) { pos = spot(vec2(.694,.115),vec2(.797,.245)); light = ICE; }
			else if(k<6.5) { pos = spot(vec2(.18,.124),vec2(.503,.275)); size = 83.; }
			else if(k<7.5) { pos = spot(vec2(.972,.238),vec2(.955,.415)); }
			else if(k<8.5) { pos = spot(vec2(.517,.409),vec2(.7,.683)); size = 36.; }
			else if(k<9.5) { pos = spot(vec2(.50,.024),vec2(.728,.06)); size = 78.; }
			else if(k<10.5) { pos = spot(vec2(.92,.69),vec2(.44,.93)); size = 57.; light = ICE; }
			else { pos = badge; size = 124.; pulse = .11+.45*exp(-abs(launch-1.18)*9.); }
			alpha = pulse*smoothstep(.25,.65,clock);
			halo = 1.;
			radius = vec2(size);
		} else if (k<106. && kind==0 && clock<1.65) {
			float t = clock-.065-b*.175;
			float u = clamp(t/(.42+a*.38),0.,1.);
			angle = a*6.283185+.54*u;
			vec2 axis = vec2(cos(angle),sin(angle));
			float depth = 1./max(.18,1.-.80*u);
			pos = screen*.5+axis*screen.x*(.028+u*(.16+c*.29))*depth;
			radius = vec2((5.+17.*b)*depth, .9+1.48*c);
			light = mix(ICE,vec3(1.,.86,.49),step(.52,b));
			alpha = sin(3.14159*u)*.87;
		} else if (k<144. && kind==0 && clock<1.68) {
			float t = 1.1*a+.05;
			float q = clamp((clock-t)/.46,0.,1.);
			pos = ribbon(t,1.)+vec2((b-.5)*172.,-140.*c)*q;
			radius = vec2(3.+4.*c);
			light = mix(ICE,AMBER,t);
			alpha = sin(3.14159*q)*.87;
			angle = clock*3.+k;
		} else {
			float cycle = fract(a+clock*(.16+b*.26));
			float u = c*6.283185+cycle*1.81;
			vec2 axis = vec2(cos(u),sin(u));
			if (kind==4) {
				pos = focus+vec2((c-.5)*screen.x*1.13+24.*sin(u),screen.y*(.24-.60*cycle));
				radius = vec2(1.+b*2.,3.+b*8.);
				light = mix(vec3(1.,.12,.01),vec3(1.,.82,.23),a);
				angle = sin(u)*.45;
			} else if (!party && k<69. && focus.x>0.) {
				float z = (.6+sin(u)*.28);
				pos = focus+axis*(.32+.76*cycle)*screen.x*.21;
				radius = vec2(4.,8.)*z;
				angle = u+cycle*1.2;
				light = mix(hue.rgb,vec3(1.),b*.72);
			} else {
				float drift = kind==2 ? cycle : 1.-cycle;
				pos = vec2(screen.x*c+sin(u)*32.,screen.y*.73*drift);
				radius = vec2(1.8+3.6*b);
				angle = u;
				light = party ? mix(AMBER,vec3(.8,1.,1.),b) : mix(hue.rgb,vec3(1.),b);
			}
			float center = smoothstep(.16,.38,abs(pos.x/screen.x-.5));
			alpha = (.20+.78*center)*sin(cycle*3.14159)*(.72+.27*cos(clock*7.+id));
			if(party) alpha *= smoothstep(.35,.82,clock);
			alpha *= 1.-smoothstep(.62,.735,pos.y/screen.y);
		}
		float sn = sin(angle);
		float cs = cos(angle);
		pos += mat2(vec2(cs,sn),vec2(-sn,cs))*(radius*corner);
	}
	radiance = vec4(light,alpha);
	form = vec3(blade,halo,1.);
	VERTEX = pos;
}

void fragment(){
	vec2 q = abs(UV*2.-1.);
	float r2 = dot(q,q);
	float weight = 1.-smoothstep(.4,1.,r2);
	float star = .075/(.06+r2)+.13/(.13+min(q.x,q.y)*2.6);
	float hot = mix(star,.029/(.027+r2),form.y);
	float wire = .057/(.05+q.y)*(1.-q.y);
	float icolor = form.x>.5 ? wire : weight*hot;
	COLOR = vec4(radiance.rgb*icolor, radiance.a*COLOR.a);
}
