shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://core/screen_color.gdshaderinc"

// UV.x controls light. UV.y anchors fluttering cloth (<0) and dancing flames (>0).
varying vec3 object_pos;

void vertex() {
	object_pos = VERTEX;
	float beat = TIME * 3.2 + VERTEX.x * 1.65 + VERTEX.y * 0.74;
	VERTEX.z += min(UV.y, 0.0) * (sin(beat) + 0.32 * sin(beat * 2.7));
	VERTEX.xy += max(UV.y, 0.0) * vec2(sin(beat * 2.9), sin(beat * 3.9) * 0.72);
}

void fragment() {
	// The banners and tent panels are visible from both sides.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	vec3 normal_world = mat3(INV_VIEW_MATRIX) * n;
	float sun = dot(normal_world, vec3(-0.45, 0.81, 0.37));
	float shade = 0.49 + 0.26 * smoothstep(-0.56, 0.12, sun) + 0.37 * smoothstep(0.32, 0.72, sun);
	vec3 cell = floor(object_pos * vec3(16.0, 26.0, 16.0));
	float grain = fract(dot(fract(cell * 0.1031 + cell.zxy * 0.0923), vec3(17.1, 23.7, 8.9)));
	float flecks = mix(1.0, 0.87 + 0.25 * grain, 1.0 - smoothstep(14.0, 32.0, -VERTEX.z));
	float edge = smoothstep(0.01, 0.31, dot(n, VIEW));
	vec3 pigment = COLOR.rgb * shade * flecks * mix(0.35, 1.0, edge);
	float pulse = 1.0 + 0.18 * sin(TIME * 3.4 + object_pos.y * 1.7);
	ALBEDO = pigment + COLOR.rgb * (UV.x * pulse);
	ALBEDO = TO_SCREEN(ALBEDO);
}
