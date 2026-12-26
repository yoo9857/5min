shader_type spatial;
render_mode cull_back, unshaded;
#include "res://core/screen_color.gdshaderinc"

// Battle ground, terrain-splat style (how big mobile/console games do it): no single painted picture.
// - splat_a / splat_b: per-map blend weights of 8 tileable materials (baked from the map json by tools/art/map_guide.py).
// - each material is sampled with an anti-tiling trick (two offset samples blended by a large-scale noise) so repeats never show.
// - materials meet by HEIGHT blending (the brighter/taller detail wins at the border), and the border itself is warped
//   with noise, so roads get ragged grassy edges instead of soft smears.
// - decals (puddles, pebbles, leaves...) are placed procedurally on a jittered grid, one per cell at most, only where their
//   material group dominates. Stamps (plaza, ford, cave) are drawn once at map coordinates.
// - steep hills expose mossy stone, while the edges of the river fade into damp sand.
// Without a splat (has_splat = false) the ground is flat base_color (fallback when art is missing).
//
// This shader fills most of the screen and is most of the battle's GPU time on phones (docs/PERFORMANCE.md §4, Galaxy S20+).
// Measured there, one change at a time (tools/verify/android_perf.py lab --variants): lighting it here instead of in Godot's
// light pass saves ~3 ms (scene_light below: Godot's Burley diffuse for the scene sun + ambient, the scene_* globals that
// Battle sets; fog and tonemap still come from the scene). Value noise reads the NoiseLattice texture instead of hashing four
// corners. Things that looked costly on a PC but did not help or got slower on the phone: textureLod instead of textureGrad,
// no anisotropic filtering, fract hashes instead of sin, mediump. Measure on the phone before changing the rest.
// Code that only some places need still costs everywhere on the phone (registers for the worst path), so MapView splits the
// ground into chunks and gives each chunk a copy compiled without what it cannot show: GROUND_NO_HILLS where no point is
// high enough for the outcrop, GROUND_NO_STAMPS where no stamp reaches. Keep those parts inside their #ifndef blocks.
//
// GROUND_LITE is the version for old phones that cannot hold even the lowered frame rate (RenderScale.light): the same maps,
// materials, colours and light with about a third of the texture reads - no decals, no second anti-tiling sample, one octave
// of noise instead of three, no outcrop on the hills, coarser leaf shade. Its average colour must stay that of the full one
// (A/B numbers in docs/PERFORMANCE.md, 2026-12-23).

#define LAYERS 8
#define MAX_STAMPS 8
#ifdef GROUND_LITE
#define LAYER_FILTER filter_linear_mipmap
#else
#define LAYER_FILTER filter_linear_mipmap_anisotropic
#endif

uniform bool has_splat = false;
uniform vec4 base_color : source_color = vec4(0.36, 0.62, 0.32, 1.0);
uniform sampler2D splat_a : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D splat_b : hint_default_black, filter_linear, repeat_disable;
uniform vec4 splat_rect = vec4(-48.0, -64.0, 96.0, 128.0);
uniform int outside_layer = 4;

uniform sampler2D layer_0 : source_color, LAYER_FILTER, repeat_enable;
uniform sampler2D layer_1 : source_color, LAYER_FILTER, repeat_enable;
uniform sampler2D layer_2 : source_color, LAYER_FILTER, repeat_enable;
uniform sampler2D layer_3 : source_color, LAYER_FILTER, repeat_enable;
uniform sampler2D layer_4 : source_color, LAYER_FILTER, repeat_enable;
uniform sampler2D layer_5 : source_color, LAYER_FILTER, repeat_enable;
uniform sampler2D layer_6 : source_color, LAYER_FILTER, repeat_enable;
uniform sampler2D layer_7 : source_color, LAYER_FILTER, repeat_enable;
uniform float layer_tile[LAYERS];
uniform float layer_height[LAYERS];
uniform float layer_saturation[LAYERS];
uniform vec3 layer_tint[LAYERS];

