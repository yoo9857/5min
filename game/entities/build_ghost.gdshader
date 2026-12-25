shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

uniform vec2 offset;
uniform float half_size;
uniform bool can_build;
uniform float radius;
uniform vec4 coverage : source_color;
varying vec2 point;

void vertex() {
	point = VERTEX.xz - offset;
}

void fragment() {
	vec2 p = abs(point);
	float edge = max(p.x, p.y);
	float inner = min(p.x, p.y);
	float aa = max(fwidth(edge) * 0.62, 0.012);
	bool picked = radius > 0.0;
	float breath = 0.5 + 0.5 * sin(TIME * 3.3);
	vec3 status = can_build ? vec3(0.1, 1.0, 0.47) : vec3(1.0, 0.13, 0.07);
	vec3 ink = status;
	float alpha = 0.0;

	if (picked) {
		// The bright line follows the actual reach. Four diamonds and an inner fillet sit on the rim.
		float r = length(point);
		float dist = r - radius;
		float width = max(fwidth(r) * 0.65, 0.012);
		float line = 1.0 - smoothstep(0.034 - width, 0.034 + width, abs(dist));
		float fillet = 1.0 - smoothstep(0.0, 0.024 + width, abs(dist + 0.16));
		float diamond = 1.0 - smoothstep(0.14 - width, 0.14 + width, inner + abs(dist));
		float halo = 1.0 - smoothstep(0.0, 0.32, abs(dist));
		float rim = max(line, diamond);
		float wash = (1.0 - smoothstep(-0.32, 0.0, dist)) * (0.056 + 0.052 * r / radius);
		ink = mix(vec3(0.89, 0.48, 0.09), vec3(1.6, 1.12, 0.46), max(rim, fillet));
		ink += vec3(0.4, 0.39, 0.3) * (diamond + rim * breath);
		alpha = wash + halo * (0.28 + 0.07 * breath) + rim * 0.84 + fillet * 0.36;
	}

	// Only the four corners mark the footprint. A dark keyline keeps them legible on light dirt.
	float reach = half_size * (picked ? 0.56 : 0.39);
	float stroke = picked ? 0.063 : 0.044;
	float bracket = max(abs(edge - half_size) - stroke, half_size - reach - inner);
	float keyline = 1.0 - smoothstep(0.037 - aa, 0.037 + aa, bracket);
	float core = 1.0 - smoothstep(-aa, aa, bracket);
	vec3 mark = mix(status * 0.12, status * (picked ? 1.43 : 1.0) + vec3(0.08), core);
	ink = mix(ink, mark, keyline);
	alpha = max(alpha, keyline * (picked ? 1.0 : 0.8));
	if (half_size <= 0.0) {
		float dist = abs(length(point) - radius);
		float thin = 1.0 - smoothstep(0.012, 0.065, dist);
		float segment = smoothstep(-0.63, -0.21, cos(atan(point.y,point.x)*40.0));
		ink = mix(LINEAR4(coverage).rgb,vec3(1.0),0.35);
		alpha = segment * thin * 0.67;
	}
	ALBEDO = ink;
	ALPHA = min(1.0, alpha);
	ALBEDO = TO_SCREEN(ALBEDO);
}
