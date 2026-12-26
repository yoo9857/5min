shader_type canvas_item;
render_mode unshaded;

// The slim health bar of the battle header: a dark capsule, the lost part lingering in cream, a bright moving front.
uniform vec2 box = vec2(300.0, 18.0);
uniform float share = 1.0;
uniform float trail = 1.0;
uniform float flash = 0.0;
uniform vec3 tint : source_color = vec3(0.18, 0.78, 0.71);
// true = drains toward the right (the foe's side)
uniform bool mirrored = false;
// The layer being fought now (the raid's three shells): what lies outside of it waits, darker
uniform vec2 awake = vec2(0.0, 1.0);

float capsule(vec2 at, vec2 size, float inset) {
	float r = size.y * 0.5 - inset;
	vec2 p = abs(at - size * 0.5) - vec2(size.x * 0.5 - size.y * 0.5, 0.0);
	return length(vec2(max(p.x, 0.0), p.y)) - r;
}

void fragment() {
	vec2 at = UV * box;
	float soft = max(fwidth(at.y), 0.0001);
	float outer = 1.0 - smoothstep(-soft, 0.0, capsule(at, box, 0.0));
	float inner = 1.0 - smoothstep(-soft, 0.0, capsule(at, box, 2.0));
	float along = (mirrored ? box.x - at.x : at.x) - 2.0;
	float room = box.x - 4.0;
	float down = clamp((at.y - 2.0) / (box.y - 4.0), 0.0, 1.0);
	vec3 light = mix(tint, vec3(1.0), 0.46);
	vec3 deep = tint * tint * 0.62 + tint * 0.10;
	vec3 fill = mix(mix(light, tint, smoothstep(0.0, 0.46, down)), deep, smoothstep(0.46, 1.0, down));
	fill += 0.20 * (1.0 - smoothstep(0.10, 0.16, abs(down - 0.27)));
	float sweep = fract((along + at.y * 0.8 - TIME * 14.0) / 46.0);
	fill += 0.055 * smoothstep(0.0, 0.08, sweep) * (1.0 - smoothstep(0.42, 0.50, sweep));
	float part = along / room;
	fill = mix(fill, deep * vec3(0.85, 0.75, 1.0), (1.0 - step(awake.x, part) * step(part, awake.y)) * 0.62);
	fill = mix(fill, vec3(1.0, 0.98, 0.90), flash * 0.55);
	float full = 1.0 - smoothstep(-soft, soft, along - share * room);
	float lost = 1.0 - smoothstep(-soft, soft, along - trail * room);
	float front = (1.0 - smoothstep(1.2, 2.6, abs(along - share * room + 1.4))) * step(0.003, share) * step(share, 0.997);
	vec3 paint = mix(vec3(0.165, 0.200, 0.345), vec3(1.0, 0.94, 0.78), lost);
	paint = mix(paint, fill, full * step(0.003, share));
	paint = mix(paint, vec3(1.0), front * 0.85);
	COLOR = vec4(mix(vec3(0.035, 0.050, 0.120), paint, inner), outer);
}
