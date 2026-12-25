shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform vec4 sun : source_color;
uniform vec4 shade : source_color;
uniform float portal_height;
uniform bool scorched = false;
uniform bool frozen = false;
uniform float power = 1.0;
uniform vec2 rise;
uniform vec2 activity;
uniform float clearance = 0.0;
varying float phase;

void vertex() {
	phase = dot(MODEL_MATRIX[3].xz, vec2(0.78, 0.44));
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	vec2 local = VERTEX.xy;
	local.x *= 1.32;
	local.y += (0.5 - UV.y) * 0.32 * portal_height;
	vec2 uv = (UV - 0.5) * 1.32 + 0.5;
	float bank = mix(rise.x, rise.y, step(0.5, uv.x));
	float slope = min(1.0, abs(uv.x - 0.5) / 0.39) * smoothstep(0.58, 0.94, uv.y);
	vec4 point = base + vec4(local, 0.0, 0.0);
	point.xyz += VIEW_MATRIX[1].xyz * bank * slope;
	point.xyz *= 1.0 - 0.62 / max(1.0, -base.z);
	POSITION = PROJECTION_MATRIX * point;
}

void fragment() {
	vec2 uv = (UV - 0.5) * 1.32 + 0.5;
	float t = TIME + phase;
	float clock = TIME * 0.76 + phase;
	float warning = activity.x;
	float release = activity.y;
	float energy = 0.24 + warning * 0.72 + release * 0.87;
	vec2 center = vec2(0.506, 0.568);
	vec2 axis = vec2(1.0, 0.866);
	vec2 q = (uv - center) * axis;
	float r = length(q);
	float a = atan(q.y, q.x);
	vec4 arch = LINEAR4(texture(atlas, region.xy + region.zw * clamp(uv, 0.002, 0.998), -0.35));
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) { arch.a = 0.0; }
	float red = smoothstep(0.012, 0.12, arch.r - max(arch.g, arch.b));
	vec3 light = mix(LINEAR4(shade).rgb, LINEAR4(sun).rgb, 1.0 - clamp(uv.y, 0.0, 1.0));
	vec3 paint = arch.rgb * mix(vec3(1.0), light, 0.54) * clamp(power, 0.49, 1.06);
	if (scorched) {
		float moss = smoothstep(0.01, 0.095, arch.g - max(arch.r*0.81, arch.b));
		paint = mix(paint, arch.g * vec3(0.51,0.086,0.041), moss);
	} else if (frozen) {
		float frost = smoothstep(0.007,0.095,arch.g-max(arch.r*0.81,arch.b));
		paint = mix(paint*vec3(0.82,0.97,1.18),vec3(0.03,0.08,0.16)+arch.g*vec3(0.85,1.11,1.4),frost);
	}
	// The masonry never rotates. Energy changes the light, not the phase of the spiral.
	float spin = clock + 1.4 * r + 0.08 * sin(3.0 * a + 1.8 * t + r * 12.0);
	vec2 whorl = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * q;
	vec2 sample_pos = center + whorl / axis;
	vec3 swirl = LINEAR4(texture(atlas, region.xy + region.zw * clamp(sample_pos, 0.0, 1.0), -0.3)).rgb;
	float cavity = 1.0 - smoothstep(0.215, 0.276, r);
	float edge = (1.0 - smoothstep(0.26, 0.32, r)) * red;
	float ribbon = pow(0.5 + 0.5 * sin(3.0 * a + 32.0 * r + 3.5 * t), 5.0);
	float rim = smoothstep(0.09, 0.27, r);
	float wake = r + 0.018 * sin(3.0 * a + 21.0 * r + t * 3.5);
	float shock = exp(-abs(wake - 0.32 * (1.0 - release)) * 36.0) * release;
	shock *= 0.11 + 1.27 * ribbon;
	vec3 fire = vec3(1.0, 0.064, 0.018);
	vec3 ring = mix(swirl, arch.rgb, smoothstep(0.183, 0.262, r));
	ring *= vec3(0.72, 0.60, 1.07) + energy * vec3(1.25, 1.0, 0.72);
	ring += fire * rim * (0.12 + ribbon * 0.26) * energy;
	ring += vec3(1.6, 0.38, 0.06) * (shock + energy * ribbon * ring.r * 0.66);
	ring += vec3(0.041, 0.002, 0.07) * (1.0 - rim);
	paint = mix(paint, ring, max(cavity, edge));
	paint += fire * energy * exp(-abs(r - 0.296) * 27.0) * smoothstep(0.25, 0.29, r) * 0.55;
	float keystone = length((uv - vec2(0.512, 0.14)) * vec2(1.17, 1.0));
	paint += vec3(1.0, 0.19, 0.037) * energy * (red * 0.71 + 0.15) * exp(-keystone * 11.0);
	float foot = smoothstep(0.839, 0.948, uv.y);
	paint *= 1.0 - 0.40 * foot;
	float threshold = smoothstep(0.895, 0.96, uv.y) * (1.0 - smoothstep(0.117, 0.21, abs(q.x)));
	float alpha = smoothstep(0.16, 0.78, arch.a) * (1.0 - threshold);
	// Flecks escaping the shoulders have a soft tail and an incandescent tip.
	vec2 grid = vec2(uv.x * 14.0, uv.y * 4.0 + t * 1.64);
	float seed = fract(sin(dot(floor(grid), vec2(23.7, 61.3))) * 2486.0);
	vec2 f = fract(grid) - vec2(0.5 + 0.24 * cos(seed * 33.0 + t * 2.7), 0.5);
	float ember = 1.0 - smoothstep(0.02, 0.16, length(f * vec2(1.38, 1.9)));
	ember *= step(0.57, seed) * smoothstep(0.20, 0.35, r) * (1.0 - smoothstep(0.47, 0.63, r));
	float aura = exp(-keystone * 10.0) * energy * 0.30;
	float shine = clamp(ember * (0.26 + energy) + aura, 0.0, 1.0);
	ALBEDO = mix(paint, vec3(2.3, 0.54, 0.064), shine);
	// Behind a departing wave, let the viewer see the road through the back of the gate.
	float veil = mix(0.63, 0.88, max(cavity, edge));
	veil *= 1.0 - 0.64 * smoothstep(0.84, 0.99, uv.y);
	ALPHA = max(alpha * (1.0 - clearance * veil), shine);
	ALBEDO = TO_SCREEN(ALBEDO);
}
