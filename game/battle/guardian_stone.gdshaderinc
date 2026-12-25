// Guardian tree (the elder at the magic circle). The tree itself never changes with the hero; only the hero is tinted
// by the tree while it stands behind it. Two passes, MagicCircle chains them with next_pass and sets the same parameters:
//   guardian_stone.gdshader       the whole tree, blended before the hero (render priority -5): the hero draws over it
//   guardian_stone_veil.gdshader  the same tree again after the hero (Visuals.HERO_VEIL_PRIORITY), only in a soft ellipse
//                                 around the hero and only while the hero is behind the tree: over_hero x how far behind
// Where the tree's painting does not reach the hero, the veil only lays the tree over itself, so nothing shows.
// History (2026-12-17), each found on screen by the user, now checked by tools/verify/occlusion_sweep:
//   drawn only before the hero → the hero showed in front even from behind
//   an elliptical window cut into the tree → the window edge cut through the hero's head
//   the whole tree faded while the hero was behind → the tree looked different from place to place, faded even with
//     the hero in the clear above the crown, and hid the hero at the moment it crossed behind (opaque veil, then fading)

#include "res://game/entities/hero_reveal.gdshaderinc"

// how much of the tree is laid over the hero when it is fully behind; how far behind (view depth) that takes;
// the ellipse around the hero (x hero_reveal radius, then hero_reveal_shape aspect) and where its soft edge starts (0~1)
uniform float over_hero = 0.6;
uniform float over_depth = 0.45;
uniform float over_reach = 1.15;
uniform float over_soft = 0.8;
// how far (world, around the trunk on the ground) the hero can be and still stand behind the painting; the same for every
// vertex, so a quad folds away whole
uniform float over_range = 5.5;
// 0 = the hero is not behind the tree, 1 = fully (once per vertex) · the hero's body centre in view space
varying flat float behind;
varying flat vec3 veil_hero;


uniform sampler2D grove : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tree;
uniform vec2 heart;
uniform vec2 span;
uniform vec4 sun : source_color;
uniform vec4 shade : source_color;
uniform float power = 1.0;
uniform bool winter = false;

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
	// Compare the planes as drawn: this quad is pulled toward the camera above (point), and hero_reveal is the hero's
	// body centre already pulled like the hero sprites. From 0 at the plane, so the tint starts from nothing.
	veil_hero = hero_veil_view(VIEW_MATRIX);
	behind = (veil_hero.z < -0.01 && !hero_veil_far(MODEL_MATRIX[3].xyz, over_range))
			? smoothstep(0.0, over_depth, point.z - veil_hero.z) : 0.0;
#if defined(STONE_VEIL)
	// nothing to lay over the hero: fold the quad to one point off screen so it makes no fragments at all
	if (behind <= 0.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
#endif
}

