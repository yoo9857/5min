shader_type canvas_item;
render_mode unshaded;

uniform bool alert = false;

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float fade = 1.0 - smoothstep(0.70, 1.0, p.x + 0.06 * (1.0 - p.y));
	float edge = smoothstep(0.90, 0.96, p.y);
	float light = 0.65 + 0.27 * cos(p.x * 7.0 - TIME * 2.2);
	vec3 ground = alert ? vec3(0.31, 0.045, 0.076) : vec3(0.054, 0.075, 0.16);
	vec3 gold = vec3(1.0, 0.76, 0.36);
	vec3 ink = mix(ground * (1.0 - 0.28 * p.y), gold, edge * light);
	float stud = abs(p.x - 0.87) * 34.0 + p.y * 5.2;
	float jewel = 1.0 - smoothstep(0.68, 1.0, stud);
	COLOR = vec4(mix(ink, gold, jewel), COLOR.a * max(jewel, fade * (0.85 + 0.15 * edge)));
}
