shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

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

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float radius = length(p);
	if (radius > 1.0 || health <= 0.0) { discard; }
	float angle = atan(p.x, -p.y);
	float t = TIME;
	float strength = abs(impact);
	vec3 hit = impact > 0.0 ? vec3(1.4, 0.11, 0.04) : vec3(0.13, 1.4, 0.42);
	vec3 tint = mix(magic.rgb, hit, strength);
	float phase = 0.5 + 0.5 * cos(4.0 * angle - 2.15 * t);
	float rim = abs(radius - 0.838);
	float edge = 1.0 - smoothstep(0.003, 0.019, rim);
	float haze = exp(-rim * 14.0);
	float dome = (1.0 - smoothstep(0.82, 0.84, radius)) * radius * radius;
	float fade = 1.0 - smoothstep(0.14, 0.72, p.y);
	float energy = 0.28 + 0.34 * charge + 0.18 * phase;
	vec3 col = tint * (0.68 + 0.64 * phase) + 0.14;
	float alpha = fade * (edge * energy + haze * 0.22 + dome * (0.12 + 0.4 * strength));
	// The five settings sit on the canopy, in the same order as the five vows.
	float slot = clamp(round(angle / 0.37), -2.0, 2.0);
	vec2 d = vec2((angle - slot * 0.37) * 0.835, radius - 0.838);
	float diamond = abs(d.x) * 1.24 + abs(d.y);
	float lit = step(slot + 3.0, floor(charge * 5.0));
	float setting = 1.0 - smoothstep(0.059, 0.074, diamond);
	vec3 gold = vec3(1.55, 0.84, 0.17);
	vec3 fill = mix(vec3(0.023, 0.086, 0.116), vec3(2.45, 1.88, 0.64), lit);
	vec3 socket = mix(fill, gold, smoothstep(0.03, 0.042, diamond));
	socket = mix(socket, vec3(0.16, 0.055, 0.012), smoothstep(0.049, 0.06, diamond));
	col = mix(col, socket, setting);
	alpha = max(alpha, setting);
	float glow = lit * exp(-length(d) * 18.0) * (1.0 - smoothstep(0.07, 0.15, length(d)));
	float pulse = (1.0 - smoothstep(0.0, 0.075, abs(radius - 0.95 + flare * 0.65))) * flare;
	float wave = (1.0 - smoothstep(0.0, 0.082, abs(radius - 0.96 + strength * 0.74))) * strength;
	col += gold * (glow + pulse) + hit * wave;
	alpha += 0.62 * glow + 0.69 * pulse + 0.74 * wave;
	// Sparks drift from the roots to the five seats of light.
	vec2 grid = vec2(p.x * 8.0, p.y * 4.0 + t * 0.74);
	vec2 cell = floor(grid);
	float seed = fract(sin(dot(cell, vec2(7.75, 19.2))) * 712.0);
	vec2 q = fract(grid) - vec2(0.5 + 0.24 * sin(t * 1.7 + seed * 42.0), 0.5);
	float mote = (1.0 - smoothstep(0.01, 0.13, abs(q.x) + abs(q.y) * 1.36)) * step(0.78, seed);
	mote *= (1.0 - smoothstep(0.76, 0.91, radius)) * (0.56 + 0.38 * sin(t * 3.0 + seed * 17.0));
	col += gold * mote;
	alpha += mote;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0) * (1.0 - smoothstep(0.94, 1.0, radius));
}
