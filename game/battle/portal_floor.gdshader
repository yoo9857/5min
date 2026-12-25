shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform vec2 inward;
uniform vec2 activity;

void fragment() {
	vec2 p = UV;
	float ground_r = length(p * vec2(1.0, 1.25));
	if (ground_r > 0.92) { discard; }
	float t = TIME;
	float power = 0.28 + 0.065 * sin(t * 2.7) + activity.x * 0.55 + activity.y * 0.72;
	float along = dot(p, inward);
	float side = dot(p, vec2(-inward.y, inward.x));
	float shadow = (1.0 - smoothstep(0.21, 0.61, length(p * vec2(1.0, 2.24)))) * 0.80;
	float foot = length(vec2(abs(p.x) - 0.35, p.y - 0.032) * vec2(1.0, 1.52));
	shadow = max(shadow, (1.0 - smoothstep(0.06, 0.21, foot)) * 0.90);
	float pool = 1.0 - smoothstep(0.045, 0.33, length((p - vec2(0.0, 0.033)) * vec2(1.0, 1.55)));
	float spill = 1.0 - smoothstep(0.0, 0.54, length(vec2(side * 2.14, along - 0.12)));
	float noise = sin(p.y * 127.0 + sin(p.x * 37.0) * 3.2 + sin(p.x * 77.0 + t * 2.0));
	float reflection = power * (0.80 * pool + 0.42 * spill) * (0.87 + 0.13 * noise);
	float wave_r = length(vec2(side * 1.16, along - 0.09)) + 0.006 * noise;
	float wave = 1.0 - smoothstep(0.0, 0.048, abs(wave_r - 0.64 * (1.0 - activity.y)));
	float flicker = smoothstep(-0.85, 0.85, noise + 0.48 * cos(side * 39.0 + t * 3.1));
	wave *= activity.y * (0.13 + 0.58 * flicker) * smoothstep(-0.07, 0.16, along);
	float seam = exp(-abs(length((p - vec2(0,0.015)) * vec2(1,2.6)) - 0.18) * 55.0);
	float ember = (wave + seam * pool * power) * (0.91 + 0.09 * noise);
	ALBEDO = vec3(0.017, 0.006, 0.026) + vec3(0.91, 0.032, 0.012) * reflection + vec3(1.6, 0.33, 0.046) * ember;
	ALPHA = clamp(max(shadow, reflection * 0.76 + ember), 0.0, 0.95);
	ALBEDO = TO_SCREEN(ALBEDO);
}
