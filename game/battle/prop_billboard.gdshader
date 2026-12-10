shader_type spatial;
render_mode unshaded, cull_disabled;

// MultiMesh props (trees, rocks, grass, flowers): face the camera like a billboard, keep each instance's scale
// (negative x scale = mirrored), and sway in the wind - the top moves, the base stays planted.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway = 0.05;
uniform float sway_speed = 1.6;
uniform float alpha_cut = 0.5;
// scene grade so painted props sit in the lit, fogged world instead of glowing on top of it
uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz) * sign(MODEL_MATRIX[0].x);
	float sy = length(MODEL_MATRIX[1].xyz);
	float top = 1.0 - UV.y;
	float phase = origin.x * 0.37 + origin.z * 0.23;
	float wind = sin(TIME * sway_speed + phase) * 0.7 + sin(TIME * sway_speed * 2.3 + phase * 1.7) * 0.3;
	VERTEX.x += wind * sway * top * top * 1.0 / max(abs(sx), 0.001);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx, INV_VIEW_MATRIX[1] * sy, INV_VIEW_MATRIX[2], vec4(origin, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (c.a < alpha_cut) {
		discard;
	}
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(vec3(l), c.rgb, saturation) * tint;
}
