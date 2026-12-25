shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// The painted pieces a hero's skill throws out of the ground (ice, rock, thorn vines, void crystal), one atlas for all.
// They are solid like the props around them: alpha scissor, depth written, the same pull towards the camera, so units
// and trees stand in front of or behind them by where their feet are.
// The skill is the light source: the side facing it and the foot catch its colour, the far side falls into shade.
// Instance data (colour alpha = which side the light is on, 0 left, 1 right): x = cell, y = how far it has risen (0 buried, 1 out), z = how much of it has crumbled, w = glow of birth.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lattice : filter_linear, repeat_enable;
uniform vec2 grid = vec2(6.0, 5.0);
uniform float pull = 0.0;
varying flat vec4 fx;
varying flat vec4 hue;

void vertex() {
	fx = INSTANCE_CUSTOM;
	hue = COLOR;
	vec3 root = MODEL_MATRIX[3].xyz;
	root += normalize(INV_VIEW_MATRIX[3].xyz - root) * pull;
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xy;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(root, 1.0) + vec4(p, 0.0, 0.0));
}

float n(vec2 p) {
	vec2 b = fract(p);
	return textureLod(lattice, (floor(p) + b * b * (3.0 - 2.0 * b) + 0.5) / 256.0, 0.0).r;
}

void fragment() {
	float up = 1.0 - UV.y;
	// The piece slides up through the ground line, which is broken rather than cut straight.
	vec2 uv = vec2(UV.x, UV.y - (1.0 - fx.y));
	// Ink leaves the ground as a sheet: its painted foot ends in a point, so more of it is torn off.
	float bury = floor(fx.x / grid.x) > 3.5 ? 0.1 + 0.16 * n(vec2(UV.x * 7.0 + fx.x, 1.9)) : 0.035 * n(vec2(UV.x * 11.0 + fx.x, 3.7));
	if (uv.y < 0.0 || up < bury) {
		discard;
	}
	// The sixth row does not exist in the atlas: it is the ink splashes read as water.
	bool water = fx.x > grid.x * grid.y - 0.5;
	vec2 at = (vec2(mod(fx.x, grid.x), min(floor(fx.x / grid.x), grid.y - 1.0)) + clamp(uv, vec2(0.012), vec2(0.988))) / grid;
	vec4 c = LINEAR4(texture(atlas, at));
	vec2 q = uv * vec2(5.0, 6.5) + fx.x * 3.7;
	float left = 0.62 * n(q) + 0.38 * n(q * 2.4 + 5.0) - fx.z * 1.12;
	if (fx.z > 0.001 && left < 0.0) {
		discard;
	}
	float burn = fx.z > 0.001 ? 1.0 - smoothstep(0.0, 0.1, left) : 0.0;
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	if (water) {
		float shine = smoothstep(0.004, 0.2, l);
		c.rgb = mix(hue.rgb * vec3(0.16, 0.42, 0.6), hue.rgb * 0.9 + vec3(0.02, 0.07, 0.1), smoothstep(0.05, 0.75, up + 0.25 * shine));
		c.rgb = mix(c.rgb, vec3(0.86, 0.97, 1.0), smoothstep(0.35, 0.95, shine));
		l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	}
	float flash = clamp(fx.w, 0.0, 1.0);
	float ember = pow(flash, 0.22);
	float facing = (uv.x - 0.5) * (hue.a * 4.0 - 2.0);
	float lit = smoothstep(-0.7, 0.75, facing);
	vec3 paint = c.rgb * mix(0.4, 1.0, smoothstep(0.0, 0.3, up)) * mix(0.62, 1.12, lit);
	paint += hue.rgb * ember * (0.55 * exp(-up * 5.0) + 0.5 * lit * lit * l);
	paint = mix(paint, paint * 0.5 + hue.rgb * (0.25 + 1.8 * l) + vec3(0.55 * l * l), flash * 0.72);
	paint = mix(paint, hue.rgb * (0.5 + 1.6 * l) + vec3(0.2 * l), burn);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = at * vec2(textureSize(atlas, 0));
	ALBEDO = paint;
	ALBEDO = TO_SCREEN(ALBEDO);
}
