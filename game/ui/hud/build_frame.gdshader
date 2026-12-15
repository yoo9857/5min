shader_type canvas_item;
render_mode unshaded;

// The masonry detail comes from the unlettered area of the battle kit's painted card.
uniform vec2 extent = vec2(110.0, 164.0);
uniform vec4 hue : source_color = vec4(0.9, 0.5, 0.2, 1.0);
uniform bool banner = false;
uniform bool vacant = false;
uniform float ready = 1.0;
uniform float picked = 0.0;
uniform float shine = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float band(float d, float width) {
	return 1.0 - smoothstep(width - 0.52, width + 0.52, abs(d));
}

void fragment() {
	vec2 p = UV * extent;
	float x = (UV.x - 0.5) * 2.0;
	float u = abs(x);
	float edge = (1.0 - u) * 0.5 * extent.x;
	float y = p.y;
	float foot = extent.y - y;
	float roof = 16.0 + 10.0 * u * u + 4.0 * pow(u, 8.0);
	float head = y - roof;
	if (banner) {
		head = y - 12.0 - max(0.0, 10.0 - edge);
		foot -= 2.0 + u * 13.0;
	}
	float d = min(min(edge, head), min(foot, (foot + edge - 7.0) * 0.707));
	float alpha = smoothstep(-0.1, 1.25, d);
	float pulse = picked * (0.74 + 0.26 * sin(TIME * 4.7));
	float intensity = max(pulse, shine);
	vec3 accent = hue.rgb;
	vec2 tex_uv = vec2(0.34,0.16) + UV * vec2(0.32,0.68);
	vec3 texture_rgb = texture(TEXTURE,tex_uv).rgb;
	float grain = dot(texture_rgb,vec3(0.28,0.45,0.27)) * 5.5 - 0.82;
	float grade = 0.75 + 0.25 * ready;
	float gild = 0.33 * ready + 0.46 * picked + 0.18 * shine;
	vec3 gold = mix(vec3(0.74,0.50,0.28),vec3(1.0,0.80,0.33),gild);
	vec3 rim = mix(vec3(0.063,0.044,0.062), vec3(0.28,0.14,0.05), picked);
	float bevel = 0.39 + 0.41 * exp(-abs(y - 30.0) * 0.047) + 0.39 * exp(-abs(foot - 4.0) * 0.075);
	bevel += 0.18 * cos(y * 0.094 + x * 4.0) + 0.21 * grain;
	vec3 brass = gold * (bevel + 0.31 * ready + 0.57 * intensity);
	vec3 metal = mix(rim, brass, smoothstep(0.86,1.65,d));
	metal += vec3(0.50,0.39,0.28) * band(d - 1.92, 0.60) * (0.38 + 0.6 * ready);
	metal *= 1.0 - 0.73 * smoothstep(2.35,3.65,d);
	metal += gold * band(d - 4.65, 0.46) * (0.36 + 0.32 * ready + picked);
	vec2 rel = vec2(x * 0.85, (y - 74.0) / 55.0);
	float halo = max(0.0, 1.0 - length(rel) * 0.88);
	float angle = atan(rel.y, rel.x + 0.0001);
	float rays = pow(max(0.0,cos(angle * 14.0 + 0.27*sin(angle*5.0))),4.0);
	float radiance = (halo + rays * halo * 0.31) * (0.54 + 0.32 * ready + 0.43 * intensity);
	vec3 slate = vec3(0.047,0.068,0.115) + vec3(0.11,0.13,0.14) * grain;
	vec3 enamel = slate + accent * (0.089 + radiance + 0.05 * grain) * grade;
	enamel += accent * (0.25 + 0.19*intensity) * exp(-abs(d - 6.0) * 0.103);
	if (banner) {
		enamel = slate + accent * (0.22 + 0.64*halo + 0.13*cos(x*8.5) + 0.14*grain);
		enamel *= 0.83 + 0.17*cos(x*6.5);
		enamel += gold * band(d-8.0,0.40) * 0.39;
	} else {
		float lip = 100.0 + 3.2 * u * u;
		float plate = smoothstep(lip-11.0,lip+1.0,y);
		vec3 plum = vec3(0.049,0.054,0.102) + 0.18 * texture_rgb + 0.073 * accent;
		plum += 0.037 * grain + 0.095 * picked * accent;
		enamel = mix(enamel,plum,plate);
		enamel += gold * (0.65 + 0.31*intensity) * band(y-lip,0.69) * smoothstep(0.17,0.78,u);
		float inset = foot - 33.0;
		enamel *= 1.0 - 0.45 * (1.0 - smoothstep(-0.5,0.5,inset));
		enamel += gold * band(inset,0.43) * 0.53 * (1.0 - u*u);
		enamel += accent * exp(-abs(inset) * 0.19) * 0.09;
	}
	vec3 paint = mix(metal, enamel, smoothstep(5.0,5.95,d));
	if (vacant) {
		float graphite = dot(paint, vec3(0.2,0.48,0.32));
		paint = mix(vec3(0.065,0.065,0.123),vec3(0.68,0.61,0.82),graphite * 0.74);
	}
	// A brief reflection crosses the gilt only on a state change.
	float glint = max(0.0, 1.0 - abs(UV.x + UV.y*0.35 + 0.43 - 2.15*(1.0 - shine)) * 3.3);
	paint += vec3(1.0,0.89,0.59) * glint * glint * (0.12 + 0.72 * (1.0-smoothstep(3.2,7.0,d)));
	paint += vec3(0.99,0.65,0.14) * intensity * exp(-abs(d - 2.0)*0.19);
	alpha = max(alpha, exp(min(0.0,d) * 0.27) * 0.57 * intensity);
	COLOR = tint * vec4(paint,alpha);
}