uniform float blend_depth = 0.22;
uniform float edge_warp = 0.55;
uniform float macro_strength = 0.14;
uniform float bump_strength = 0.35;
uniform vec4 meadow : source_color = vec4(0.5, 0.74, 0.34, 1.0);
// 둘째 풀빛: 넓은 얼룩으로 섞여 들판이 한 색 필터처럼 보이지 않는다 (없으면 meadow 와 같다)
uniform vec4 meadow_two : source_color = vec4(0.5, 0.74, 0.34, 1.0);
uniform vec4 trail : source_color = vec4(0.84, 0.7, 0.5, 1.0);

uniform sampler2D decal_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_decals = false;
uniform vec2 patch_offset;
uniform vec2 decal_grid = vec2(4.0, 2.0);
// per group (road, meadow, forest): x = cell size, y = chance, z = decal size, w = frame count
uniform vec4 decal_road = vec4(3.0, 0.0, 1.0, 0.0);
uniform vec4 decal_meadow = vec4(3.5, 0.0, 1.0, 0.0);
uniform vec4 decal_forest = vec4(3.0, 0.0, 1.0, 0.0);
uniform vec4 decal_road_frames = vec4(-1.0);
uniform vec4 decal_meadow_frames = vec4(-1.0);
uniform vec4 decal_forest_frames = vec4(-1.0);

uniform sampler2D stamp_0 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stamp_1 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stamp_2 : source_color, filter_linear_mipmap, repeat_disable;
// x, z = centre, y = half size (world), w = which stamp texture (0..2)
uniform vec4 stamps[MAX_STAMPS];
uniform int stamp_count = 0;

// value-noise lattice (one random value per cell, NoiseLattice) — read by noise()
uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;

uniform vec4 soil_dark : source_color = vec4(0.36, 0.25, 0.16, 1.0);
uniform vec4 soil_light : source_color = vec4(0.62, 0.47, 0.31, 1.0);
uniform float soil_start = 0.1;
uniform float soil_full = 0.3;
uniform float soil_amount = 0.6;

global uniform vec3 scene_sun_dir;
global uniform vec3 scene_sun_light;
global uniform vec3 scene_ambient;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Adjacent noise cells must give their shared corners exactly the same value.
float corner(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// Smooth value noise in one fetch: the lattice values live in noise_lattice (NoiseLattice, set by MapView). Bending the
// fraction with the Hermite curve before the hardware's linear filter gives the same noise as hashing the four corners and
// blending them; the hashed version was about half of this shader's GPU time (docs/PERFORMANCE.md).
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return texture(noise_lattice, (i + u + 0.5) / vec2(textureSize(noise_lattice, 0))).r;
}

float fbm(vec2 p) {
#ifdef GROUND_LITE
	// one octave, squeezed to the spread the three octaves have together
	return mix(0.5, noise(p), 0.62);
#else
	return noise(p) * 0.5 + noise(p * 2.07 + 3.1) * 0.3 + noise(p * 4.3 + 7.7) * 0.2;
#endif
}

// Godot's Burley diffuse at roughness 1 for the scene sun, plus ambient: what its light pass gave this material
// (the specular at SPECULAR 0.1 is under 0.2 % and left out). Checked against the lit version with tools/verify/ground_ab.
vec3 scene_light(vec3 n, vec3 v) {
	vec3 l = scene_sun_dir;
	float ndl = max(dot(n, l), 0.0);
	float ndv = max(dot(n, v), 1e-4);
	float ldh = max(dot(l, normalize(l + v)), 0.0);
	float fd90 = 2.0 * ldh * ldh - 0.5;
	float mv = 1.0 - ndv;
	float ml = 1.0 - ndl;
	return scene_ambient + scene_sun_light * (ndl * (1.0 + fd90 * (mv * mv * mv * mv * mv)) * (1.0 + fd90 * (ml * ml * ml * ml * ml)));
}

