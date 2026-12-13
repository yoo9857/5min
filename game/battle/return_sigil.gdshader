shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D glyph : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform vec4 magic : source_color;
uniform float health = 1.0;
uniform float impact = 0.0;
uniform float charge = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float turn = fract((a + 1.5707963) / 6.2831853 + 1.0);
	float breath = 0.5 + 0.5*sin(TIME * 2.45);
	// The brass stays fixed. Light runs along the inlays and the outer health arc.
	vec4 tile = texture(glyph, region.xy + region.zw * clamp(0.5+p/1.67,0.0,1.0), -0.43);
	float mask = tile.a * (1.0-smoothstep(0.812,0.848,r));
	float jewel = smoothstep(0.075,0.32,min(tile.g, tile.b)-tile.r);
	float sweep = pow(max(0.0,cos(2.0*a-TIME*1.76)),16.0);
	vec3 paint = tile.rgb * (0.76 + 0.15*sweep);
	paint = mix(paint, magic.rgb * (0.46 + tile.g * (0.98+breath*0.55+sweep)), jewel);
	float hub = max(0.0,1.0-r*2.1);
	paint += (magic.rgb+0.24)*hub*hub*(0.65+breath);
	float active = step(turn,health);
	float arc = 1.0-smoothstep(0.009,0.025,abs(r-0.877));
	float tick = pow(max(0.0,cos(24.0*a)),14.0);
	float spark = pow(max(0.0,cos(a*4.0-TIME*1.43)),22.0);
	float halo = max(0.0,1.0-abs(r-0.877)*8.2);
	vec3 light = magic.rgb * (1.0 + 0.4*breath + 0.8*spark) + 0.16;
	vec3 rim = mix(vec3(0.02,0.025,0.04),light,active);
	float trim = (1.0-smoothstep(0.02,0.045,abs(r-0.909))) * tick * active;
	vec3 ink = mix(vec3(0.024,0.018,0.03),paint,mask);
	ink += rim * (arc + trim + 0.23*halo*halo);
	// Five concentric inlays progress from the outside in. The outermost rim still shows health.
	float step_in = (0.80 - r) / 0.097;
	float ring = clamp(floor(step_in + 0.5), 0.0, 4.0);
	float width = max(0.10, fwidth(step_in) * 0.55);
	float band = 1.0 - smoothstep(0.055, 0.055 + width, abs(step_in - ring));
	float on = step(ring + 1.0, floor(charge * 5.0));
	float gild = (0.46 + 0.46 * spark) * (0.7 + breath * 0.25);
	ink += vec3(1.7, 0.96, 0.21) * band * on * gild;
	if (health <= 0.0) {
		ink = vec3(dot(tile.rgb, vec3(0.26, 0.56, 0.18))) * vec3(0.27, 0.22, 0.25);
	}
	float foot = length((p - vec2(0.03, 0.06)) * vec2(1.25, 2.56));
	ink *= 0.40 + 0.60 * smoothstep(0.23, 0.90, foot);
	float hit = abs(impact);
	float wave = 1.0 - smoothstep(0.0,0.11,abs(r - (1.0-hit)*0.97));
	ink += (impact > 0.0 ? vec3(1.8,0.13,0.03) : vec3(0.14,1.5,0.65)) * wave * hit;
	ALBEDO = ink;
	ALPHA = clamp(mask + 0.76*(1.0-smoothstep(0.817,0.934,r)) + arc + trim + 0.36*halo,0.0,1.0);
}
