shader_type spatial;
render_mode cull_back;

// Battle ground, terrain-splat style (how big mobile/console games do it): no single painted picture.
// - splat_a / splat_b: per-map blend weights of 8 tileable materials (baked from the map json by tools/art/map_guide.py).
// - each material is sampled with an anti-tiling trick (two offset samples blended by a large-scale noise) so repeats never show.
// - materials meet by HEIGHT blending (the brighter/taller detail wins at the border), and the border itself is warped
//   with noise, so roads get ragged grassy edges instead of soft smears.
// - decals (puddles, pebbles, leaves...) are placed procedurally on a jittered grid, one per cell at most, only where their
//   material group dominates. Stamps (plaza, ford, cave) are drawn once at map coordinates.
// - kept from before: patches of exposed soil on steep hill slopes (broken up by noise, no rings), darker foot of hills, wet darker ground near water.
// Without a splat (has_splat = false) the ground is flat base_color (fallback when art is missing).

#define LAYERS 8
#define MAX_STAMPS 8

uniform bool has_splat = false;
uniform vec4 base_color : source_color = vec4(0.36, 0.62, 0.32, 1.0);
uniform sampler2D splat_a : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D splat_b : hint_default_black, filter_linear, repeat_disable;
uniform vec4 splat_rect = vec4(-48.0, -64.0, 96.0, 128.0);
uniform int outside_layer = 4;

uniform sampler2D layer_0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layer_1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layer_2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layer_3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layer_4 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layer_5 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layer_6 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layer_7 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer_tile[LAYERS];
uniform float layer_height[LAYERS];
uniform float layer_saturation[LAYERS];
uniform vec3 layer_tint[LAYERS];

uniform float blend_depth = 0.22;
uniform float edge_warp = 0.55;
uniform float macro_strength = 0.14;
uniform float bump_strength = 0.35;
uniform vec4 meadow : source_color = vec4(0.5, 0.74, 0.34, 1.0);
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

uniform vec4 soil_dark : source_color = vec4(0.36, 0.25, 0.16, 1.0);
uniform vec4 soil_light : source_color = vec4(0.62, 0.47, 0.31, 1.0);
uniform float soil_start = 0.1;
uniform float soil_full = 0.3;
uniform float soil_amount = 0.6;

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

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(corner(i), corner(i + vec2(1.0, 0.0)), u.x), mix(corner(i + vec2(0.0, 1.0)), corner(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.07 + 3.1) * 0.3 + noise(p * 4.3 + 7.7) * 0.2;
}