float luma(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

#ifndef GROUND_LITE
// Tilt the projection down the face of the hill. The two closest stone
// centres give both the local facing and the gap between neighbouring slabs.
// Only raised terrain pays for this search, with no atlas or extra samples.
vec3 outcrop(vec3 turf, vec2 p, float rise, float slope, float coarse, float fine, float day) {
	vec2 q = vec2(p.x + 0.23 * p.y, p.y - 0.67 * rise - 0.19 * p.x);
	q = q * vec2(0.52, 0.94) + vec2(coarse * 0.71, fine * 0.16 + coarse * 0.55);
	vec2 tile = floor(q);
	vec2 local = fract(q);
	float first = 8.0;
	float second = 8.0;
	vec2 face = vec2(0.0);
	float tone = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 off = vec2(float(i), float(j));
			float seed = corner(tile + off);
			vec2 d = local - off - 0.17 - 0.66 * vec2(seed, fract(seed * 17.73));
			float dist = dot(d, d);
			second = min(second, max(first, dist));
			if (dist < first) {
				first = dist;
				face = d;
				tone = seed;
			}
		}
	}
	float seam = second - first;
	float ridge = dot(face, vec2(-0.51, -0.83));
	float sunward = smoothstep(-0.24, 0.48, ridge + (fine - 0.5) * 0.16);
	float value = 0.11 + tone * 0.22 + fine * 0.14 + sunward * 0.48;
	vec3 stone = mix(LINEAR4(soil_dark).rgb * vec3(0.47, 1.16, 2.72), LINEAR4(soil_light).rgb * vec3(0.77, 1.31, 2.13), value);
	stone *= mix(vec3(0.24, 0.32, 0.56), vec3(1.0), day);
	stone *= (0.65 + 0.35 * smoothstep(0.012, 0.17, seam)) * (0.82 + 0.38*fine);
	stone *= 1.0 + 0.23 * sunward * (1.0 - smoothstep(0.11, 0.23, seam));

	// Moss grows over upper ledges and in broken patches at the foot.
	float ledge = smoothstep(soil_start * 0.65, soil_full, slope);
	float rock = max(ledge, smoothstep(0.85, 1.85, rise) * 0.84);
	float patches = noise(p*vec2(0.78,1.03)+coarse*1.23);
	float moss = smoothstep(0.42,0.73,patches*0.51+fine*0.44+0.16*sunward);
	vec3 green = mix(turf,LINEAR4(meadow).rgb*vec3(0.46,0.41,0.36),0.35);
	stone = mix(stone,green,0.88*moss);
	float base = smoothstep(0.41, 1.13, rise + (coarse - 0.5) * 0.64 + (fine - 0.5) * 0.38);
	float strength = smoothstep(0.50, 0.73, rise) * base * smoothstep(0.04, 0.79, rock);
	float breakage = patches*0.54+coarse*0.26+fine*0.28+0.06*sunward;
	float exposed = (1.0-smoothstep(0.39,0.64,breakage)) * (0.33+0.67*ledge);
	return mix(turf,stone,strength*exposed);
}

// Inigo Quilez "texture repetition" (technique 3): pick two random offsets from a slow noise and blend them.
vec3 notile(sampler2D s, vec2 uv, vec2 gx, vec2 gy, float k) {
	float l = k * 8.0;
	float f = fract(l);
	float ia = floor(l);
	vec2 offa = sin(vec2(3.0, 7.0) * ia);
	vec2 offb = sin(vec2(3.0, 7.0) * (ia + 1.0));
	vec3 ca = LINEAR4(textureGrad(s, uv + offa, gx, gy)).rgb;
	vec3 cb = LINEAR4(textureGrad(s, uv + offb, gx, gy)).rgb;
	return mix(ca, cb, smoothstep(0.2, 0.8, f - 0.1 * dot(ca - cb, vec3(1.0))));
}

