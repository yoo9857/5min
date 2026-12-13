shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D frame : filter_linear_mipmap, repeat_disable;
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform float center;
uniform float strength;

// Leave room for the rim even on the tightly cropped head sprites.
void vertex() {
	VERTEX.xy += (VERTEX.xy - vec2(0.0, center)) * 0.16;
	UV += (UV - cell.xy - cell.zw * 0.5) * 0.16;
}

float opacity(vec2 p) {
	vec2 inset = min(p - cell.xy, cell.xy + cell.zw - p);
	return texture(frame, p).a * step(0.0, min(inset.x, inset.y));
}

void fragment() {
	// A wide viewport can contain several heroes side by side.
	float span = max(1.0, min(VIEWPORT_SIZE.x, VIEWPORT_SIZE.y) / 360.0);
	vec2 x = dFdx(UV) * span;
	vec2 y = dFdy(UV) * span;
	float edge = max(max(opacity(UV + x), opacity(UV - x)), max(opacity(UV + y), opacity(UV - y)));
	ALBEDO = vec3(0.42, 0.97, 1.0);
	ALPHA = smoothstep(0.12, 0.87, edge) * strength;
}
