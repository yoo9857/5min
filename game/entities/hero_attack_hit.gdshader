shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

varying vec2 phase;

void vertex() {
	vec3 center = (VIEW_MATRIX*MODEL_MATRIX[3]).xyz;
	vec2 heading = (VIEW_MATRIX*vec4(INSTANCE_CUSTOM.x, 0., INSTANCE_CUSTOM.y, 0.)).xy;
	heading /= max(.001,length(heading));
	phase = INSTANCE_CUSTOM.zw;
	vec2 p = VERTEX.xy*2.;
	float scale = phase.x < 1. ? .93 : 0.;
	vec2 out_pos = heading*p.x+vec2(-heading.y,heading.x)*p.y;
	POSITION = PROJECTION_MATRIX * vec4(center - normalize(center) * 1.17 + vec3(out_pos*scale,0.),1.);
}

void fragment() {
	vec2 p = (UV*2.-1.)*vec2(1.,-1.);
	float t = phase.x;
	float turn = phase.y;
	float k = t*(2.-t);
	float r = length(p);
	float a = atan(p.y,p.x+.00001)+turn;
	float lead = .09+.74*k;
	float bloom = max(0.,1.-r*1.55)*(1.-smoothstep(.0,.62,t));
	float ring = (1.-smoothstep(.012,.061,abs(r-.68*lead)))*(1.-t)*.65;
	float darts = max(0.,1.-abs(sin(a*3.5))*(3.+7.*t));
	float tip = lead*(.81+.19*cos(a*3.));
	darts *= 1.-smoothstep(.0,.29*(1.-t)+.03,abs(r-tip));
	vec2 q = abs(vec2(p.x+.43*p.y,p.y));
	float ray = max(0.,1.-34.*q.x*q.y-1.16*q.x-1.51*q.y)*(1.-smoothstep(.0,.49,t));
	float impact = max(max(bloom,ring),max(darts,ray));
	ALBEDO = mix(COLOR.rgb,vec3(1.,1.,.84),clamp(1.92*ray+1.23*bloom+.48*darts,0.,1.));
	ALPHA = min(1.,impact*1.42)*(1.-smoothstep(.48,1.,t));
}