// One decal per grid cell at most, fully inside its cell, random frame / size / rotation. Returns premultiplied-ready rgba.
vec4 decal(vec2 p, vec2 dpdx, vec2 dpdy, vec4 g, vec4 frames, float seed) {
	if (g.w < 0.5) {
		return vec4(0.0);
	}
	vec2 cell = floor(p / g.x);
	if (hash(cell + seed) > g.y) {
		return vec4(0.0);
	}
	float pick = hash(cell + seed + 13.7);
	int slot = min(int(pick * g.w), 3);
	float frame = frames[slot];
	float size = min(g.z * mix(0.64, 1.06, hash(cell + seed + 31.1)), g.x);
	vec2 jitter = vec2(hash(cell + seed + 57.3), hash(cell + seed + 71.9)) - 0.5;
	vec2 center = (cell + 0.5) * g.x + jitter * (g.x - size);
	float a = hash(cell + seed + 91.7) * 6.2831853;
	mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec2 luv = rot * (p - center) / size + 0.5;
	if (luv.x < 0.0 || luv.y < 0.0 || luv.x > 1.0 || luv.y > 1.0) {
		return vec4(0.0);
	}
	vec2 cell_uv = 1.0 / decal_grid;
	vec2 fxy = vec2(mod(frame, decal_grid.x), floor(frame / decal_grid.x));
	vec2 auv = (fxy + clamp(luv, 0.004, 0.996)) * cell_uv;
	return LINEAR4(textureGrad(decal_atlas, auv, rot * dpdx / size * cell_uv, rot * dpdy / size * cell_uv));
}

#endif

#ifdef GROUND_LITE
// Without arrays: the fourth power of height + weight lets the taller detail win the border much like the full version's cut.
#define SAMPLE_LAYER(I, TEX, W) if (W > 0.05) { vec3 t = LINEAR4(textureGrad(TEX, q / layer_tile[I], dqdx / layer_tile[I], dqdy / layer_tile[I])).rgb; float th = luma(t) + layer_height[I]; float b = max(th * 0.5 + W, 0.0); b *= b; b *= b; sum += mix(vec3(luma(t)), t, layer_saturation[I]) * layer_tint[I] * b; hsum += th * b; total += b; }
#else
#define SAMPLE_LAYER(I, TEX) if (w[I] > 0.002) { vec2 uv = q / layer_tile[I]; vec3 c = notile(TEX, uv, dqdx / layer_tile[I], dqdy / layer_tile[I], k); col[I] = mix(vec3(luma(c)), c, layer_saturation[I]) * layer_tint[I]; hgt[I] = luma(c) + layer_height[I]; }
#endif

#ifdef GROUND_PASS
#include "res://game/battle/pass_paving.gdshaderinc"
#endif

#ifdef GROUND_COURT
#include "res://game/battle/court_ground.gdshaderinc"
#endif

// 비탈: 위에서 내려찍은 그림은 경사에서 길게 늘어나 결처럼 번진다. 기운 면은 옆에서 찍는다 (한 번 읽는 값은 그대로, 전쟁터에서만)
uniform bool drape = false;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef GROUND_COURT
	ALBEDO = court_ground(world_pos, world_normal, normalize(CAMERA_POSITION_WORLD - world_pos));
	ALBEDO = TO_SCREEN(ALBEDO);
