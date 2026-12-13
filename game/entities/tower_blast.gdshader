shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// mode: 0 = muzzle shockwave & starburst, 1 = flying iron cannonball + fire tail,
//       2 = storybook explosion impact flash, 3 = ground shockwave & scorch crater,
//       4 = fluffy cartoon arc trail smoke puff, 5 = danjeon gather suction vortex,
//       6 = high-speed ballista arrow + wind ribbon, 7 = ground elemental pulse (ice/heal),
//       8 = directional launch whoosh vortex
uniform int mode = 0;
uniform float progress = 0.0;
uniform float angle = 0.0;
uniform float seed = 0.0;
uniform float pull = 0.9;
uniform bool critical = false;
uniform vec4 tint : source_color = vec4(1.0, 0.56, 0.18, 1.0);

void vertex() {
	if (mode == 3 || mode == 7) {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	} else {
		vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		vec3 pos = center - normalize(center) * pull + vec3(VERTEX.x * sx, VERTEX.y * sy, 0.0);
		POSITION = PROJECTION_MATRIX * vec4(pos, 1.0);
	}
}

vec2 rot2(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x + s * v.y, -s * v.x + c * v.y);
}

float hash1(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Flip y so +y points upward in screen space on billboard quads
	vec2 q = vec2(p.x, -p.y);
	float t = clamp(progress, 0.0, 1.0);
	vec3 ink_dark = vec3(0.16, 0.09, 0.07);
	vec3 hot_white = vec3(1.0, 0.98, 0.86);
	vec3 bright_gold = vec3(1.0, 0.80, 0.24);
	vec3 blaze_orange = mix(vec3(1.0, 0.42, 0.09), tint.rgb, 0.22);
	vec3 deep_red = vec3(0.76, 0.16, 0.06);
	vec3 smoke_cream = vec3(0.92, 0.87, 0.78);
	vec3 smoke_grey = vec3(0.45, 0.42, 0.41);

	vec3 col = hot_white;
	float alpha = 0.0;

	if (mode == 0) {
		// Muzzle shockwave ring + directional blast starburst
		vec2 dir_p = rot2(q, angle);
		float r = length(dir_p);
		float a = atan(dir_p.y, dir_p.x);

		// Directional elliptical pressure ring ahead of muzzle
		vec2 ring_p = vec2((dir_p.x - 0.14 * t) * 1.45, dir_p.y);
		float rr = length(ring_p);
		float ring_rad = mix(0.18, 0.92, 1.0 - pow(1.0 - t, 2.2));
		float ring_w = mix(0.11, 0.025, t);
		float ring_d = abs(rr - ring_rad);
		float ring_core = 1.0 - smoothstep(ring_w * 0.35, ring_w, ring_d);
		float ring_glow = 1.0 - smoothstep(ring_w * 0.5, ring_w * 2.6, ring_d);
		float ring_a = (ring_core * 0.92 + ring_glow * 0.45) * (1.0 - smoothstep(0.45, 1.0, t));

		// Forward-biased spiky comic starburst
		float star_life = 1.0 - smoothstep(0.05, 0.65, t);
		float forward = smoothstep(-0.35, 0.75, cos(a));
		float spikes = 0.5 + 0.5 * cos(a * 9.0 + seed * 6.2831);
		float spikes2 = 0.5 + 0.5 * cos(a * 5.0 - seed * 3.14);
		float star_rad = (0.34 + 0.44 * forward * (0.55 + 0.45 * spikes) + 0.14 * spikes2) * (0.65 + 0.48 * t);
		float sd = r - star_rad;
		float star_fill = (1.0 - smoothstep(-0.02, 0.025, sd)) * star_life;
		float star_out = (1.0 - smoothstep(0.0, 0.055, abs(sd))) * star_life * 0.9;
		float star_core = (1.0 - smoothstep(0.0, star_rad * 0.52, r)) * star_life;

		vec3 star_col = mix(blaze_orange, bright_gold, smoothstep(0.2, 0.65, 1.0 - r / max(0.05, star_rad)));
		star_col = mix(star_col, hot_white, star_core);
		star_col = mix(star_col, ink_dark, star_out * (1.0 - star_fill * 0.65));

		vec3 ring_col = mix(blaze_orange, hot_white, ring_core * 0.85);
		col = mix(ring_col, star_col, clamp(star_fill + star_out * 0.5, 0.0, 1.0));
		if (critical) {
			col = mix(col, bright_gold * 1.25, 0.25);
		}
		alpha = clamp(max(ring_a, max(star_fill, star_out * 0.75)), 0.0, 1.0);
	} else if (mode == 1) {
		// Heavy iron cannonball + blazing comet fire tail along `angle`
		vec2 bp = rot2(q, angle);
		// Iron sphere sits slightly ahead at (+0.26, 0.0)
		vec2 ball_p = bp - vec2(0.28, 0.0);
		float br = length(ball_p);
		float ball_rad = 0.30;
		float ball_mask = 1.0 - smoothstep(ball_rad - 0.025, ball_rad + 0.015, br);
		float ball_outline = 1.0 - smoothstep(ball_rad + 0.015, ball_rad + 0.075, br);

		// Spherical shading + metallic specular + hot back rim light
		vec2 bn = ball_p / max(ball_rad, 0.001);
		float light = clamp(dot(bn, normalize(vec2(-0.55, 0.65))) * 0.5 + 0.5, 0.0, 1.0);
		float spec = smoothstep(0.84, 0.96, 1.0 - length(bn - vec2(-0.36, 0.38)));
		float hot_rim = smoothstep(-0.15, -0.85, bn.x) * smoothstep(0.45, 0.95, br / ball_rad);
		vec3 iron = mix(vec3(0.18, 0.19, 0.24), vec3(0.46, 0.48, 0.54), smoothstep(0.25, 0.8, light));
		iron = mix(iron, vec3(0.95, 0.96, 1.0), spec * 0.85);
		iron += bright_gold * hot_rim * 0.95;

		// Blazing cartoon comet tail stretching toward -x
		float tx = clamp((0.22 - bp.x) / 1.15, 0.0, 1.0);
		float wave = sin(tx * 14.0 - t * 24.0 + seed * 6.28) * 0.045 * tx;
		float ty = abs(bp.y + wave);
		float tail_w = mix(0.28, 0.02, pow(tx, 0.85)) * (1.0 + 0.14 * sin(tx * 22.0 + seed * 9.0));
		float in_tail = step(bp.x, 0.24) * (1.0 - smoothstep(0.88, 1.0, tx));
		float tail_fill = (1.0 - smoothstep(tail_w - 0.03, tail_w + 0.02, ty)) * in_tail;
		float tail_out = (1.0 - smoothstep(tail_w + 0.01, tail_w + 0.075, ty)) * in_tail;
		float tail_core = (1.0 - smoothstep(tail_w * 0.25, tail_w * 0.58, ty)) * in_tail * (1.0 - tx * 0.75);

		vec3 tail_col = mix(deep_red, blaze_orange, smoothstep(0.85, 0.22, tx));
		tail_col = mix(tail_col, bright_gold, smoothstep(0.55, 0.1, tx));
		tail_col = mix(tail_col, hot_white, tail_core);
		vec3 tail_final = mix(ink_dark, tail_col, tail_fill);

		// Composite cannonball cleanly over flame tail
		vec3 ball_final = mix(ink_dark, iron, ball_mask);
		col = mix(tail_final, ball_final, ball_outline);
		alpha = clamp(max(ball_outline, tail_out * 0.95), 0.0, 1.0);
	} else if (mode == 2) {
		// Impact starburst flash layered under the hand-painted explosion sprite (fast pop 0..1)
		float r = length(q);
		float a = atan(q.y, q.x);
		float life = 1.0 - smoothstep(0.08, 1.0, t);
		float sp1 = 0.5 + 0.5 * cos(a * 7.0 + seed * 6.2831);
		float sp2 = 0.5 + 0.5 * cos(a * 11.0 - seed * 4.2);
		float rad = (0.42 + 0.36 * sp1 + 0.18 * sp2) * (0.45 + 0.65 * t);
		float fill = (1.0 - smoothstep(rad - 0.04, rad + 0.02, r)) * life;
		float core = (1.0 - smoothstep(0.0, rad * 0.55, r)) * life;
		col = mix(blaze_orange, bright_gold, smoothstep(0.15, 0.7, 1.0 - r / max(0.05, rad)));
		col = mix(col, hot_white, core);
		alpha = clamp(fill, 0.0, 1.0);
	} else if (mode == 4) {
		// Fluffy cartoon smoke puff trailing behind the flying cannonball
		float grow = 0.45 + 0.55 * (1.0 - pow(1.0 - t, 2.2));
		float fade = 1.0 - smoothstep(0.42, 1.0, t);
		vec2 sp = q / max(0.2, grow);
		float d = length(sp) - 0.46;
		d = min(d, length(sp - vec2(0.28, 0.16)) - 0.34);
		d = min(d, length(sp - vec2(-0.26, 0.12)) - 0.32);
		d = min(d, length(sp - vec2(0.04, -0.22)) - 0.30);
		float fill = 1.0 - smoothstep(-0.02, 0.025, d);
		float outline = 1.0 - smoothstep(0.02, 0.095, d);
		float lit = smoothstep(-0.45, 0.55, sp.y * 0.8 - sp.x * 0.4);
		vec3 puff = mix(smoke_grey * 1.15, smoke_cream, smoothstep(0.28, 0.62, lit));
		// Warm ember tinge right when spawned behind the blazing tail
		puff = mix(puff, bright_gold, (1.0 - smoothstep(0.0, 0.28, t)) * 0.42);
		col = mix(ink_dark, puff, fill);
		alpha = clamp(outline * fade, 0.0, 1.0);
	} else if (mode == 5) {
		// Danjeon gather suction vortex: rings & curved streams pulling INWARD into glowing core
		float r = length(q);
		float a = atan(q.y, q.x);
		float appear = smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.88, 1.0, t) * 0.25);

		// Two contracting suction rings moving inward
		float r1 = mix(0.92, 0.12, t);
		float d1 = abs(r - r1);
		float ring1 = (1.0 - smoothstep(0.012, 0.055, d1)) * (0.45 + 0.55 * t);
		float r2 = mix(0.95, 0.10, fract(t + 0.5));
		float d2 = abs(r - r2);
		float ring2 = (1.0 - smoothstep(0.01, 0.045, d2)) * 0.65 * smoothstep(0.05, 0.35, fract(t + 0.5));

		// Inward-spiraling energy streams
		float spiral = 0.5 + 0.5 * cos(a * 6.0 + r * 7.0 - t * 14.0 + seed * 6.2831);
		float rays = pow(spiral, 5.0) * smoothstep(0.96, 0.32, r) * smoothstep(0.05, 0.22, r) * (0.45 + 0.55 * t);

		// Rising bright core orb at the danjeon center
		float core_r = mix(0.14, 0.34, t * t);
		float core = 1.0 - smoothstep(core_r * 0.25, core_r, r);
		float halo = exp(-r * 4.5) * (0.35 + 0.65 * t);

		vec3 accent = tint.rgb;
		col = mix(accent, hot_white, clamp(core * 0.9 + ring1 * 0.55, 0.0, 1.0));
		alpha = clamp((ring1 * 0.82 + ring2 * 0.55 + rays * 0.72 + core * 0.92 + halo * 0.48) * appear, 0.0, 1.0);
	} else if (mode == 6) {
		// High-speed ballista arrow bolt + blazing aerodynamic wind-whoosh ribbon along `angle`
		vec2 bp = rot2(q, angle);
		// Metallic arrowhead at front (+0.32 .. +0.76)
		float head_x = clamp((0.76 - bp.x) / 0.42, 0.0, 1.0);
		float in_head = step(0.32, bp.x) * step(bp.x, 0.78);
		float head_w = head_x * 0.16;
		float head_fill = (1.0 - smoothstep(head_w - 0.02, head_w + 0.015, abs(bp.y))) * in_head;
		float head_out = (1.0 - smoothstep(head_w + 0.01, head_w + 0.05, abs(bp.y))) * in_head;

		// Wooden shaft (-0.28 .. +0.36)
		float in_shaft = step(-0.28, bp.x) * step(bp.x, 0.36);
		float shaft_fill = (1.0 - smoothstep(0.032, 0.052, abs(bp.y))) * in_shaft;
		float shaft_out = (1.0 - smoothstep(0.052, 0.082, abs(bp.y))) * in_shaft;

		// Tapered golden wind-whoosh speed ribbon streaming behind (+0.52 back to -0.98)
		float tx = clamp((0.55 - bp.x) / 1.52, 0.0, 1.0);
		float in_ribbon = step(bp.x, 0.58) * (1.0 - smoothstep(0.86, 1.0, tx));
		float rw = mix(0.24, 0.015, pow(tx, 0.78));
		float ribbon_core = (1.0 - smoothstep(rw * 0.18, rw * 0.55, abs(bp.y))) * in_ribbon * (1.0 - tx * 0.55);
		float ribbon_glow = (1.0 - smoothstep(rw * 0.4, rw * 1.35, abs(bp.y))) * in_ribbon * (1.0 - tx * 0.75);

		// Twin aerodynamic slipstream arcs peeling back from the arrowhead
		float cone_y = abs(bp.y) - (0.04 + pow(clamp((0.72 - bp.x) * 0.85, 0.0, 1.0), 0.72) * 0.42);
		float cone = (1.0 - smoothstep(0.008, 0.042, abs(cone_y))) * step(-0.35, bp.x) * step(bp.x, 0.72) * (1.0 - smoothstep(0.72, -0.35, bp.x) * 0.5);

		vec3 wind_c = mix(tint.rgb, hot_white, clamp(ribbon_core * 0.85 + cone * 0.75, 0.0, 1.0));
		vec3 steel = mix(vec3(0.68, 0.76, 0.86), hot_white, smoothstep(-0.08, 0.1, bp.y));
		vec3 wood = vec3(0.62, 0.38, 0.16);
		vec3 body_c = mix(ink_dark, wood, shaft_fill);
		body_c = mix(body_c, mix(ink_dark, steel, head_fill), head_out);
		float body_a = max(head_out, shaft_out);
		float wind_a = clamp(ribbon_core * 0.92 + ribbon_glow * 0.48 + cone * 0.78, 0.0, 1.0);
		col = mix(wind_c, body_c, body_a);
		if (critical) {
			col = mix(col, bright_gold * 1.3, 0.3);
		}
		alpha = clamp(max(body_a, wind_a), 0.0, 1.0);
	} else if (mode == 7) {
		// Ground-plane elemental pulse wave: seed < 0.5 = hexagonal ice frost, seed >= 0.5 = emerald heal blessing
		float r = length(p);
		float a = atan(p.y, p.x);
		float expand = 1.0 - pow(1.0 - t, 2.3);
		float fade = 1.0 - smoothstep(0.45, 1.0, t);
		if (seed < 0.5) {
			// Hexagonal crystalline frost ring
			float hex = r / (0.88 + 0.12 * cos(a * 6.0));
			float rad = mix(0.12, 0.96, expand);
			float d = abs(hex - rad);
			float rim = (1.0 - smoothstep(0.015, 0.068, d)) * fade;
			float inner = (1.0 - smoothstep(0.01, 0.055, abs(r - rad * 0.68))) * (1.0 - smoothstep(0.25, 0.85, t)) * 0.72;
			float spokes = pow(0.5 + 0.5 * cos(a * 6.0), 8.0) * smoothstep(rad, rad * 0.25, hex) * fade * 0.45;
			float frost_fill = (1.0 - smoothstep(rad * 0.65, rad, hex)) * (1.0 - t) * 0.22;
			col = mix(tint.rgb, vec3(0.90, 0.98, 1.0), clamp(rim * 0.85 + spokes * 0.7, 0.0, 1.0));
			alpha = clamp(rim * 0.92 + inner + spokes + frost_fill, 0.0, 1.0);
		} else {
			// Radiant golden-emerald healing sanctuary wave
			float petals = 0.5 + 0.5 * cos(a * 8.0 - t * 3.5);
			float rad = mix(0.14, 0.95, expand);
			float d = abs(r - rad);
			float rim = (1.0 - smoothstep(0.018, 0.085, d)) * fade;
			float r2 = mix(0.08, 0.74, expand);
			float rim2 = (1.0 - smoothstep(0.012, 0.055, abs(r - r2))) * (1.0 - smoothstep(0.3, 0.9, t)) * 0.78;
			float aura = (1.0 - smoothstep(0.0, rad, r)) * (0.16 + 0.14 * petals) * (1.0 - t);
			col = mix(tint.rgb, bright_gold, clamp(rim2 * 0.65 + petals * 0.35, 0.0, 1.0));
			col = mix(col, hot_white, rim * 0.6);
			alpha = clamp(rim * 0.88 + rim2 + aura, 0.0, 1.0);
		}
	} else if (mode == 8) {
		// Directional launch whoosh vortex ("슈웅!" twin aerodynamic arcs + pressure ring)
		vec2 wp = rot2(q, angle);
		float life = 1.0 - smoothstep(0.22, 1.0, t);
		// Stretched elliptical wind-ring flying forward along +x
		vec2 rp = vec2((wp.x - mix(-0.1, 0.42, t)) * 1.75, wp.y);
		float rr = length(rp);
		float r_rad = mix(0.22, 0.86, 1.0 - pow(1.0 - t, 2.2));
		float ring = (1.0 - smoothstep(0.015, 0.075, abs(rr - r_rad))) * life;

		// Forward-swept whoosh crescent arc
		float arc_x = wp.x - mix(0.0, 0.32, t);
		float arc_r = length(vec2(arc_x * 1.15, wp.y));
		float arc_a = atan(wp.y, arc_x);
		float arc_mask = smoothstep(-0.35, 0.45, cos(arc_a));
		float crescent = (1.0 - smoothstep(0.015, 0.095, abs(arc_r - mix(0.28, 0.88, t)))) * arc_mask * life;

		// Sharp central forward speed streak
		float streak = (1.0 - smoothstep(0.015, 0.09, abs(wp.y))) * step(-0.25, wp.x) * (1.0 - smoothstep(0.25, 0.96, wp.x)) * (1.0 - smoothstep(0.0, 0.65, t));

		col = mix(tint.rgb, hot_white, clamp(ring * 0.65 + crescent * 0.72 + streak * 0.85, 0.0, 1.0));
		if (critical) {
			col = mix(col, bright_gold * 1.25, 0.28);
		}
		alpha = clamp(max(ring * 0.88, max(crescent * 0.92, streak * 0.82)), 0.0, 1.0);
	} else {
		// mode == 3: Ground-plane double shockwave ring + radial scorch mark
		float r = length(p);
		float a = atan(p.y, p.x);
		float rays = 0.5 + 0.5 * cos(a * 12.0 + seed * 6.28);

		// Fast outer golden-white pressure wave
		float r1 = mix(0.14, 0.96, 1.0 - pow(1.0 - t, 2.4));
		float w1 = mix(0.085, 0.018, t);
		float d1 = abs(r - r1);
		float ring1 = (1.0 - smoothstep(w1 * 0.3, w1, d1)) * (1.0 - smoothstep(0.45, 1.0, t));
		float glow1 = (1.0 - smoothstep(w1 * 0.4, w1 * 2.8, d1)) * (1.0 - t);

		// Inner fiery blast ring
		float r2 = mix(0.06, 0.72, 1.0 - pow(1.0 - t, 1.7));
		float d2 = abs(r - r2);
		float ring2 = (1.0 - smoothstep(0.015, 0.075, d2)) * (1.0 - smoothstep(0.15, 0.78, t));

		// Scorch crater smudge fading smoothly on the grass
		float scorch_rad = 0.48 + 0.16 * rays;
		float scorch = (1.0 - smoothstep(scorch_rad * 0.35, scorch_rad, r)) * (1.0 - smoothstep(0.32, 1.0, t)) * 0.52;

		vec3 wave_col = mix(blaze_orange, bright_gold, clamp(ring1 + ring2 * 0.5, 0.0, 1.0));
		wave_col = mix(wave_col, hot_white, ring1 * 0.75);
		if (critical) {
			wave_col = mix(wave_col, hot_white, 0.35);
		}
		float wave_a = clamp(ring1 * 0.92 + glow1 * 0.48 + ring2 * 0.78, 0.0, 1.0);
		col = mix(ink_dark * 0.9, wave_col, clamp(wave_a / max(0.001, wave_a + scorch), 0.0, 1.0));
		alpha = clamp(max(scorch, wave_a), 0.0, 1.0);
	}

	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
