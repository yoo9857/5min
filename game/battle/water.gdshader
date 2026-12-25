shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

// UV.x = distance along the flow (world units), UV.y = 0 at one bank, 0.5 at the middle, 1 at the other bank.
// Ponds use UV.y = 0.5 at the centre and 1.0 on the rim, so the same depth / foam rules apply.

uniform vec4 shallow_color : source_color = vec4(0.42, 0.82, 0.86, 0.35);
uniform vec4 deep_color : source_color = vec4(0.12, 0.42, 0.78, 0.78);
uniform vec4 foam_color : source_color = vec4(0.96, 1.0, 1.0, 0.95);
uniform vec4 sparkle_color : source_color = vec4(1.0, 1.0, 0.92, 1.0);
uniform float flow_speed = 0.45;
// 물 위의 반짝임: 밤에는 줄인다. 어두운 물에 넓은 빛 얼룩이 그대로면 위장 무늬로 보인다
uniform float glitter = 1.0;
uniform bool pond;
uniform bool glacial = false;
varying vec2 surface;

void vertex() {
	surface = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// Smooth value noise in one fetch (same lattice trick as ground.gdshader: NoiseLattice, set by MapView).
uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return texture(noise_lattice, (i + u + 0.5) / vec2(textureSize(noise_lattice, 0))).r;
}

// Two concentric rings fade before they reach the edge of their patch.
float pond_rings(vec2 p) {
	vec2 patch_uv = p * 0.25;
	vec2 cell = floor(patch_uv);
	float seed = hash(cell);
	vec2 center = 0.33 + 0.34 * vec2(seed, hash(cell + 7.0));
	float cycle = TIME * (0.14 + 0.08 * seed) + seed * 9.0;
	float t = fract(cycle) * 2.7;
	float radius = length(fract(patch_uv) - center);
	float ring = abs(radius - 0.25 * t);
	float echo = abs(radius - 0.25 * t + 0.066);
	float crest = 1.0 - smoothstep(0.001, 0.012, min(ring, echo * 1.65));
	return crest * smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.34, 1.0, t));
}

// Difference between the two closest floes. Fixed world coordinates keep
// the ice locked to the shore while the open channel still flows.
vec2 frozen_lake(vec2 p) {
	vec2 closest = vec2(9.0);
	float tone = 0.0;
	for (int y=-1; y<=1; y++) {
		for (int x=-1; x<=1; x++) {
			vec2 offset = vec2(float(x),float(y));
			vec2 cell = floor(p)+offset;
			vec2 site = vec2(hash(cell),hash(cell+17.73));
			vec2 v = offset+0.19+0.62*site-fract(p);
			float d = dot(v,v);
			if (d<closest.x) { tone = site.x; }
			closest = vec2(min(d,closest.x),min(closest.y,max(d,closest.x)));
		}
	}
	return vec2(closest.y-closest.x,tone);
}