#else
	vec2 p = world_pos.xz;
	vec3 wdx = dFdx(world_pos);
	vec3 wdy = dFdy(world_pos);
	vec2 dpdx = wdx.xz;
	vec2 dpdy = wdy.xz;
	// Keep the brushwork still as the camera pans. Different woods get different
	// patches even where the authored roads have matching junctions.
	vec2 wood = p + patch_offset * vec2(2.31, 1.73);
	float coarse = fbm(wood * 0.31);
	float fine = fbm(wood * 3.2);
	float grove = noise(wood * 0.108);
	vec2 q = p;
	vec2 dqdx = dpdx;
	vec2 dqdy = dpdy;
	if (drape) {
		vec3 lean = abs(world_normal);
		if (max(lean.x, lean.z) > lean.y * 0.78 + 0.24 * (fine - 0.5)) {
			bool east = lean.x > lean.z + 0.3 * (coarse - 0.5);
			q = east ? world_pos.zy : world_pos.xy;
			dqdx = east ? wdx.zy : wdx.xy;
			dqdy = east ? wdy.zy : wdy.xy;
		}
	}
	float day = smoothstep(0.10, 0.51, max(LINEAR4(meadow).g, LINEAR4(meadow).r));
	float spring = smoothstep(0.04, 0.31, LINEAR4(meadow).g - max(LINEAR4(meadow).r, LINEAR4(meadow).b));
	vec3 c = LINEAR4(base_color).rgb;
	float h = 0.5;
	float road_w = 0.0;
	float meadow_w = 1.0;
	float forest_w = 0.0;
	float paving = 0.0;

	if (has_splat) {
#ifndef GROUND_LITE
		float w[LAYERS];
		vec3 col[LAYERS];
		float hgt[LAYERS];
#endif
		// The broad shoulder, tufts and individual grassy bites operate at
		// separate scales. The centre of the trail stays open.
#ifdef GROUND_LITE
		vec2 warp = (vec2(noise(wood * 1.25), fine) - 0.5) * 1.2 * edge_warp;
#else
		vec2 tufts = vec2(noise(wood * 1.25), noise(wood * 1.25 + 17.3));
		vec2 fringe = vec2(noise(wood * 5.1), noise(wood * 5.1 + 9.1));
		vec2 warp = (tufts - 0.5 + (fringe - 0.5) * 0.35 + (vec2(coarse, fine) - 0.5) * 0.49) * edge_warp;
#endif
		vec2 suv = (p + warp - splat_rect.xy) / splat_rect.zw;
		bool inside = suv.x >= 0.0 && suv.y >= 0.0 && suv.x <= 1.0 && suv.y <= 1.0;
		vec4 sa = texture(splat_a, suv);
		vec4 sb = texture(splat_b, suv);
		if (drape) {
			// 전쟁터: 관문 밖으로 나간 길이 그린 땅의 끝에서 네모나게 잘리지 않고 흙에 묻힌다
			vec2 rim = min(suv, 1.0 - suv) * splat_rect.zw;
			float kept = smoothstep(0.3, 3.6, min(rim.x, rim.y) + 1.6 * (coarse - 0.5));
			sa = mix(vec4(float(outside_layer == 0), float(outside_layer == 1), float(outside_layer == 2), float(outside_layer == 3)), sa, kept);
			sb = mix(vec4(float(outside_layer == 4), float(outside_layer == 5), float(outside_layer == 6), float(outside_layer == 7)), sb, kept);
		}
#ifdef GROUND_LITE
		if (!inside) {
			sa = vec4(float(outside_layer == 0), float(outside_layer == 1), float(outside_layer == 2), float(outside_layer == 3));
			sb = vec4(float(outside_layer == 4), float(outside_layer == 5), float(outside_layer == 6), float(outside_layer == 7));
		}
		vec3 sum = vec3(0.0);
		float total = 0.0;
		float hsum = 0.0;
		SAMPLE_LAYER(0, layer_0, sa.r)
		SAMPLE_LAYER(1, layer_1, sa.g)
		SAMPLE_LAYER(2, layer_2, sa.b)
		SAMPLE_LAYER(3, layer_3, sa.a)
		SAMPLE_LAYER(4, layer_4, sb.r)
		SAMPLE_LAYER(5, layer_5, sb.g)
		SAMPLE_LAYER(6, layer_6, sb.b)
		SAMPLE_LAYER(7, layer_7, sb.a)
		c = sum / max(total, 1e-4);
		h = hsum / max(total, 1e-4);
		road_w = min(1.0, sb.g + sb.b);
		forest_w = sb.r;
		meadow_w = dot(sa, vec4(1.0));
#else
		for (int i = 0; i < LAYERS; i++) {
			w[i] = 0.0;
			col[i] = vec3(0.0);
			hgt[i] = 0.0;
		}
		if (inside) {
			w[0] = sa.r; w[1] = sa.g; w[2] = sa.b; w[3] = sa.a;
			w[4] = sb.r; w[5] = sb.g; w[6] = sb.b; w[7] = sb.a;
		} else {
			w[clamp(outside_layer, 0, LAYERS - 1)] = 1.0;
		}
		float k = grove;
		SAMPLE_LAYER(0, layer_0)
		SAMPLE_LAYER(1, layer_1)
		SAMPLE_LAYER(2, layer_2)
		SAMPLE_LAYER(3, layer_3)
		SAMPLE_LAYER(4, layer_4)
		SAMPLE_LAYER(5, layer_5)
		SAMPLE_LAYER(6, layer_6)
		SAMPLE_LAYER(7, layer_7)
		float top = -10.0;
		for (int i = 0; i < LAYERS; i++) {
			if (w[i] > 0.002) {
				top = max(top, hgt[i] * 0.5 + w[i]);
			}
		}
		top -= blend_depth;
		vec3 sum = vec3(0.0);
		float total = 0.0;
		float hsum = 0.0;
		for (int i = 0; i < LAYERS; i++) {
			float b = w[i] > 0.002 ? max(hgt[i] * 0.5 + w[i] - top, 0.0) : 0.0;
			sum += col[i] * b;
			hsum += hgt[i] * b;
			total += b;
		}
		c = sum / max(total, 1e-4);
		h = hsum / max(total, 1e-4);
		road_w = min(1.0, w[5] + w[6]);
		forest_w = w[4];
		meadow_w = w[0] + w[1] + w[2] + w[3];
#endif

		// Keep the brushwork of each albedo. Map grass and paths separately so the
		// lane stays legible in deep shade and across the change to autumn leaves.
		float value = luma(c);
		vec3 grass = mix(LINEAR4(meadow).rgb, LINEAR4(meadow_two).rgb, smoothstep(0.40, 0.66, grove * 0.62 + coarse * 0.38 + (fine - 0.5) * 0.16)) * (value * 3.41);
		float warmth = smoothstep(0.17, 0.85, coarse * 0.67 + grove * 0.33);
		grass *= mix(vec3(0.60, 0.86, 1.35), vec3(1.17, 1.08, 0.78), warmth);
		grass *= mix(vec3(1.0), vec3(0.79, 0.92, 1.24), spring);
		// Height-blended blades should keep their colour into the worn verge.
		float verge = road_w * (1.0 - road_w) * 4.0;
		float bites = (fine - 0.5) * 0.61 + (h - 0.27) * 0.22;
		float turf = smoothstep(0.04, 0.94, meadow_w + forest_w + verge * bites);
		c = mix(c, grass, 0.90 * turf);
		vec3 dust = LINEAR4(trail).rgb * (value * 3.31);
		float shoulder = smoothstep(0.21, 0.55, road_w) * (1.0 - smoothstep(0.62, 0.98, road_w));
		dust *= mix(vec3(1.0), vec3(0.73, 0.62, 0.53), shoulder * (0.88 + 0.24 * fine));
		c = mix(c, dust, 0.80 * smoothstep(0.06, 0.96, road_w - verge * bites));
		c *= 1.0 - verge * (0.12 + 0.23 * (1.0 - fine));
		c *= 1.0 - 0.12 * forest_w;

#ifndef GROUND_LITE
		if (has_decals) {
			if (road_w > 0.5) {
				vec4 d = decal(wood, dpdx, dpdy, decal_road, decal_road_frames, 1.0);
				c = mix(c, d.rgb, d.a * 0.58 * smoothstep(0.5, 0.8, road_w));
			}
			if (meadow_w > 0.5) {
				vec4 d = decal(wood, dpdx, dpdy, decal_meadow, decal_meadow_frames, 2.0);
				c = mix(c, d.rgb, d.a * 0.82 * smoothstep(0.5, 0.8, meadow_w));
			}
			if (forest_w > 0.5) {
				vec4 d = decal(wood, dpdx, dpdy, decal_forest, decal_forest_frames, 3.0);
				c = mix(c, d.rgb, d.a * smoothstep(0.5, 0.8, forest_w));
			}
		}
#endif
#ifndef GROUND_NO_STAMPS
		for (int i = 0; i < MAX_STAMPS; i++) {
			if (i >= stamp_count) {
				break;
			}
			vec4 s = stamps[i];
			vec2 suv2 = (p - s.xz) / (s.y * 2.0) + 0.5;
			if (suv2.x > 0.0 && suv2.y > 0.0 && suv2.x < 1.0 && suv2.y < 1.0) {
				vec2 gx = dpdx / (s.y * 2.0);
				vec2 gy = dpdy / (s.y * 2.0);
				vec4 t = s.w < 0.5 ? LINEAR4(textureGrad(stamp_0, suv2, gx, gy)) : (s.w < 1.5 ? LINEAR4(textureGrad(stamp_1, suv2, gx, gy)) : LINEAR4(textureGrad(stamp_2, suv2, gx, gy)));
				c = mix(c, t.rgb, t.a);
				h = mix(h, luma(t.rgb), t.a);
				paving = max(paving, t.a);
			}
		}
#endif
		c *= 1.0 + (coarse - 0.5) * macro_strength * mix(2.32, 1.28, road_w);
	} else {
		c *= 1.0 + (fine - 0.5) * 0.16 + (coarse - 0.5) * 0.1;
	}

	vec3 n = world_normal;
	vec2 gh = dFdx(h) * dpdx / max(dot(dpdx, dpdx), 1e-6) + dFdy(h) * dpdy / max(dot(dpdy, dpdy), 1e-6);
	n = normalize(n + vec3(-gh.x, 0.0, -gh.y) * bump_strength * 0.05);

	float slope = 1.0 - normalize(world_normal).y;
	float soil = smoothstep(soil_start, soil_full, slope + (fine - 0.5) * 0.25);
	float strata = 0.5 + 0.5 * sin(world_pos.y * 9.0 + coarse * 9.0 + fine * 4.0);
	vec3 soil_col = mix(LINEAR4(soil_dark).rgb, LINEAR4(soil_light).rgb, strata * 0.25 + fine * 0.75);
	c = mix(c, soil_col * (0.8 + 0.4 * h), soil * soil_amount * smoothstep(0.35, 0.65, fine + (h - 0.5) * 0.6));

	float foot = smoothstep(0.02, 0.25, world_pos.y) * (1.0 - smoothstep(0.25, 0.9, world_pos.y));
	c *= 1.0 - foot * 0.12;
