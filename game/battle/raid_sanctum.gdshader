shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// beat = seconds, broken seals, pulse, incoming breath. All stop with the raid.
uniform vec4 beat;
uniform vec3 lane;
uniform vec3 seat;
uniform vec2 charge;
uniform vec2 spin;
uniform vec2 strike_age = vec2(-1.0);
uniform float release;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 shrine;
uniform vec4 seal;
uniform vec2 shrine_size;

varying vec3 at;
varying flat int kind;
varying float glow;
varying flat vec3 reaction;

void vertex() {
	at = VERTEX;
	kind = int(round(UV2.x));
	glow = 0.;
	reaction = vec3(0.0);
	if (kind <= 1) {
		float age = at.x < 0.0 ? strike_age.x : strike_age.y;
		if (age > 0.0 && age < 0.93) {
			float damp = exp(-5.7*age);
			float knock = sin(28.0*age)*damp;
			float ring = smoothstep(0.0,0.048,age)*(1.0-smoothstep(0.07,0.52,age));
			reaction = vec3(knock, ring, age);
		}
	}
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX,1.);
	if (kind == 0) {
		// Use the same view-space offset as the other painted landmarks.
		vec2 offset = vec2(UV.x-0.5,0.92-UV.y) * shrine_size;
		eye = MODELVIEW_MATRIX * vec4(VERTEX - vec3(offset,0.),1.);
		eye.xy += offset;
		eye.xyz *= 1. - 0.55 / max(1.,-eye.z);
	} else if (kind == 2) {
		bool open = lane.x > 2.5 || abs(lane.x - UV.x) < 0.49 || UV.x < 0.1;
		bool warn = lane.x > 2.5 || (at.x < 0.) == (lane.y < 0.5);
		if (!open || !warn || lane.z < 0.01) {
			eye = vec4(0.,0.,-1.,1.);
		}
		glow = lane.z * (0.45 + 0.44 * cos(beat.x * 5.5 + length(at.xz) * 1.74));
	}
	POSITION = PROJECTION_MATRIX * eye;
}