void fragment() {
	// The shore and bed are fixed to the terrain. Only the surface drifts.
	vec2 p = pond ? surface : vec2(UV.x, UV.y * 4.0);
	float span = abs(UV.y - 0.5) * 2.0;
	float bed = noise(surface * 0.66);
	float gravel = noise(surface * 3.58 + 1.2 * bed);
	// Each bank recedes differently. Shoals stay attached to the bed as waves pass over them.
	float inset = pond ? 0.015 + 0.036 * bed : max(0.012, 0.128 + 0.38 * (bed - 0.5) + 0.105 * (gravel - 0.5));
	float bank = span + inset * smoothstep(0.37, 0.93, span);
	float speed = pond ? 0.058 : flow_speed;
	vec2 current = p - vec2(TIME * speed, 0.0);
	float swell = noise(current * vec2(0.95,1.38) + 0.68 * bed) - 0.5;
	vec2 bend = vec2(swell, 0.45 * swell + 0.19 * bed);
	float ripple = noise((current + bend) * vec2(1.46,4.15) + vec2(TIME * 0.071,0.0));
	float chop = noise(surface * vec2(1.93,7.11) + vec2(0.36 * ripple, 0.4 * TIME + 1.4 * swell));
	float depth = 1.0 - smoothstep(0.14, 1.0, bank + 0.18 * (bed - 0.5) + 0.072 * swell);
	vec4 c = mix(LINEAR4(shallow_color),LINEAR4(deep_color),clamp(0.13 + depth * 0.83 + 0.17 * swell,0.0,1.0));

	// A broken reflection of the canopy on the banks, with sky showing through between leaves.
	vec2 sky_uv = vec2(dot(surface,vec2(0.74,-0.67)),dot(surface,vec2(0.47,0.51)));
	float breeze = sin(TIME * 0.84 + surface.x * 0.57 + surface.y * 0.31);
	float branches = noise(sky_uv * 0.42 + 0.12);
	vec2 leaves = sky_uv + vec2(0.073,-0.023) * breeze;
	float gaps = 0.66 * branches + 0.34 * noise(leaves * 1.57 + branches * 0.8 + vec2(swell * 0.14,ripple * 0.17 + 0.076 * chop));
	float canopy = 1.0 - smoothstep(0.31,0.65,gaps - 0.14 * (bank - 0.42));
	float light_pool = 1.0 - canopy;
	float shallow = smoothstep(0.53, 0.97, bank);
	c.rgb *= mix(vec3(1.02,1.04,1.0),vec3(0.47,0.61,0.74),mix(0.55,canopy,min(1.0,0.3 + 0.7 * glitter)));
	c.rgb *= (0.85 + 0.26 * bed + 0.14 * ripple) * (1.0 - 0.39 * shallow);
	c.rgb += shallow * (0.013 + 0.063 * gravel) * vec3(1.0,0.76,0.44);

	// Keep the current curving with the channel, while sun glitter lies across it.
	float crest = smoothstep(0.63,0.79,ripple) * (1.0 - smoothstep(0.53,0.88,chop));
	float gleam = smoothstep(0.59,0.83,chop) * (0.25 + 0.75 * ripple);
	float sheen = (crest * (pond ? 0.043 : 0.11) + gleam * 0.18) * (1.0 - shallow) * glitter;
	float spark = smoothstep(0.81,0.93,chop) * smoothstep(0.60,0.77,ripple);
	if (pond) {
		sheen += pond_rings(surface) * 0.38;
	}
	c.rgb = mix(c.rgb, LINEAR4(sparkle_color).rgb, min(1.0, sheen + spark * 0.85) * (0.29 + 0.71 * light_pool));

	// A dark lip beneath a broken line of foam, never a continuous bright rim.
	float lip = 0.868 + 0.056 * (gravel - 0.5) + 0.035 * swell;
	float delta = bank - lip;
	float wet = 1.0 - smoothstep(0.013,0.085,abs(delta - 0.053));
	float foam = (1.0 - smoothstep(0.004,0.029,abs(delta))) * smoothstep(0.39,0.70,ripple);
	c.rgb *= 1.0 - wet * 0.43;
	c = mix(c,LINEAR4(foam_color),foam * (pond ? 0.42 : 0.65) * (1.0 - 0.46 * canopy));
	if (glacial) {
		// Stationary ice floes along the banks. Keep the main current visible.
		float flaw = noise(surface * vec2(0.91, 1.41)) * 0.24 + 0.76 * noise(surface * 0.47);
		vec2 floe = frozen_lake(surface*vec2(0.46,0.56)+0.044*gravel);
		float fissure = 1.0-smoothstep(0.001,0.029,floe.x);
		float crust = smoothstep(0.44,0.84,bank + 0.46*(flaw-0.5) + (pond ? 0.70 : 0.0));
		vec3 ice = mix(vec3(0.012,0.14,0.41),vec3(0.42,0.89,1.0),0.52*flaw+0.34*floe.y+0.14*bank);
		ice *= 0.52+0.32*light_pool+0.24*smoothstep(0.013,0.18,floe.x);
		c.rgb = mix(c.rgb,ice+vec3(0.27,0.48,0.60)*fissure*flaw,crust*0.94);
		c.a = mix(c.a,0.95,crust);
	}
	ALBEDO = c.rgb;
	ALPHA = c.a * (1.0 - smoothstep(0.815,1.0,bank));
	if (pond) {
		ALPHA *= smoothstep(0.62, 0.90, UV2.x);
	}
	ALBEDO = TO_SCREEN(ALBEDO);
}
