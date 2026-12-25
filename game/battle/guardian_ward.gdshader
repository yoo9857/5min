shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform vec4 magic : source_color = vec4(0.35, 0.9, 1.0, 1.0);
uniform float health = 1.0;
uniform float charge = 0.0;
uniform float impact = 0.0;
uniform float flare = 0.0;

void vertex() {
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	vec4 point = base + vec4(VERTEX.xy, 0.0, 0.0);
	point.xyz *= 1.0 - 0.47 / max(1.0, -base.z);
	POSITION = PROJECTION_MATRIX * point;
}

// A pair of unfurling leaves on either side of each larger setting.
float sprig(vec2 q, float aa) {
	q.x = abs(q.x);
	vec2 bud = q - vec2(0.049,-0.019);
	float x = dot(bud,vec2(0.81,0.59));
	float y = dot(bud,vec2(-0.59,0.81));
	return 1.0-smoothstep(0.011-aa,0.011+aa,abs(y+0.003)+x*x*10.5);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float radius = length(p);
	if (radius > 1.0 || health <= 0.0) { discard; }
	float angle = atan(p.x, -p.y);
	float t = TIME;
	float strength = abs(impact);
	float aa = clamp(fwidth(radius)*0.65,0.0015,0.008);
	vec3 hit = impact > 0.0 ? vec3(1.4,0.11,0.04) : vec3(0.13,1.4,0.42);
	vec3 tint = mix(LINEAR4(magic).rgb,hit,strength);
	float phase = 0.5 + 0.5 * cos(4.0*angle - 1.64*t);
	float rim = abs(radius-0.838);
	float edge = 1.0-smoothstep(0.001,0.004+aa,rim);
	float dome = (1.0-smoothstep(0.79,0.84,radius))*radius*radius;
	float fade = 1.0-smoothstep(-0.16,0.48,p.y);
	float peril = 1.0-smoothstep(0.30,0.52,health);
	float energy = 0.04+0.10*charge+0.28*phase*phase+strength*0.42+0.32*peril;
	vec3 col = tint*(0.79+0.41*phase)+0.095;
	float alpha = fade*(edge*energy+exp(-rim*22.0)*(0.06+0.075*phase+0.21*peril)+dome*(0.016+0.23*strength));
	// The vine drapes between five buds, following the upper silhouette of the crown.
	float slot = clamp(round(angle/0.353),-2.0,2.0);
	vec2 d = vec2((angle-slot*0.353)*0.835,radius-0.838);
	float lit = step(slot+3.0,floor(charge*5.0));
	vec3 gold = vec3(1.62,0.86,0.17);
	if (abs(angle)<0.90 && rim<0.16) {
		float fold = 0.5-0.5*cos(17.8*angle);
		float lace = d.y+0.032+0.021*fold;
		float taper = 1.0-smoothstep(0.727,0.883,abs(angle));
		float stem = (1.0-smoothstep(0.0012,0.003+aa,abs(lace)))*taper;
		float dot_light = length(vec2(abs(d.x)-0.147,lace));
		float bead = (1.0-smoothstep(0.003,0.006+aa,dot_light))*taper;
		float leaves = sprig(d,aa);
		float chain = max(max(stem*0.64,leaves*0.92),bead);
		col = mix(col,gold*(0.32+0.38*phase+0.31*lit+bead),chain);
		alpha = max(alpha,chain);
		// Rounded shoulders narrow into a pointed tip and a petiole.
		float y = d.y+0.002;
		float x = d.x+0.006-y*(0.16+2.7*y);
		float skin = abs(x)+y*y*10.6+0.046*y;
		float body = 1.0-smoothstep(0.033-aa,0.033+aa,skin);
		float border = smoothstep(0.020-aa,0.021+aa,skin);
		float glint = 0.5-0.5*sin(58.0*y+39.0*x);
		vec3 frame = gold*(0.30+0.51*glint+0.24*lit);
		float vein = 1.0-smoothstep(0.0004,aa+0.001,abs(x+0.005*sin(42.0*y)));
		float plane = 1.0-smoothstep(-aa,aa,x);
		vec3 jewel = mix(vec3(0.006,0.084,0.071),vec3(1.63,0.70,0.044),lit);
		jewel *= 0.57+0.82*plane+0.39*glint;
		jewel += vec3(0.16,0.34,0.18)*vein*(0.32+lit);
		jewel += vec3(1.6,1.40,0.54)*lit*(1.0-smoothstep(0.0,0.032,length(d)));
		vec3 socket = mix(jewel,frame,border);
		socket = mix(socket,vec3(0.053,0.021,0.006),smoothstep(0.026,0.031,skin));
		col = mix(col,socket,body);
		alpha = max(alpha,body);
		float glow = lit*exp(-length(d)*19.0)*(1.0-smoothstep(0.07,0.14,length(d)));
		col += gold*glow*0.38;
		alpha += 0.49*glow;
	}
	float pulse = (1.0-smoothstep(0.0,0.033,abs(radius-0.92+flare*0.29)))*flare;
	float wave = (1.0-smoothstep(0.0,0.048,abs(radius-0.96+strength*0.46)))*strength;
	col += gold*pulse*0.6 + hit*wave;
	alpha += (0.32*pulse+0.51*wave)*(0.30+0.70*phase*phase);
	ALBEDO = col;
	ALPHA = clamp(alpha,0.0,1.0)*(1.0-smoothstep(0.94,1.0,radius));
	ALBEDO = TO_SCREEN(ALBEDO);
}