#if !defined(GROUND_NO_HILLS) && !defined(GROUND_LITE)
	// The rolling meadow never rises above 0.55 minus the mesh offset of 0.05.
	if (world_pos.y > 0.50) {
		vec3 hill = outcrop(c, wood, world_pos.y, slope, coarse, fine, day);
		float toe = smoothstep(0.07, 0.24, slope) * smoothstep(0.50, 0.67, world_pos.y) * (1.0 - smoothstep(0.67, 1.24, world_pos.y));
		c = mix(c, hill * (1.0 - toe * 0.27), (1.0 - road_w) * (1.0 - paving));
	}
#endif
	// WATER_LEVEL is -0.38. Break up the wet margin without colouring the
	// low meadows or changing the silhouette of the water mesh.
	float shore = world_pos.y + (fine - 0.5) * 0.15 + (coarse - 0.5) * 0.19;
	float sand = (1.0 - smoothstep(-0.34, 0.09, shore)) * (1.0 - smoothstep(-0.13, 0.10, world_pos.y));
	float wet = 1.0 - smoothstep(-0.51, -0.14, shore);
	c = mix(c, LINEAR4(trail).rgb * (0.40 + 0.46 * fine + 0.67 * h), 0.56 * sand * (1.0 - paving));
	c *= mix(vec3(1.0), vec3(0.67, 0.80, 0.91), wet);
	c *= mix(0.9, 1.05, clamp(h, 0.0, 1.0));