float luma(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

// Inigo Quilez "texture repetition" (technique 3): pick two random offsets from a slow noise and blend them.
vec3 notile(sampler2D s, vec2 uv, vec2 gx, vec2 gy, float k) {
	float l = k * 8.0;
	float f = fract(l);
	float ia = floor(l);
	vec2 offa = sin(vec2(3.0, 7.0) * ia);
	vec2 offb = sin(vec2(3.0, 7.0) * (ia + 1.0));
	vec3 ca = textureGrad(s, uv + offa, gx, gy).rgb;
	vec3 cb = textureGrad(s, uv + offb, gx, gy).rgb;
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
	float size = min(g.z * mix(0.75, 1.2, hash(cell + seed + 31.1)), g.x);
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
	return textureGrad(decal_atlas, auv, rot * dpdx / size * cell_uv, rot * dpdy / size * cell_uv);
}

#define SAMPLE_LAYER(I, TEX) if (w[I] > 0.002) { vec2 uv = p / layer_tile[I]; vec3 c = notile(TEX, uv, dpdx / layer_tile[I], dpdy / layer_tile[I], k); col[I] = mix(vec3(luma(c)), c, layer_saturation[I]) * layer_tint[I]; hgt[I] = luma(c) + layer_height[I]; }

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 dpdx = dFdx(p);
	vec2 dpdy = dFdy(p);
	float coarse = fbm(p * 0.35);
	float fine = fbm(p * 3.2);
	vec3 c = base_color.rgb;
	float h = 0.5;
	float road_w = 0.0;
	float meadow_w = 1.0;
	float forest_w = 0.0;

	if (has_splat) {
		float w[LAYERS];
		vec3 col[LAYERS];
		float hgt[LAYERS];
		vec2 warp = (vec2(fbm(p * 0.8), fbm(p * 0.8 + 17.3)) - 0.5) * edge_warp + (vec2(noise(p * 4.0), noise(p * 4.0 + 9.1)) - 0.5) * edge_warp * 0.35;
		vec2 suv = (p + warp - splat_rect.xy) / splat_rect.zw;
		bool inside = suv.x >= 0.0 && suv.y >= 0.0 && suv.x <= 1.0 && suv.y <= 1.0;
		vec4 sa = texture(splat_a, suv);
		vec4 sb = texture(splat_b, suv);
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
		float k = noise(p * 0.11);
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
		road_w = w[5] + w[6];
		forest_w = w[4];
		meadow_w = w[0] + w[1] + w[2] + w[3];

		// Keep the brushwork of each albedo. Map grass and paths separately so the
		// lane stays legible in deep shade and across the change to autumn leaves.
		float value = luma(c);
		vec3 grass = meadow.rgb * (value * 3.55);
		grass *= mix(vec3(0.69, 0.92, 1.08), vec3(1.21, 1.06, 0.77), coarse);
		c = mix(c, grass, 0.88 * min(1.0, meadow_w + forest_w));
		c = mix(c, trail.rgb * (value * 3.45), min(0.8, road_w * 0.82));

		if (has_decals) {
			if (road_w > 0.5) {
				vec4 d = decal(p + patch_offset, dpdx, dpdy, decal_road, decal_road_frames, 1.0);
				c = mix(c, d.rgb, d.a * smoothstep(0.5, 0.8, road_w));
			}
			if (meadow_w > 0.5) {
				vec4 d = decal(p + patch_offset, dpdx, dpdy, decal_meadow, decal_meadow_frames, 2.0);
				c = mix(c, d.rgb, d.a * smoothstep(0.5, 0.8, meadow_w));
			}
			if (forest_w > 0.5) {
				vec4 d = decal(p + patch_offset, dpdx, dpdy, decal_forest, decal_forest_frames, 3.0);
				c = mix(c, d.rgb, d.a * smoothstep(0.5, 0.8, forest_w));
			}
		}
		for (int i = 0; i < MAX_STAMPS; i++) {
			if (i >= stamp_count) {
				break;
			}
			vec4 s = stamps[i];
			vec2 suv2 = (p - s.xz) / (s.y * 2.0) + 0.5;
			if (suv2.x > 0.0 && suv2.y > 0.0 && suv2.x < 1.0 && suv2.y < 1.0) {
				vec2 gx = dpdx / (s.y * 2.0);
				vec2 gy = dpdy / (s.y * 2.0);
				vec4 t = s.w < 0.5 ? textureGrad(stamp_0, suv2, gx, gy) : (s.w < 1.5 ? textureGrad(stamp_1, suv2, gx, gy) : textureGrad(stamp_2, suv2, gx, gy));
				c = mix(c, t.rgb, t.a);
				h = mix(h, luma(t.rgb), t.a);
			}
		}
		c *= 1.0 + (coarse - 0.5) * macro_strength * 2.0;
		c = mix(c, c * vec3(1.04, 1.02, 0.9), smoothstep(0.55, 0.75, fbm(p * 0.05 + 40.0)) * macro_strength * 2.0);
	} else {
		c *= 1.0 + (fine - 0.5) * 0.16 + (coarse - 0.5) * 0.1;
	}

	vec3 n = world_normal;
	vec2 gh = dFdx(h) * dpdx / max(dot(dpdx, dpdx), 1e-6) + dFdy(h) * dpdy / max(dot(dpdy, dpdy), 1e-6);
	n = normalize(n + vec3(-gh.x, 0.0, -gh.y) * bump_strength * 0.05);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float slope = 1.0 - world_normal.y;
	float soil = smoothstep(soil_start, soil_full, slope + (fine - 0.5) * 0.25);
	float strata = 0.5 + 0.5 * sin(world_pos.y * 9.0 + coarse * 9.0 + fine * 4.0);
	vec3 soil_col = mix(soil_dark.rgb, soil_light.rgb, strata * 0.25 + fine * 0.75);
	c = mix(c, soil_col * (0.8 + 0.4 * h), soil * soil_amount * smoothstep(0.35, 0.65, fine + (h - 0.5) * 0.6));

	float foot = smoothstep(0.02, 0.25, world_pos.y) * (1.0 - smoothstep(0.25, 0.9, world_pos.y));
	c *= 1.0 - foot * 0.12;
	float wet = 1.0 - smoothstep(-0.35, -0.05, world_pos.y);
	c = mix(c, c * vec3(0.72, 0.68, 0.6), wet * 0.6);
	c *= mix(0.9, 1.05, clamp(h, 0.0, 1.0));

	// Canopy shadows travel more slowly than the little patches of light on leaves.
	vec2 sun = p * vec2(0.24, 0.36) + vec2(0.025, 0.012) * TIME;
	float canopy = noise(sun + vec2(0.24 * coarse, 0.12 * sin(TIME * 0.64 + p.x)));
	float shade = smoothstep(0.35, 0.65, canopy + 0.24 * (fine - 0.5));
	float clearing = smoothstep(2.5, 7.0, length(p));
	c *= mix(vec3(1.04, 1.02, 0.97), vec3(0.51, 0.65, 0.78), shade * clearing * (1.0 - 0.44 * road_w));
	float edge = 4.0 * road_w * (1.0 - road_w);
	c *= 1.0 - 0.17 * clamp(edge, 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
