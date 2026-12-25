shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// The old forest's hand-painted cobbles, beneath the battle. Red-hot seams follow the rock brushwork.
// No separate boss platform. Paths, landing, ward and both symbols belong to one continuous surface.
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaza : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D paths : filter_linear, repeat_disable;
uniform sampler2D lattice : filter_linear, repeat_enable;
uniform vec2 span;
uniform vec2 seat;
uniform vec2 pad;
uniform vec2 gate_at;
uniform vec2 shrine_at;
uniform float rail_offset;
uniform vec3 resonance; // width of stance, moon, sun
uniform vec4 beat;
uniform int phase = 1;
uniform vec2 advance;
uniform float dawn;
uniform vec2 shock;
varying vec3 at;
varying vec4 light;

void vertex(){
	// Let the painted outer cliffs take over beyond the last walkable bank.
	vec2 mirrored = vec2(abs(VERTEX.x),VERTEX.z);
	float gate_d = length(mirrored-gate_at);
	float rim = smoothstep(0.0,1.45,max(abs(VERTEX.x)-12.1,abs(VERTEX.z)-14.0));
	VERTEX.y = mix(VERTEX.y,0.15,rim*smoothstep(3.2,4.45,gate_d));
	at = VERTEX;
	// Hot banks below the rim, occlusion at the two seals, cooler ash at the playable edges.
	float bank = 1.0-smoothstep(-0.36,0.14,at.y);
	float gate = 1.0-smoothstep(0.5,3.3,gate_d);
	float edge = smoothstep(7.7,14.6,length(at.xz*vec2(1.0,0.78)));
	float shade = 1.0-smoothstep(1.48,2.21,length(mirrored-pad));
	float foot = 1.0-smoothstep(0.19,1.32,length((mirrored-shrine_at)*vec2(0.79,1.6)));
	light = vec4(bank,gate,edge,1.0-0.55*max(shade,foot));
}

float band(float r, float a, float w) {
	return 1.0-smoothstep(w,w+0.032,abs(r-a));
}

