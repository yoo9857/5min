shader_type canvas_item;
render_mode unshaded;

// Project the sealed card as a rigid plane. Undo the screen-space interpolation
// of UVs below so the engraved star stays fixed to the metal as it turns.
uniform float phase : hint_range(0.0, 1.0);
uniform vec4 tint : source_color;
uniform vec2 card_size;
uniform bool legendary;
varying vec3 uv_depth;

// Same strips as Card.back: corners and star keep their shape, only the plain bands stretch.
float strips(float y) {
	float natural = 1.42222 * card_size.x / card_size.y;
	float far = abs(y - 0.5);
	float disc = 0.23 * natural;
	float corner = 0.5 - 0.2 * natural;
	float from = far < disc ? far / natural : far > corner ? 0.5 - (0.5 - far) / natural : mix(0.23, 0.3, (far - disc) / (corner - disc));
	return 0.5 + sign(y - 0.5) * from;
}

void vertex() {
	float swing = sin(phase * 6.2831853) * (1.0 - phase) * 0.78 * (1.0 - smoothstep(0.42, 0.68, phase));
	float yaw = swing; // the card is square to the camera before it cracks at 0.70
	vec2 p = UV - 0.5;
	float depth = 1.0 / (1.0 + p.x * sin(yaw) * 0.45);
	vec2 projected = p * vec2(cos(yaw), 1.0) * depth;
	VERTEX += (projected - p) * card_size;
	uv_depth = vec3(UV, 1.0) * depth;
}

void fragment() {
	vec2 uv = uv_depth.xy / uv_depth.z;
	uv.y = strips(uv.y);
	vec4 ink = texture(TEXTURE, uv);
	vec2 p = (uv - 0.5) * vec2(1.0, 1.42);
	float r = length(p);
	float slash = uv.x + uv.y * 0.62 - mix(-0.26, 2.2, phase);
	float foil = exp(-abs(slash) * 7.0) + 0.6 * exp(-abs(slash - 0.19) * 40.0);
	float energy = smoothstep(0.20, 0.68, phase);
	float rim = abs(r - 0.296);
	float shine = exp(-rim * 96.0) * energy;
	vec3 hue = tint.rgb;
	if (legendary) {
		vec3 prism = 0.65 + 0.35 * cos(vec3(0.0, 2.1, 4.2) + 8.0 * (uv.y + phase));
		hue = mix(prism, hue, smoothstep(0.45, 0.76, phase));
	}
	vec3 base = mix(ink.rgb, ink.rgb * hue + 0.25 * hue, energy * 0.8);
	vec3 light = mix(hue, vec3(1.0), 0.26);
	base += light * (foil * (0.2 + ink.r) + shine + energy * exp(-r * 6.5));
	float star = exp(-abs(p.x * p.y) * 180.0) * exp(-r * 4.0);
	float split = smoothstep(0.67, 0.98, phase);
	base += light * (star * energy * 2.8 + split * (1.0 + 2.0 * exp(-abs(p.x) * 8.0)));
	COLOR = vec4(base, ink.a);
}
