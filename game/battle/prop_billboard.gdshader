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
uniform vec4 leaf : source_color = vec4(0.5, 0.74, 0.34, 1.0);
uniform float exposure = 1.0;
varying float patch;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz) * sign(MODEL_MATRIX[0].x);
	float sy = length(MODEL_MATRIX[1].xyz);
	float top = 1.0 - UV.y;
	float phase = origin.x * 0.37 + origin.z * 0.23;
	patch = 0.5 + 0.5 * sin(phase + 2.8 * sin(origin.z * 0.4));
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
	float greens = smoothstep(0.02, 0.18, c.g - c.b) * smoothstep(-0.09, 0.075, c.g - 0.78 * c.r);
	vec3 foliage = l * 3.35 * leaf.rgb * mix(vec3(0.73,0.96,1.19), vec3(1.21,1.03,0.78), patch);
	vec3 paint = mix(mix(vec3(l), c.rgb, saturation), foliage, 0.85 * greens);
	ALBEDO = paint * tint * exposure * mix(vec3(0.60, 0.71, 0.78), vec3(1.1,1.06,1.0), 1.0-UV.y);
}
