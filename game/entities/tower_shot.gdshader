shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color;
uniform bool ring;
uniform bool beam;
uniform bool critical;
uniform vec3 origin;
uniform vec2 heights;
uniform float pull;
uniform float life = 1.0;
varying vec2 point;
varying float reach;

// Match the lifted billboard feet, then measure the streak along the screen-facing plane.
vec3 anchor(vec3 foot, float height) {
	return foot - normalize(foot) * (pull + 0.12) + vec3(0.0, height, 0.0);
}

void vertex() {
	vec3 pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	point = UV * 2.0 - 1.0;
	reach = 0.0;
	if (!ring) {
		vec3 start = anchor((VIEW_MATRIX * vec4(origin, 1.0)).xyz, heights.x);
		vec3 end = anchor(MODELVIEW_MATRIX[3].xyz, heights.y);
		vec2 line = end.xy - start.xy * (end.z / min(start.z, -0.01));
		reach = length(line);
		vec2 axis = reach < 0.001 ? vec2(1.0, 0.0) : line / reach;
		vec2 pad = VERTEX.xy * (critical ? 1.4 : 1.0);
		pos = mix(start, end, UV.x);
		pos.xy += mat2(axis, vec2(-axis.y, axis.x)) * pad;
		point = pad + vec2((UV.x - 1.0) * reach, 0.0);
	}
	POSITION = PROJECTION_MATRIX * vec4(pos, 1.0);
}

void fragment() {
	float age = 1.0 - life;
	vec3 ink = tint.rgb;
	float alpha;
	if (ring) {
		float d = abs(length(point) - (0.96 - 0.62 * life * life));
		float rim = 1.0 - smoothstep(0.0, 0.012 + fwidth(d), d);
		float glow = 1.0 - smoothstep(0.0, 0.09, d);
		ink = mix(ink, vec3(1.0), 0.45 * rim);
		alpha = (0.68 * rim + 0.26 * glow) * life;
	} else {
		// A steady core for the laser, a receding tail for other shots.
		float u = 1.0 + point.x / max(0.01, reach);
		float tail = beam ? smoothstep(0.0, 0.09, u) : smoothstep(age * 0.7, age * 0.7 + 0.28, u);
		tail *= (1.0 - smoothstep(-0.04, 0.02, point.x)) * smoothstep(0.01, 0.1, reach);
		float width = beam ? 0.054 : mix(0.01, 0.05, clamp(u, 0.0, 1.0));
		float y = abs(point.y);
		float core = 1.0 - smoothstep(width * 0.35, width + fwidth(y), y);
		float aura = 1.0 - smoothstep(0.0, width * 3.8, y);
		float line = tail * (core * 0.75 + aura * 0.48) * (beam ? 0.55 + 0.45 * life : life);

		vec2 p = abs(point) / ((critical ? 1.4 : 1.0) * (0.65 + 0.35 * life));
		float star = 1.0 - smoothstep(0.32, 0.44, max(p.x, p.y) + min(p.x, p.y) * 5.0);
		float flash = 1.0 - smoothstep(0.0, 0.34, length(p));
		ink = mix(ink, vec3(1.0, 0.97, 0.88), max(star, tail * core * 0.76));
		alpha = max(line, (star + flash * 0.88) * life);
	}
	ALBEDO = ink;
	ALPHA = min(alpha, 1.0);
}
