shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// The ground a skill's painted pieces stand in (skill_bed.gd): frost, broken soil, mossy earth, void tar, an ink pool.
// The pattern is read in world space, so the patches of neighbouring pieces grow into one surface without a seam.
// Instance data: x = what it is made of, y = how far it has spread, z = how much has gone, w = how strongly it covers; colour alpha = the
// light still coming off the skill.
uniform sampler2D lattice : filter_linear, repeat_enable;
varying flat vec4 fx;
varying flat vec4 hue;
varying vec2 ground;
// 0 for the patch under one piece, 1 for a field that covers a tower's whole reach.
varying flat float field;

void vertex() {
	fx = INSTANCE_CUSTOM;
	hue = COLOR;
	field = smoothstep(2.4, 4.0, length(MODEL_MATRIX[0].xyz));
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float n(vec2 p) {
	vec2 b = fract(p);
	return textureLod(lattice, (floor(p) + b * b * (3.0 - 2.0 * b) + 0.5) / 256.0, 0.0).r;
}

vec2 spot(vec2 cell) {
	return textureLod(lattice, (cell + 0.5) / 256.0, 0.0).rg;
}

// Distance to the nearest seam between irregular plates.
float seams(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float a = 9.0;
	float b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			float d = length(c + spot(i + c + 37.0) - f);
			if (d < a) {
				b = a;
				a = d;
			} else if (d < b) {
				b = d;
			}
		}
	}
	return b - a;
}

