shader_type canvas_item;
render_mode unshaded;

uniform float clock;
uniform vec4 region;
varying vec2 local;
varying float ember;
varying float iridescence;

// Wing skeleton in the 512 px portrait, relative to each shoulder.
// A delayed elbow and distal fan share the skin along their joint.
vec3 hinge(vec3 p,vec2 joint,float pitch,float yaw) {
	vec3 d = p-vec3(joint,0.);
	float c = cos(pitch), s = sin(pitch);
	d.xy = mat2(vec2(c,s),vec2(-s,c))*d.xy;
	c = cos(yaw);
	s = sin(yaw);
	d.xz = mat2(vec2(c,s),vec2(-s,c))*d.xz;
	return d+vec3(joint,0.);
}

void vertex() {
	local = UV;
	vec2 pixel = local*512.;
	UV = region.xy+local*region.zw;
	float dir = pixel.x>256. ? 1. : -1.;
	vec2 pos = vec2(abs(pixel.x-256.),pixel.y);
	vec2 shoulder = vec2(54.,291.);
	vec2 elbow = vec2(72.,186.);
	float s = smoothstep(.03,.80,clock);
	float curl = (1.-s)*.20;
	float inhale = .5-.5*cos(clock*4.17+.22);
	ember = smoothstep(.11,.92,inhale);
	float rise = -9.*inhale+7.*(1.-s);
	float brace = 1.-smoothstep(330.,388.,pos.y);
	float wing = smoothstep(42.,62.,pos.x)*(1.-smoothstep(300.,326.,pos.y));
	float tail = smoothstep(61.,103.,pos.x)*smoothstep(313.,341.,pos.y);
	float delayed = cos((clock-.14)*4.17+.22);
	float pitch = -.053*(2.*inhale-1.)-curl;
	float fan = .088*delayed+curl*1.78;
	vec3 q = vec3(pos,0.);
	vec3 flex = hinge(q,elbow,fan,.24*delayed+.10);
	q = mix(q,flex,smoothstep(73.,132.,pos.x));
	q = hinge(q,shoulder,pitch,.15*sin(clock*4.17));
	float membrane = smoothstep(95.,171.,pos.x)*smoothstep(157.,279.,pos.y);
	q.z += membrane*(10.*sin(clock*6.3-pos.x*.039+pos.y*.03));
	q.xy = shoulder+(q.xy-shoulder)*720./(720.-q.z);
	vec2 body = pos+vec2(pos.x*.033*inhale,rise)*brace;
	body.y += tail*(3.2*sin(clock*3.7)-2.);
	vec2 out_pos = mix(body,q.xy+vec2(0.,rise*.85),wing);
	iridescence = wing*(.13*membrane*sin(clock*5.1-pos.x*.027)+.11*inhale);
	VERTEX = vec2(dir*out_pos.x,out_pos.y-256.)/512.;
}

void fragment() {
	vec2 p = local*512.;
	vec2 d = vec2(abs(p.x-256.),p.y);
	vec2 eye = (d-vec2(12.,278.))/vec2(7.,4.);
	vec2 heart = (d-vec2(0.,331.))/vec2(13.,19.);
	float light = 1./(1.+dot(eye,eye)) + .75/(1.+dot(heart,heart));
	COLOR.rgb *= 1.+iridescence;
	COLOR.rgb += vec3(1.,.49,.09)*light*(.44+ember*.91);
}