#ifdef GROUND_PASS
	// Packed snow follows the baked path. Windblown powder collects on the
	// shoulders. Exposed stone keeps its painted value under the blue glaze.
	float grain = clamp(fine * 0.57 + h * 0.43, 0.0, 1.0);
	float windrow = noise(wood * vec2(0.47, 1.75) + vec2(0.0, 1.9 * coarse));
	float drift = smoothstep(0.22, 0.76, 0.32 * coarse + 0.35 * grain + 0.33 * windrow);
	float rut = smoothstep(0.23, 0.83, road_w + 0.39 * (0.5 - drift) + 0.25 * (0.5 - fine));
	vec3 fresh = mix(vec3(0.32,0.52,0.81), vec3(0.99,1.04,1.08), drift);
	fresh *= mix(vec3(1.0), LINEAR4(meadow).rgb, 0.40 + forest_w * 0.30);
	vec3 ice = mix(LINEAR4(trail).rgb * 0.57, vec3(0.41,0.52,0.66), 0.22 + 0.50 * grain);
	ice *= 0.73 + 0.49 * grain + 0.18 * windrow;
	float stretch = (length(dFdx(UV))+length(dFdy(UV)))/max(length(dpdx)+length(dpdy),0.0001);
	float stable = 1.0-smoothstep(0.25,0.95,abs(stretch-1.0));
	float span = length(dFdx(UV2))+length(dFdy(UV2));
	float junction = span > 1.6*(length(dpdx)+length(dpdy)) ? 8.0 : length(UV2);
	if (road_w > 0.12) {
		float trim = smoothstep(1.24,1.97,junction)*smoothstep(2.8,3.88,length(p));
		ice = pass_road(ice,p,UV,stable*trim,fine,drift,coarse);
	}
	if (junction < 1.92 && pass_style > 0) {
		ice = pass_crossing(ice,UV2,fine);
		rut = max(rut,1.0-smoothstep(1.45,1.87,junction+0.094*(drift-0.5)));
	}
	vec3 powder = mix(fresh, ice, rut);
	powder *= 0.83 + 0.21 * grain + 0.20 * clamp(luma(c),0.0,1.0);
	float rock = max(max(wet, paving), smoothstep(0.11,0.45,slope + 0.14*(0.45-grain)));
	vec3 mineral = vec3(0.05,0.085,0.15) + vec3(0.65,0.88,1.11) * luma(c);
	float cliff = smoothstep(0.19,0.51,slope)*smoothstep(0.22,0.81,world_pos.y);
	float shelf = fract(world_pos.y*1.24 + 0.62*coarse + 0.22*windrow + 0.16*fine);
	float layer = 0.62+0.58*smoothstep(0.04,0.44,shelf) + 0.25*smoothstep(0.78,0.97,shelf);
	vec3 face = mix(vec3(0.033,0.085,0.17),vec3(0.32,0.55,0.73),grain*grain+0.13*windrow);
	mineral = mix(mineral, face*layer, cliff*0.93);
	c = mix(powder, mix(mineral, c, 0.38 * paving), rock);
	c += vec3(0.08,0.12,0.18) * smoothstep(0.74,0.91,fine) * (1.0-rut) * (1.0-rock);