// Three octaves, each turned against the last, so no direction of the lattice shows.
float mass(vec2 p) {
	const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float v = 0.5 * n(p);
	p = TURN * p * 2.03 + 17.3;
	v += 0.3 * n(p);
	p = TURN * p * 2.11 + 5.7;
	return v + 0.2 * n(p);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float broad = mass(mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * ground * 0.85 + 11.0);
	float fine = mass(ground.yx * 2.9 + 3.0);
	float grain = mass(ground * 7.3 + 29.0);
	int kind = int(fx.x + 0.5);
	float ragged = ((broad - 0.5) * 0.85 + (fine - 0.5) * 0.42) * (1.0 - 0.62 * field);
	float edge = 0.78 * fx.y - 0.95 * fx.z - r + ragged;
	// Seams wander, swell and die out: a few long ones, and short ones only where the ground has given way.
	vec2 bent = ground + (vec2(fine, broad) - 0.5) * vec2(0.9, 1.3);
	float wide = seams(bent * 0.82);
	float thin = seams(bent.yx * 2.1 + 9.0);
	float swell = smoothstep(0.34, 0.62, broad);
	float light = hue.a;
	vec3 rgb;
	float alpha;
	if (kind == 0) {
		// Frost: a clear sheet, whiter where it is thick and along its rim, with a few pale veins.
		float vein = (1.0 - smoothstep(0.0, 0.07, wide)) * 0.8 + (1.0 - smoothstep(0.0, 0.05, thin)) * 0.35 * swell;
		float thick = smoothstep(0.36, 0.68, 0.6 * broad + 0.4 * grain);
		float rim = 1.0 - smoothstep(0.0, 0.2, edge);
		rgb = mix(vec3(0.36, 0.66, 0.88), vec3(0.74, 0.9, 0.99), thick);
		rgb = mix(rgb, vec3(0.95, 0.985, 1.0), clamp(max(vein, rim * 0.75), 0.0, 1.0));
		alpha = smoothstep(0.0, 0.16, edge) * (0.46 + 0.3 * thick + 0.22 * vein);
	} else if (kind == 1) {
		// Broken soil: the long cracks are deep, their lips catch the light, crumbs lie between them.
		float crack = 1.0 - smoothstep(0.01, 0.03 + 0.09 * swell, wide);
		crack = max(crack, (1.0 - smoothstep(0.0, 0.05, thin)) * swell * 0.75);
		float lip = smoothstep(0.03 + 0.09 * swell, 0.13 + 0.09 * swell, wide) * (1.0 - smoothstep(0.15, 0.34, wide));
		rgb = mix(vec3(0.27, 0.18, 0.105), vec3(0.52, 0.385, 0.24), smoothstep(0.3, 0.7, 0.5 * fine + 0.5 * grain));
		rgb = mix(rgb, vec3(0.64, 0.5, 0.33), lip * 0.4);
		rgb = mix(rgb, mix(vec3(0.075, 0.045, 0.03), hue.rgb * 1.5, light * 0.9), crack);
		alpha = smoothstep(0.0, 0.2, edge) * (0.68 + 0.3 * crack);
	} else if (kind == 2) {
		// Mossy earth turned over by the roots.
		rgb = mix(vec3(0.15, 0.125, 0.055), vec3(0.27, 0.34, 0.11), smoothstep(0.36, 0.66, 0.5 * broad + 0.5 * grain));
		rgb += hue.rgb * light * 0.4 * smoothstep(0.5, 0.68, fine);
		alpha = smoothstep(0.0, 0.26, edge) * 0.72;
	} else if (kind == 3) {
		// Void: tar, the skill's light glowing up through a few long cracks.
		float crack = exp(-wide * 20.0) * (0.35 + 0.65 * swell);
		rgb = mix(vec3(0.05, 0.014, 0.095), vec3(0.19, 0.06, 0.31), smoothstep(0.32, 0.68, 0.5 * fine + 0.5 * grain));
		rgb += hue.rgb * crack * (0.55 + 1.2 * light);
		rgb = mix(rgb, hue.rgb * 0.85, (1.0 - smoothstep(0.0, 0.2, edge)) * (0.3 + 0.5 * light));
		alpha = smoothstep(0.0, 0.22, edge) * 0.8;
	} else if (kind == 5) {
		// Water: a clear shallow pool, a net of light drifting over its bed, foam where it runs out over the grass.
		float web = seams(bent * 1.9 + vec2(TIME * 0.3, TIME * -0.22));
		float net = exp(-web * 20.0) * (0.2 + 0.8 * swell);
		float deep = smoothstep(0.0, 0.55, edge);
		float foam = smoothstep(-0.02, 0.05, edge) * (1.0 - smoothstep(0.05, 0.17, edge));
		rgb = mix(mix(hue.rgb, vec3(1.0), 0.3), hue.rgb * vec3(0.4, 0.62, 0.74), deep);
		rgb = mix(rgb, vec3(0.93, 0.99, 1.0), clamp(net * 0.5 + foam * 0.6, 0.0, 1.0));
		alpha = smoothstep(-0.02, 0.06, edge) * (0.42 + 0.2 * net + 0.26 * foam);
	} else {
		// Ink: a wash that has soaked in, dark where it lay thick, its rim a little darker as wet paper dries.
		float soak = smoothstep(-0.02, 0.1, edge);
		float thick = smoothstep(0.3, 0.7, 0.55 * broad + 0.45 * fine);
		float rim = soak * (1.0 - smoothstep(0.08, 0.2, edge));
		rgb = mix(vec3(0.19, 0.185, 0.22), vec3(0.05, 0.047, 0.07), clamp(thick + 0.4 * rim, 0.0, 1.0));
		alpha = soak * (0.34 + 0.42 * thick + 0.12 * rim);
	}
	// A wide field lies in drifts, with the grass showing between them.
	alpha *= mix(1.0, 0.3 + 0.7 * smoothstep(0.32, 0.6, 0.7 * broad + 0.3 * fine), field);
	// The shadow of what stands on it.
	float foot = exp(-r * r * 10.0) * 0.55 * smoothstep(0.3, 1.0, fx.y) * (1.0 - fx.z);
	rgb *= 1.0 - foot;
	rgb += hue.rgb * light * 0.16;
	ALBEDO = pow(max(rgb, vec3(0.0)), vec3(2.2));
	ALPHA = clamp(alpha, 0.0, 1.0) * fx.w * (1.0 - smoothstep(0.88, 1.0, r));
	ALBEDO = TO_SCREEN(ALBEDO);
}