void fragment() {
#if defined(STONE_VEIL)
	// the ellipse around the hero, on this plane as seen from the camera (VERTEX = this point in view space);
	// outside it, stop before the painting work below
	float k = VERTEX.z / veil_hero.z;
	vec2 r = vec2(hero_reveal_shape.z, 1.0) * hero_reveal.w * over_reach * k;
	float near = 1.0 - smoothstep(over_soft, 1.0, length((VERTEX.xy - veil_hero.xy * k) / r));
	if (near <= 0.0) {
		discard;
	}
#endif
	float t = TIME;
	float breath = 0.5 + 0.5 * sin(t * 2.4);
	float alive = smoothstep(0.0, 0.38, health);
	vec2 uv = UV;
	float canopy = 1.0 - smoothstep(0.04, 0.47, uv.y);
	float breeze = 0.63 * sin(t * 1.4 + uv.x * 3.58) + 0.37 * sin(t * 2.12 + uv.y * 9.0);
	uv.x += 0.007 * breeze * canopy * alive;
	vec4 src = LINEAR4(texture(grove, tree.xy + tree.zw * clamp(uv, 0.002, 0.998), -0.4));
	if (src.a < 0.08) { discard; }
	vec3 base = src.rgb;
	float luma = dot(base, vec3(0.26, 0.62, 0.12));
	float leaf = smoothstep(-0.015, 0.065, base.g - base.r * 0.72) * (1.0 - smoothstep(0.67, 0.85, uv.y));
	vec3 crown = mix(vec3(0.006,0.095,0.115),vec3(0.026,0.55,0.41),smoothstep(0.02,0.42,luma));
	crown = mix(crown, vec3(0.93,1.0,0.41),smoothstep(0.33,0.88,luma));
	base = mix(base, crown * (0.36 + 0.88 * luma), leaf * 0.79);
	if (winter) {
		float snow = smoothstep(0.065,0.45,luma + 0.25*(0.34-uv.y));
		vec3 needles = mix(vec3(0.009,0.048,0.15),vec3(0.10,0.52,0.75),smoothstep(0.0,0.32,luma));
		vec3 cap = mix(needles,vec3(0.91,1.10,1.38),snow);
		float moss = smoothstep(0.013,0.08,base.g - 0.88*base.r);
		base = mix(base * vec3(0.83,0.85,1.04),cap,max(leaf,moss));
	}
	vec3 sky = mix(LINEAR4(shade).rgb, LINEAR4(sun).rgb, 1.0 - uv.y);
	base *= mix(vec3(1.0), sky, 0.52) * clamp(power, 0.49, 1.06);
	// Filter the same crown onto the bark to break up the long, even highlights.
	vec2 dap = vec2(0.51*uv.x+0.17*uv.y+0.13+0.014*breeze,0.13+0.18*uv.y);
	float sunspot = LINEAR4(textureLod(grove,tree.xy+tree.zw*dap,2.6)).g;
	float side = 1.0-smoothstep(0.27,0.83,uv.x);
	float light = smoothstep(0.17,0.63,sunspot)*side;
	float contact = smoothstep(0.75,1.0,uv.y);
	base *= (0.73+0.22*side+light*0.48+0.13*canopy)*(1.0-0.46*contact);
	base += vec3(0.015,0.075,0.052)*contact*luma;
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
	vec3 sap = mix(vec3(0.12,0.88,0.60),LINEAR4(magic).rgb,smoothstep(0.0,0.50,1.0-health));
	float life = 0.79 + 0.21 * breath + 0.36 * charge;
	vec3 wood = base * (1.0 - 0.92*hollow);
	wood += vec3(1.0,0.54,0.16) * rim * (0.09+grain) * (0.4+0.34*p.y);
	float current = 0.5+0.5*sin(3.4*d-t*2.40);
	wood += sap * life * wet * (0.10 + grain * 0.54 + vein * (0.18+0.58*current));
	wood *= 0.52 + 0.48 * smoothstep(0.82,0.98,cut);
	// Reuse the painted aquamarine facets, compressing their tips to fit the knot.
	vec2 facet_uv = clamp(p * vec2(0.43,0.49), vec2(-0.47), vec2(0.47));
	facet_uv.x *= 1.0 - 1.12*abs(facet_uv.y);
	vec3 mineral = LINEAR4(texture(grove, crystal.xy + (0.5+facet_uv)*crystal.zw, -0.33)).rgb;
	float v = dot(mineral, vec3(0.19,0.64,0.17));
	vec3 facets = mix(mineral, sap * (0.08 + 1.45*v), smoothstep(0.0,0.33,1.0-health));
	float depth = 1.0 - smoothstep(0.07,0.99,d);
	float gleam = exp(-length((p+vec2(0.26,0.31))*vec2(1.0,1.62))*8.0);
	facets *= 0.13 + 0.51*depth;
	facets += sap * life * (0.23*depth + 0.39*smoothstep(0.16,0.74,p.y));
	facets += vec3(1.0,0.97,0.59) * (gleam*1.32 + pow(depth,4.0)*(0.07+0.16*breath));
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
	float cover = smoothstep(0.15,0.79,src.a);
#if defined(STONE_VEIL)
	ALPHA = cover * over_hero * behind * near;
	if (ALPHA < 0.004) {
		discard;
	}
#else
	ALPHA = cover;
#endif
	ALBEDO = TO_SCREEN(ALBEDO);
}