void fragment() {
	vec2 p = at.xz;
	vec2 uv = p-vec2(0.0,-1.72);
	float r = length(uv);
	vec2 q = p-seat;
	float reach = length(q);
	float t = beat.x;
	float temper = clamp(0.32*beat.y + 0.43*beat.w,0.0,1.0)*(1.0-dawn);
	float flash = 0.0;
	if (beat.z > 0.0) {
		float ripple = 1.0-smoothstep(0.1,1.44,abs(reach-(1.0-beat.z)*18.0));
		flash = ripple*beat.z;
	}
	float fleck = texture(lattice,p*0.141).r;
	float cloud = texture(lattice,p*0.0062).r;
	float grain = texture(lattice,p*0.0275).r;
	float tooth = (fleck-0.5)*0.054 + (grain-0.5)*0.113 + (cloud-0.5)*0.13;
	vec3 basalt = LINEAR4(texture(rock,p*0.157+at.y*vec2(0.024,0.086))).rgb;
	float slab = max(0.0,dot(basalt,vec3(0.13,0.52,0.35))*7.6-0.20);
	float cleft = 1.0-smoothstep(0.025,0.21,slab);
	slab = min(1.3,slab);
	vec2 st = uv/19.6 + 0.5;
	vec3 tile = LINEAR4(texture(plaza,st,-0.4)).rgb;
	bool crossing = UV2.x < -0.5;
	float deck = crossing ? 1.0-smoothstep(0.02,0.95,UV2.y) : 0.0;
	vec2 gate_delta = vec2(abs(p.x),p.y)-gate_at;
	float doorstep = length(gate_delta);
	float threshold = 1.0-smoothstep(1.39,2.05,doorstep);
	if (crossing) {
		float a = UV.y*0.19+0.08;
		vec2 course = vec2(cos(a),sin(a))*(7.48+UV.x*0.68);
		vec3 block = LINEAR4(texture(plaza,course/19.6+0.5,-0.4)).rgb;
		tile = mix(tile,block,deck*smoothstep(8.05,9.45,r));
	}
	if (doorstep < 2.05) {
		vec3 portal_stone = LINEAR4(texture(plaza,vec2(0.52,0.84)+gate_delta*0.044,-0.4)).rgb;
		tile = mix(tile,portal_stone,threshold);
	}
	float chisel = clamp((dot(tile,vec3(0.35,0.5,0.15))-0.18)*3.7,0.0,1.38);
	float stone = 1.0-smoothstep(8.84,9.72,r+tooth*4.0);
	float pit = smoothstep(0.018,0.15,tile.g-tile.r);
	stone *= 1.0-pit*0.9;
	float pavement = max(deck,threshold);
	stone = mix(stone,1.0,pavement);
	// Only the fork in use gets a full-width copper trail. Keep the real walkable routes visible during a cast.
	// The baked green channel is the shorter inner road, blue the outer fork.
	vec2 lanes = texture(paths,0.5+(p+vec2(tooth,-tooth))/span).gb;
	float approach = 1.0 - smoothstep(-5.45,-4.55,p.y);
	float common = max(approach,1.0-smoothstep(3.7,4.8,abs(p.x)));
	float inner = phase == 1 ? mix(0.12,1.0,common) : 1.0;
	float lane = max(lanes.r*inner,lanes.g*(phase == 2 ? 0.12 : 1.0));
	float path = smoothstep(0.15,0.81,lane)*(0.2+0.8*smoothstep(1.8,3.7,length(p)));
	path *= 1.0-pavement;
	vec3 tint = mix(vec3(0.043,0.031,0.064),vec3(0.127,0.069,0.082),cloud);
	vec3 bed = vec3(0.009,0.005,0.015)+tint*(0.28+slab*0.80);
	vec3 mosaic = mix(vec3(0.038,0.024,0.044),vec3(0.146,0.114,0.163),min(1.0,chisel*0.95));
	mosaic *= 0.58+slab*0.21+grain*0.14;
	mosaic *= 0.78+0.33*cloud+0.22*fleck;
	vec3 color = mix(bed,mosaic,stone)*vec3(0.71,0.82,1.0);
	color *= 0.71+0.29*smoothstep(0.05,0.68,chisel+0.65*(1.0-stone));
	float root_zone = 1.0-smoothstep(2.0,4.18,r);
	float root_grain = texture(lattice,(uv*0.19+vec2(0.3,-0.2)*t)*0.84).r;
	float root_vein = 1.0-smoothstep(0.08,0.31,abs(sin(atan(uv.x,uv.y)*7.0+root_grain*2.4+t*0.12)));
	color = mix(color,color*vec3(0.63,0.47,0.53)+vec3(0.018,0.006,0.008),root_zone*0.48);
	color += vec3(0.16,0.035,0.016)*root_vein*root_zone*(0.18+0.35*temper);
	color = mix(color,color*vec3(1.34,1.01,0.66)+vec3(0.068,0.026,0.008),path*0.93);
	float lip = band(lane,0.42,0.041)*smoothstep(0.17,0.61,grain)*(1.0-pavement);
	lip *= 1.0-smoothstep(5.0,5.85,abs(p.x))*(1.0-smoothstep(-4.67,-3.83,p.y));
	float guide = float(phase == 3 || (p.x < 0.0) == (advance.x < 0.5))*advance.y;
	float march = 0.5+0.5*cos(t*5.5+length(p)*1.74);
	color += vec3(0.17,0.071,0.018)*lip*(1.0+guide*march*2.1);

	// Massive inlaid seal. Weathered gilding, with the broken edge of each hand-drawn stone showing through.
	float d = r+tooth*0.20;
	float rail = band(d,4.18,0.027)+band(d,5.52,0.034)+0.65*band(d,5.63,0.008);
	float chime = band(d,4.85,0.54);
	float gild = clamp(rail + chime*(1.0-smoothstep(0.16,0.45,chisel))*0.9,0.0,1.0);
	vec3 brass = mix(vec3(0.106,0.035,0.011),vec3(0.55,0.289,0.085),clamp(0.33*grain+0.56*slab+0.21*cloud,0.0,1.0));
	color *= 1.0-0.43*band(d,4.88,0.81)*(1.0-0.78*path);
	color = mix(color,brass,gild*0.82*(1.0-0.52*path));
	if (d > 7.13 && d < 8.56) {
		float arc = atan(uv.x,uv.y)*5.09296;
		float local = abs(fract(arc+0.5)-0.5);
		float crest = abs(fract(arc*0.25+0.5)-0.5);
		float major = 1.0-smoothstep(0.053,0.12,crest);
		float dy = abs(d-7.88);
		float diamond = local*1.46 + dy;
		float cut = mix(0.154,0.427,major);
		float channel = band(d,7.88,0.16)+0.48*band(d,7.88,0.22);
		float trim = band(dy,0.157,0.016)*(1.0-smoothstep(0.02,0.09,cut-diamond));
		float facet = band(diamond,cut,0.024);
		float stud = 1.0-smoothstep(cut*0.34,cut*0.34+0.054,diamond);
		float grooves = max(max(trim,facet),0.51*band(dy,0.029,0.012)*smoothstep(cut,cut+0.06,diamond));
		float depth = max(0.59*channel,1.0-smoothstep(cut,cut+0.14,diamond));
		float age = smoothstep(0.05,0.46,grain+0.31*fleck)*(1.0-0.85*path);
		color *= 1.0-0.89*depth*age;
		color = mix(color,brass*(0.61+0.52*step(7.88,d)),grooves*age);
		vec3 inset = mix(vec3(0.25,0.108,0.042),vec3(0.024,0.25,0.28),major);
		color += inset*age*stud*(0.63+0.62*step(d,7.88)+0.39*beat.z);
		gild = max(gild,age*max(grooves,stud));
	}
	if (uv.y > 7.5 && d > 8.25 && d < 11.7) {
		float angle = atan(abs(uv.x),uv.y);
		float a = angle*12.0;
		float ray = abs(fract(a+0.5)-0.5);
		float feather = max(0.0,1.0-0.127*floor(a+0.5));
		float reach_out = (d-8.44)/(0.13+2.29*feather*feather);
		float blade = 1.0-smoothstep(0.0,0.05,abs(ray+0.35*abs(reach_out-0.31)-0.26));
		float gold = max(blade,0.38*band(ray,0.02,0.022));
		float etched = smoothstep(0.0,0.09,reach_out)*(1.0-smoothstep(0.84,1.0,reach_out))*feather;
		color *= 1.0-0.47*etched;
		color += brass*gold*etched*0.48;
		gild += gold*etched*0.52;
	}
	// Light travels from a charged pad along the engraved band without masking the red danger zones.
	vec2 charge = resonance.yz;
	if (charge.x+charge.y > 0.0) {
		vec2 dist = vec2(length(p-vec2(-pad.x,pad.y)),length(p-pad));
		vec2 chord = charge * (1.0-smoothstep(vec2(0.0),vec2(2.1),abs(dist-(1.0-charge)*17.0)));
		vec3 echo = vec3(0.062,0.78,1.0)*chord.x + vec3(1.0,0.53,0.06)*chord.y;
		color += echo*(0.079 + gild*1.8 + 0.09*chime);
	}
	if (doorstep > 0.99 && doorstep < 1.53) {
		float border = doorstep+tooth*0.14;
		float channel = band(border,1.26,0.092);
		float leaf = band(border,1.35,0.02)+0.52*band(border,1.18,0.01);
		float pitch = atan(gate_delta.x,gate_delta.y)*3.81971863;
		float engraving = abs(fract(pitch+0.5)-0.5)*0.44+abs(border-1.26);
		color *= 1.0-0.76*channel;
		color = mix(color,brass,max(leaf,band(engraving,0.085,0.008)));
		color += vec3(0.45,0.08,0.006)*channel*(1.0-smoothstep(0.0,0.06,engraving));
	}
	if (crossing) {
		float x = abs(UV.x);
		float joint = -4.0-UV2.x;
		float edge = smoothstep(-0.08,0.05,joint);
		float line = 0.88+0.27*(1.0-smoothstep(0.01,0.62,joint));
		float inlay = band(x,line,0.012);
		float stud = abs(x-line)+abs(fract(UV.y*0.74)-0.5);
		float trim = max(inlay,band(stud,0.08,0.015));
		color *= 1.0-edge*(0.4*smoothstep(0.89,1.22,x)+0.47*band(x,line,0.052));
		color = mix(color,brass,edge*trim);
		color += vec3(0.58,0.26,0.045)*guide*edge*trim*march;
		float socket = length(vec2(x-rail_offset,joint));
		color *= 1.0-0.80*(1.0-smoothstep(0.37,0.67,socket));
		float spill = 1.0-smoothstep(0.42,1.28,socket);
		color += vec3(0.21,0.062,0.008)*spill*(0.22+0.52*guide*march)*smoothstep(0.40,0.70,socket);
		color *= 1.0-0.48*edge*smoothstep(1.02,1.31,x);
	}
	color *= light.w * (1.0-light.z*(0.56-0.32*pavement));
	float heat = light.x+0.38*light.y;
	float footlight = 1.0-smoothstep(0.0,1.94,length(vec2(abs(p.x),p.y)-shrine_at));
	vec3 side_light = p.x < 0.0 ? vec3(0.017,0.37,0.68) : vec3(0.81,0.31,0.022);
	float side_charge = p.x < 0.0 ? charge.x : charge.y;
	color += side_light*footlight*footlight*(0.24+0.08*sin(2.1*t)+side_charge*0.67)*(0.48+slab);
	color += vec3(0.25,0.031,0.003)*heat*(0.67+0.48*slab);
	float ignition = smoothstep(5.27,9.25,r+(grain-0.5)*1.9+temper*2.6);
	float rift = cleft*smoothstep(0.2,0.64,cloud)*(ignition+temper*0.14);
	float shore = smoothstep(8.3,10.8,r)*smoothstep(2.0,6.1,abs(p.x));
	float vein = 1.0-smoothstep(0.015,0.049,abs(cloud+0.26*grain+0.092*fleck-0.629));
	rift += shore*(0.12+0.82*temper)*vein*max(0.0,0.89-slab);
	float spark = 0.78+0.22*sin(3.1*t+7.0*cloud+grain);
	color += vec3(0.77,0.069,0.004)*rift*spark*(0.36+temper+light.x)*(1.0-dawn);
	color += vec3(0.35,0.082,0.012)*(gild*0.41+0.028+cleft*0.29)*temper;
	float green_cast = max(0.0,color.g-max(color.r,color.b)*0.91);
	color.g -= green_cast*0.82;
	color += vec3(0.82,0.28,0.053)*flash*(0.22+cleft+gild);
	// Paired foot contact, then the softer body shadow, both absent until the claws actually land.
	vec2 paw = vec2(abs(q.x)-resonance.x,q.y+0.02);
	float feet = 1.0-smoothstep(0.11,1.43,length(paw*vec2(0.9,1.81)));
	float body = 1.0-smoothstep(0.16,1.0,length((q+vec2(0,0.47))*vec2(0.24,0.44)));
	color *= 1.0-step(0.01,resonance.x)*min(0.91,0.67*feet+0.64*body);
	float impact = shock.x;
	if (impact > 0.0) {
		float k = 1.0-impact;
		float distance_to_paw = length(paw);
		float wave = shock.y;
		float range = mix(distance_to_paw,reach-0.56,smoothstep(0.055,0.285,k));
		float delta = range-wave + tooth*2.7;
		float lip_light = band(delta,0.0,0.048) + 0.36*band(delta,-0.34,0.014);
		float wake = (1.0-smoothstep(0.12,1.9,abs(delta+0.41)));
		float crack = 1.0-smoothstep(0.025,0.19,chisel*slab);
		float trail = 1.0-smoothstep(0.0,3.3,distance_to_paw + 3.3*k);
		vec3 gold = vec3(1.96,0.67,0.065);
		color += gold * impact * (lip_light*(0.24+grain) + wake*(0.16+gild*1.8+crack*0.67));
		color += vec3(2.14,0.18,0.016)*trail*(0.21 + crack*1.47);
	}
	ALBEDO = color;
	ALBEDO = TO_SCREEN(ALBEDO);
}
