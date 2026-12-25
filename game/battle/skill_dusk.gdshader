shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://core/screen_color.gdshaderinc"

// The light of a great skill on everything around it, in one pass over the finished field: away from the skill the
// world falls into dusk, and at the decisive blow the skill's own colour washes over the ground and the units near it.
// Instance data: x = dusk 0..1, y = light 0..1, z = radius of the skill in world units.
varying flat vec4 fx;
varying flat vec3 hue;
varying flat vec2 heart;
varying flat float unit;
varying vec2 here;

void vertex() {
	fx = INSTANCE_CUSTOM;
	hue = COLOR.rgb;
	vec4 view = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	vec4 at = PROJECTION_MATRIX * view;
	heart = at.xy / at.w;
	unit = abs(PROJECTION_MATRIX[1][1] / at.w);
	here = VERTEX.xy * 2.0;
	POSITION = vec4(here, 0.5, 1.0);
}

void fragment() {
	vec2 far = here - heart;
	far.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	float d = length(far * vec2(1.0, 1.25)) / (unit * fx.z);
	float dusk = fx.x * smoothstep(0.75, 2.6, d);
	float wash = fx.y * exp(-d * d * 0.85);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// This renderer blends in screen colour, where the same light adds more and the same dusk takes more.
	wash *= 0.42;
	dusk *= 0.72;
#endif
	ALPHA = clamp(dusk + wash * 0.12, 0.0, 1.0);
	ALBEDO = hue * wash + vec3(0.012, 0.012, 0.03) * dusk;
	ALBEDO = TO_SCREEN(ALBEDO);
}
