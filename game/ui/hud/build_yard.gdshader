shader_type canvas_item;
render_mode unshaded;

// The builder's yard at the front edge of the battlefield: the gate's light turns, the lantern breathes, the chest gleams when gold comes in.
uniform vec2 sheet = vec2(1520.0, 352.0);
// 0 = the gate leads to the special towers (violet), 1 = back to the basic ones (blue)
uniform float turned = 0.0;
// The gate was just used / gold just arrived (1 -> 0)
uniform float opened = 0.0;
uniform float earned = 0.0;

float violet(vec3 c) {
	return smoothstep(0.10, 0.24, c.b - c.g) * smoothstep(0.02, 0.10, c.r - c.g);
}

float halo(vec2 at, vec2 heart, vec2 reach) {
	return exp(-dot((at - heart) / reach, (at - heart) / reach));
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	vec2 at = UV * sheet;
	float gate = step(92.0, at.x) * step(at.x, 164.0) * step(52.0, at.y) * step(at.y, 204.0);
	if (gate > 0.5) {
		float inside = violet(art.rgb);
		vec2 drift = vec2(sin(at.y * 0.065 - TIME * 1.7) + sin(at.y * 0.021 + TIME), cos(at.x * 0.08 + at.y * 0.03 - TIME * 1.4)) * vec2(4.6, 6.0);
		vec3 moved = texture(TEXTURE, UV + drift * inside / sheet).rgb;
		vec3 light = mix(art.rgb, moved, violet(moved));
		float vein = 0.5 + 0.5 * sin(at.y * 0.09 + sin(at.x * 0.10 + TIME * 0.8) * 2.0 + TIME * 2.1);
		light *= 1.0 + 0.24 * vein * vein + 0.9 * opened;
		light = mix(light, light.grb * vec3(0.92, 1.18, 1.06), turned);
		art.rgb = mix(art.rgb, light, inside);
	}
	float breath = 0.5 + 0.28 * sin(TIME * 5.3) + 0.22 * sin(TIME * 8.9 + 1.3);
	float lamp = halo(at, vec2(1090.0, 206.0), vec2(56.0, 46.0));
	float chest = halo(at, vec2(1398.0, 116.0), vec2(74.0, 44.0));
	vec3 spill = mix(vec3(0.60, 0.32, 1.0), vec3(0.28, 0.62, 1.0), turned) * halo(at, vec2(136.0, 190.0), vec2(92.0, 46.0));
	art.rgb *= 1.0 + vec3(1.0, 0.72, 0.34) * (lamp * (0.10 + 0.24 * breath) + chest * (0.05 + 0.05 * sin(TIME * 2.2) + 0.75 * earned)) + spill * (0.22 + 0.7 * opened) * (1.0 - gate);
	COLOR = art * COLOR.a;
	COLOR.a = art.a * COLOR.a;
}
