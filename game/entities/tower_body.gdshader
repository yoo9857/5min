shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, shadows_disabled;

uniform sampler2D sprite_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 grade : source_color = vec4(0.93, 0.91, 0.85, 1.0);
uniform vec4 energy_color : source_color = vec4(1.0, 0.62, 0.20, 1.0);
uniform vec4 flash_color : source_color = vec4(1.0, 0.92, 0.72, 1.0);
uniform float surge_pos = 0.2;
uniform float surge_amp = 0.0;
uniform float surge_glow = 0.0;
uniform float lean = 0.0;
uniform float kick_x = 0.0;
uniform float hop_y = 0.0;
uniform float flash = 0.0;
uniform float alpha_mult = 1.0;

void vertex() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float band = exp(-pow((h - surge_pos) / 0.16, 2.0));
	float bulge = 1.0 + band * surge_amp;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec2 local_xy = vec2(VERTEX.x * sx * bulge, VERTEX.y * sy);
	local_xy.x += lean * h * h * sy * 2.1 + kick_x;
	local_xy.y += hop_y;
	vec3 origin_view = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec3 view_pos = origin_view + vec3(local_xy.x, local_xy.y, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(view_pos, 1.0);
}

void fragment() {
	vec4 tex = texture(sprite_tex, UV);
	if (tex.a < 0.05) {
		discard;
	}
	vec3 col = tex.rgb * grade.rgb;
	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float ink_keep = smoothstep(0.06, 0.24, luma);
	if (surge_glow > 0.005) {
		float h = clamp(1.0 - UV.y, 0.0, 1.0);
		float band = exp(-pow((h - surge_pos) / 0.14, 2.0));
		vec2 px = vec2(dFdx(UV.x), dFdy(UV.y)) * 3.0;
		float inner_a = min(
			min(texture(sprite_tex, UV + vec2(px.x, 0.0)).a, texture(sprite_tex, UV - vec2(px.x, 0.0)).a),
			min(texture(sprite_tex, UV + vec2(0.0, px.y)).a, texture(sprite_tex, UV - vec2(0.0, px.y)).a)
		);
		float rim = 1.0 - smoothstep(0.15, 0.85, inner_a);
		float power = band * surge_glow;
		col = mix(col, energy_color.rgb * 1.38, clamp(power * (0.34 * ink_keep + 0.52 * rim), 0.0, 0.78));
		col += energy_color.rgb * power * (0.28 * ink_keep + 0.45 * rim);
	}
	if (flash > 0.005) {
		col = mix(col, flash_color.rgb * 1.25, clamp(flash * 0.44 * ink_keep, 0.0, 0.55));
		col += flash_color.rgb * flash * 0.22 * ink_keep;
	}
	ALBEDO = col;
	ALPHA = tex.a * alpha_mult;
}