void fragment() {
	bool moon = at.x < 0.;
	vec3 gem = moon ? vec3(0.052,0.68,1.0) : vec3(1.0,0.47,0.037);
	float power = moon ? charge.x : charge.y;
	vec3 paint;
	if (kind == 0) {
		vec2 uv = vec2(moon ? UV.x : 1.0-UV.x,UV.y);
		float angle = moon ? spin.x : spin.y;
		// Compress the carved plinth below the crown. The socket and lower tip share a pivot.
		const vec2 pivot = vec2(0.485,0.678);
		float knock = reaction.x;
		float chime = reaction.y;
		float angle_offset = 0.32*knock;
		float arm = max(0.0, pivot.y-uv.y);
		vec2 socket = uv;
		socket.x += arm*angle_offset*0.54;
		// Keep the gold cap and bottom step at the original scale. Omit the tall column.
		socket.y = 0.544 + (uv.y-pivot.y)*0.95;
		if (uv.y >= 0.787) {
			socket.y = 0.823 + (uv.y-0.787)*1.10;
		}
		vec2 cut = (socket-vec2(0.485,0.257))/vec2(0.173,0.251);
		vec4 base = LINEAR4(texture(atlas,shrine.xy+clamp(socket,vec2(0.002),vec2(0.997))*shrine.zw,-0.64));
		float metal = step(0.43,base.a)*step(0.0,socket.y)*step(1.0,abs(cut.x)+abs(cut.y));
		float edge_dist = abs(uv.x-pivot.x);
		float width = uv.y < 0.787 ? 0.252 + 0.036*sin(33.0*(uv.y-0.656)) : 0.30 + 0.055*smoothstep(0.787,0.89,uv.y);
		if (uv.y > 0.609) {
			metal *= step(edge_dist,width)*step(uv.y,0.934-0.12*edge_dist);
		}
		float moss = smoothstep(0.0,0.046,base.g-max(base.r*0.70,base.b));
		vec3 bronze = mix(base.rgb*vec3(1.08,0.89,0.66),base.g*vec3(0.33,0.055,0.027),moss);
		float basalt = smoothstep(0.546,0.618,socket.y);
		bronze *= mix(vec3(1.0),vec3(0.30,0.27,0.46),basalt);
		if (uv.y > 0.607) {
			float step_y = uv.y+0.12*edge_dist;
			float trim = 1.0-smoothstep(0.004,0.016,abs(step_y-0.837));
			float rim = 1.0-smoothstep(0.003,0.017,abs(uv.y-0.788));
			bronze = mix(bronze,vec3(0.014,0.005,0.007),rim*0.82);
			bronze += vec3(0.39,0.18,0.022)*trim;
			bronze *= (1.0-0.86*smoothstep(0.86,0.936,step_y))*(1.0-0.78*smoothstep(width-0.055,width,edge_dist));
		}
		float lip = (1.0-smoothstep(0.0,0.102,abs(socket.y-0.54)))*(1.0-smoothstep(0.04,0.29,edge_dist));
		float fire = 1.0-smoothstep(0.0,0.145,abs(socket.y-0.97+reaction.z*3.7));
		paint = bronze + gem * ((0.036+0.37*power+0.29*chime)*lip+0.33*chime*fire);
		// Rotate the visible facets around the long axis and rock around the seated point.
		float c = cos(angle_offset), s = sin(angle_offset);
		vec2 local = mat2(vec2(c,s),vec2(-s,c))*(uv-pivot);
		local.x -= 0.012*sin(beat.x*2.5+angle)*local.y;
		vec2 q = (local + vec2(0.0,0.27))/vec2(0.194,0.27);
		angle += 0.93*knock;
		float half_width = max(0.001,1.0-abs(q.y));
		float x = q.x / half_width;
		float sector = TAU/6.0;
		float azimuth = asin(clamp(x,-1.0,1.0));
		float normal = floor((azimuth-angle)/sector)*sector + angle + 0.5*sector;
		float lo = sin(normal-0.5*sector);
		float hi = sin(normal+0.5*sector);
		float u = (x-lo)/max(0.001,hi-lo);
		float edge = abs(x);
		bool set_in_gold = abs(uv.x-pivot.x)*0.75 + abs(uv.y-0.727) < 0.074 && uv.y > 0.663;
		if (set_in_gold && metal > 0.0) {
			paint += gem*(0.01+0.15*power+0.17*chime)*lip;
		} else if (edge < 1.0 && abs(q.y) < 1.0) {
			u = clamp(u,0.0,1.0);
			vec2 mineral_uv = vec2(0.482,0.267)+vec2((u-0.5)*0.265*half_width,q.y*0.218);
			vec3 pigment = LINEAR4(texture(atlas,shrine.xy+mineral_uv*shrine.zw,-0.63)).rgb;
			float shine = max(0.0,cos(normal+0.64));
			float ridge = 1.0-smoothstep(0.0,0.135,min(u,1.0-u));
			float flare = pow(shine,24.0)*(1.0-smoothstep(0.01,0.21,abs(q.y+0.38-u*0.36)));
			float value = (0.33+0.87*pigment.g) * (0.36+0.73*shine) * (q.y < 0.0 ? 1.21 : 0.74);
			float caustic = 1.0-smoothstep(0.0,0.43,abs(q.y-1.0+reaction.z*10.0));
			paint = gem*(value+0.24*ridge)*(1.1+power*1.89+chime*0.91) + vec3(2.7*flare+0.23*ridge+0.47*pigment.r);
			paint += (0.49+gem)*caustic*chime;
			paint *= 1.0-smoothstep(0.68,1.04,q.y)*0.52;
		} else if (metal < 0.48) {
			discard;
		}
	} else if (kind == 1) {
		float r = length(UV-0.5);
		if (r > 0.5 || r < 0.34) { discard; }
		vec4 src = LINEAR4(texture(atlas,seal.xy + UV * seal.zw,-0.45));
		if (src.a < 0.42) { discard; }
		float enamel = smoothstep(0.001,0.018,src.g-src.r);
		paint = mix(src.rgb * vec3(0.74,0.62,0.71), gem * src.g * (0.52 + 0.85*power), enamel);
		float crest = 1.0-smoothstep(0.01,0.28,abs(UV.y-reaction.z*2.9));
		paint += gem*reaction.y*(0.26+0.95*crest);
		paint *= (0.28 + 0.72 * smoothstep(0.35,0.41,r)) * (1.0 - 0.6*smoothstep(0.474,0.496,r));
	} else {
		paint = mix(vec3(0.32,0.11,0.055),vec3(1.41,0.63,0.18),glow);
	}
	float d = length(at.xz-seat.xz);
	float wave = max(0.,1. - abs(d - 12. * (1.-beat.z)) * 0.56);
	ALBEDO = paint + vec3(1.,0.54,0.16) * wave * beat.z * (kind == 0 ? 0.072 : 0.53);
	ALBEDO = TO_SCREEN(ALBEDO);
}
