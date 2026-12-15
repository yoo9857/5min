shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D grove : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tree;
uniform vec2 heart;
uniform vec2 span;
uniform vec4 sun : source_color;
uniform vec4 shade : source_color;
uniform float power = 1.0;

uniform vec4 crystal;
uniform vec4 magic : source_color = vec4(0.35, 0.9, 1.0, 1.0);
uniform float health = 1.0;
uniform float charge = 0.0;
uniform float impact = 0.0;

void vertex() {
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	vec4 point = base + vec4(VERTEX.xy, 0.0, 0.0);
	point.xyz *= 1.0 - 0.65 / max(1.0, -base.z);
	POSITION = PROJECTION_MATRIX * point;
}

void fragment() {
	float t = TIME;
	float breath = 0.5 + 0.5 * sin(t * 2.4);
	float alive = smoothstep(0.0, 0.38, health);
	vec2 uv = UV;
	float canopy = 1.0 - smoothstep(0.04, 0.47, uv.y);
	float breeze = 0.62 * sin(t * 1.5 + uv.x * 3.4) + 0.38 * sin(t * 2.53 + uv.y * 9.0);
	uv.x += 0.007 * breeze * canopy * alive;
	vec4 src = texture(grove, tree.xy + tree.zw * clamp(uv, 0.002, 0.998), -0.4);
	if (src.a < 0.08) { discard; }
	vec3 base = src.rgb;
	float luma = dot(base, vec3(0.26, 0.62, 0.12));
	float leaf = smoothstep(-0.015, 0.065, base.g - base.r * 0.72) * (1.0 - smoothstep(0.67, 0.85, uv.y));
	vec3 crown = mix(vec3(0.006,0.095,0.115),vec3(0.026,0.55,0.41),smoothstep(0.02,0.42,luma));
	crown = mix(crown, vec3(0.93,1.0,0.41),smoothstep(0.33,0.88,luma));
	base = mix(base, crown * (0.36 + 0.88 * luma), leaf * 0.79);
	vec3 sky = mix(shade.rgb, sun.rgb, 1.0 - uv.y);
	base *= mix(vec3(1.0), sky, 0.52) * clamp(power, 0.49, 1.06);
	base *= 1.0 - 0.36 * smoothstep(0.78, 1.0, uv.y);
	// Amber seed lights in the hanging branches, not in the bark.
	float seed = smoothstep(0.26,0.72,src.r) * smoothstep(0.08,0.37,src.g) * (1.0 - smoothstep(0.06,0.24,src.b));
	seed *= smoothstep(0.21,0.36,abs(uv.x - 0.5)) * smoothstep(0.18,0.36,uv.y);
	base += vec3(1.2,0.63,0.064) * seed * (0.41 + 0.40 * sin(uv.x*44.0 + t*2.6) + charge);
	vec2 p = (UV - heart) * 2.0 / span;
	// A seed nested between two crossing roots. Preserve the darkest streaks as bark in front.
	p.x += 0.17 * p.y - 0.088 * sin(3.2*p.y + 0.4);
	float grain = smoothstep(0.042,0.33,luma);
	float grain_edge = 0.035 * sin(8.0*p.y + 2.0*p.x) + 0.13 * (grain - 0.5);
	float shoulder = 1.04 + 0.24 * p.y;
	float d = length(vec2(p.x * shoulder, p.y)) + 0.23 * abs(p.x*p.y) + grain_edge;
	float aa = clamp(fwidth(d)*0.77, 0.05, 0.16);
	float cut = d + (1.0 - smoothstep(0.006,0.072,luma)) * 0.19 * smoothstep(0.45,0.84,d);
	float gem = 1.0 - smoothstep(0.83-aa,0.83+aa,cut);
	float hollow = 1.0 - smoothstep(0.86,1.23,d);
	float rim = exp(-abs(d - 1.13)*10.0);
	float wet = exp(-length(p)*1.16);
	float vein = pow(max(0.0, 1.0 - abs(luma - 0.19) * 8.0), 2.0);
	vec3 sap = mix(vec3(0.12,0.88,0.60),magic.rgb,smoothstep(0.0,0.50,1.0-health));
	float life = 0.79 + 0.21 * breath + 0.36 * charge;
	vec3 wood = base * (1.0 - 0.92*hollow);
	wood += vec3(1.0,0.54,0.16) * rim * (0.09+grain) * (0.4+0.34*p.y);
	wood += sap * life * wet * (0.16 + grain * 0.78 + vein * 0.22);
	wood *= 0.52 + 0.48 * smoothstep(0.82,0.98,cut);
	// Reuse the painted aquamarine facets, compressing their tips to fit the knot.
	vec2 facet_uv = clamp(p * vec2(0.43,0.49), vec2(-0.47), vec2(0.47));
	facet_uv.x *= 1.0 - 1.12*abs(facet_uv.y);
	vec3 mineral = texture(grove, crystal.xy + (0.5+facet_uv)*crystal.zw, -0.33).rgb;
	float v = dot(mineral, vec3(0.19,0.64,0.17));
	vec3 facets = mix(mineral, sap * (0.08 + 1.45*v), smoothstep(0.0,0.33,1.0-health));
	float depth = 1.0 - smoothstep(0.07,0.99,d);
	float gleam = exp(-length((p+vec2(0.26,0.31))*vec2(1.0,1.62))*8.0);
	facets *= 0.22 + 0.64*depth;
	facets += sap * depth * life * 0.30;
	facets += vec3(1.0,0.97,0.59) * (gleam*1.45 + pow(depth,4.0)*(0.16+0.27*breath));
	facets += vec3(0.78,0.66,0.27) * rim * 0.44;
	float crease = abs(p.x + 0.23*p.y - abs(p.y + 0.1)*0.40 + 0.24 + 0.07*abs(sin(p.y*14.0)));
	float split = (1.0 - smoothstep(0.014,0.075,crease)) * (1.0 - alive);
	vec3 paint = mix(wood,facets,gem);
	paint = mix(paint,vec3(luma*0.66,luma*0.32,luma*0.19),leaf*(1.0-alive)*0.69);
	vec3 hit = impact > 0.0 ? vec3(1.0,0.16,0.035) : vec3(0.09,1.0,0.37);
	paint += hit * abs(impact) * (0.18*luma + 0.66*wet + 0.33*gem);
	if (health <= 0.0) {
		paint = vec3(dot(paint, vec3(0.26,0.52,0.22))) * vec3(0.39,0.35,0.38);
	}
	ALBEDO = paint * (1.0 - 0.94*split*gem);
	ALPHA = smoothstep(0.15,0.79,src.a);
}