#endif

	// Branches stay rooted. Only the small apertures drift in the wind.
	// Elongate them along the light from the upper left. On a moonlit stage
	// use the same pattern with cooler highlights and much softer shadows.
	vec2 sun = vec2(dot(wood, vec2(0.74, -0.67)), dot(wood, vec2(0.47, 0.51)));
	float breeze = sin(TIME * 0.84 + p.x * 0.57 + p.y * 0.31);
#ifdef GROUND_LITE
	float gaps = noise(sun * 0.42 + 0.24 * coarse + vec2(0.03, -0.01) * breeze) * 0.72 + fine * 0.20 + grove * 0.08;
#else
	float branches = noise(sun * 0.42 + 0.24 * coarse);
	vec2 leaves = sun + vec2(0.073, -0.023) * breeze;
	float canopy = noise(leaves * 1.57 + branches * 0.8);
	float tracery = noise(leaves * 5.15 + 3.7 * coarse);
	float gaps = branches * 0.54 + canopy * 0.28 + tracery * 0.12 + grove * 0.06;
#endif
	float clearing = smoothstep(2.9, 7.7, length(p)) * (1.0 - 0.83 * paving);
	float shade = (1.0 - smoothstep(0.34, 0.64, gaps)) * clearing;
	float sunfleck = smoothstep(0.56, 0.75, gaps) * clearing;
	vec3 tint = mix(vec3(0.66, 0.76, 0.90), vec3(0.35, 0.55, 0.72), day);
	vec3 lit = mix(vec3(0.13, 0.20, 0.30), vec3(0.43, 0.31, 0.11), day);
#ifdef GROUND_PASS
	tint = vec3(0.58,0.73,0.97);
	lit = vec3(0.15,0.105,0.055);
#endif
	c *= mix(vec3(1.0), tint, shade * (1.0 - 0.31 * road_w));
	c *= 1.0 + lit * sunfleck * (1.0 - 0.32 * road_w);
	ALBEDO = c * scene_light(n, normalize(CAMERA_POSITION_WORLD - world_pos));
	ALBEDO = TO_SCREEN(ALBEDO);
#endif
}
