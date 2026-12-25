shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D glyph : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform vec4 canopy;
uniform bool raid = false;
uniform float outer_scale = 1.0;
uniform vec4 magic : source_color;
uniform float health = 1.0;
uniform float impact = 0.0;
uniform float charge = 0.0;

// Reuse the tree silhouette in the ground plane. Shear it away from the key light.
float cast_shadow(vec2 p) {
	vec2 uv = vec2(0.5 + (p.x - 0.34*p.y)*0.47, 0.91 - p.y*0.76);
	uv.x += 0.013 * sin(1.40*TIME + p.x*3.4) * (1.0 - uv.y);
	vec2 safe = clamp(uv, 0.035, 0.965);
	float pigment = LINEAR4(textureLod(glyph, canopy.xy + canopy.zw * safe, 3.8)).a;
	return pigment * (1.0-smoothstep(0.0,0.072,length(uv-safe))) * (1.0-smoothstep(1.12,1.32,length(p)));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * outer_scale;
	float r = length(p);
	if (r > 1.32) { discard; }
	float a = atan(p.y, p.x);
	float turn = fract((a + 1.5707963) / TAU + 1.0);
	float breath = 0.5 + 0.5*sin(TIME * 2.45);
	float aa = clamp(fwidth(r), 0.003, 0.024);
	float shadow = raid ? 0.0 : cast_shadow(p);
	float foot = length((p - vec2(0.0, 0.08)) * vec2(1.04, 2.32));
	float root = 1.0 - smoothstep(0.39, 0.99, foot);
	float herb = raid ? 0.0 : 1.0 - smoothstep(0.05,0.26,length((vec2(abs(p.x),p.y)-vec2(0.86,-0.005))*vec2(1.0,2.15)));
	float contact = 1.0-smoothstep(0.86,0.99,length(p-vec2(0.018,0.049)));
	float shade = clamp(0.27*shadow + 0.46*contact + 0.25*herb,0.0,0.82);

	vec4 tile = LINEAR4(texture(glyph, region.xy + region.zw * clamp(0.5+p/1.67,0.0,1.0), -0.43));
	float mask = tile.a * (1.0-smoothstep(0.812,0.848,r));
	float jewel = smoothstep(0.075,0.32,min(tile.g, tile.b)-tile.r);
	float sweep = pow(max(0.0,cos(2.0*a-TIME*1.36)),16.0);
	vec3 paint = tile.rgb * (0.67 + 0.15*sweep + 0.13*charge);
	paint = mix(paint, LINEAR4(magic).rgb * (0.18 + tile.g * (0.97+breath*0.44+sweep)), jewel);
	vec3 floor_base = raid ? vec3(0.014,0.006,0.012) : vec3(0.012,0.032,0.028);
	vec3 ink = mix(floor_base,paint,mask);
	// Dark groove between two rings of chased brass. The inner enamel records health.
	float channel = abs(r-0.858);
	float glint = pow(max(0.0,cos(a*3.0+0.54)),10.0);
	float bevel = 1.0 - smoothstep(0.003,0.005+aa,abs(channel-0.021));
	vec3 brass = mix(vec3(0.13,0.047,0.010),vec3(1.09,0.59,0.116),0.39+0.33*glint-0.28*sin(a));
	ink = mix(ink,brass,bevel);
	float arc = 1.0 - smoothstep(0.006,0.014+aa,channel);
	float active = 1.0 - smoothstep(health,health+0.003,turn);
	vec3 water = mix(vec3(0.012,0.022,0.026),LINEAR4(magic).rgb * (0.44 + 0.23*breath + 0.53*sweep) + 0.036,active);
	ink = mix(ink,water,arc);
	ink += LINEAR4(magic).rgb * (active*0.16*exp(-channel*31.0));
	if (raid) {
		vec3 ember_tone = ink*vec3(1.12,0.49,0.42)+vec3(0.028,0.006,0.004);
		float jewel_keep = smoothstep(0.06,0.32,jewel)*0.76;
		ink = mix(ember_tone,ink,jewel_keep);
	}
	// Five narrow traces follow the engraving, leaving the front stone uncovered.
	float step_in = (0.801 - r) / 0.097;
	float ring = clamp(floor(step_in + 0.5), 0.0, 4.0);
	float width = max(0.075, aa*6.2);
	float band = 1.0 - smoothstep(0.019, 0.019 + width, abs(step_in - ring));
	float lit = step(ring + 1.0, floor(charge * 5.0));
	float echo = pow(max(0.0,cos(a*3.0-TIME*1.58+ring*0.72)),10.0);
	float gild = (0.24 + 0.46*echo) * (0.80 + breath*0.20);
	ink += vec3(1.63,0.89,0.21) * band * lit * gild * (1.0-jewel);
	ink *= (1.0 - 0.20*shadow - 0.48*herb) * (1.0 - 0.70*root);
	float hit = abs(impact);
	float wave = 1.0 - smoothstep(0.0,0.11,abs(r - (1.0-hit)*0.97));
	ink += (impact > 0.0 ? vec3(1.8,0.13,0.03) : vec3(0.14,1.5,0.65)) * wave * hit;
	if (health <= 0.0) {
		ink = vec3(dot(ink, vec3(0.26,0.56,0.18))) * vec3(0.36,0.31,0.35);
	}
	float plate = 1.0 - smoothstep(0.889-aa,0.891+aa,r);
	ALBEDO = mix(raid ? vec3(0.010,0.004,0.009) : vec3(0.008,0.025,0.022),ink,plate);
	ALPHA = mix(shade,1.0,plate);
	ALBEDO = TO_SCREEN(ALBEDO);
}
