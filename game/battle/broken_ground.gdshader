shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// Ground broken by the blow of a boss or an elite (foe_scars.gd). Angular cracks jump out from the point of impact within
// a few frames, the monster's light burns deep inside them and dies down, and the dark seams stay a moment before they
// fade. The depth test stays on, so units and props standing in front cover it. No rim, no ring.
varying flat vec4 fx;
varying flat vec3 hue;

const int SEAMS = 7;

void vertex() {
	fx = INSTANCE_CUSTOM;
	hue = COLOR.rgb;
}

float hash(float p) {
	return fract(sin(p * 48.21) * 1547.51);
}

// A crack turns at sharp corners: straight pieces between random offsets.
float kinks(float along, float key) {
	float q = along * 5.2;
	float i = floor(q);
	return mix(hash(i + key), hash(i + 1.0 + key), q - i) - 0.5;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.7;
	float r = length(p);
	if (r > 1.34) {
		discard;
	}
	float t = fx.x;
	float seed = fx.y * 9.0;
	float aa = clamp(fwidth(r) * 0.8, 0.003, 0.03);
	float jump = 1.0 - pow(1.0 - clamp(t / 0.08, 0.0, 1.0), 3.0);
	float heat = 1.0 - smoothstep(0.03, 0.46, t);
	float stay = 1.0 - smoothstep(0.5, 1.0, t);
	float seam = 9.0;
	for (int i = 0; i < SEAMS; i++) {
		float key = float(i) * 17.0 + seed;
		float turn = (float(i) + 0.8 * hash(key)) * TAU / float(SEAMS);
		vec2 way = vec2(cos(turn), sin(turn));
		float along = dot(p, way);
		float across = dot(p, vec2(-way.y, way.x)) - kinks(along, key) * 0.3 * smoothstep(0.02, 0.3, along);
		float far = (0.5 + 0.62 * hash(key + 3.7)) * jump;
		float left = clamp(1.0 - along / max(0.01, far), 0.0, 1.0);
		float width = 0.03 + 0.05 * left * left;
		float line = abs(across) - width * (0.25 + 0.75 * left);
		float from = far * (0.3 + 0.25 * hash(key + 5.1));
		float side = hash(key + 7.9) > 0.5 ? 1.0 : -1.0;
		float out_ = along - from;
		float twig = abs(across - side * out_ * 0.9) - 0.02 * left;
		line = min(line, out_ > 0.0 ? twig : 9.0);
		line = max(line, max(along - far, -along));
		seam = min(seam, line);
	}
	float cut = 1.0 - smoothstep(-aa, aa, seam);
	float inside = smoothstep(0.0, 0.022, -seam);
	float lip = (1.0 - smoothstep(0.004, 0.026, seam)) * (1.0 - cut);
	float glow = exp(-max(seam, 0.0) * 23.0) * heat;
	float pit = (1.0 - smoothstep(0.05, 0.1 + 0.42 * jump, r + 0.2 * kinks(r * 2.0, seed))) * 0.34;
	vec3 molten = mix(hue * 1.25, mix(hue, vec3(1.0), 0.55) * 1.7, inside * heat);
	float lit = clamp(cut * inside * heat * 1.15 + glow * 0.5, 0.0, 1.0);
	float dark = max(max(cut * 0.9, lip * 0.34), pit) * stay;
	float cover = lit + dark * (1.0 - lit);
	ALBEDO = mix(vec3(0.02, 0.016, 0.022), molten, lit / max(0.0001, cover));
	ALPHA = clamp(cover, 0.0, 0.95) * (1.0 - smoothstep(1.1, 1.33, r));
	ALBEDO = TO_SCREEN(ALBEDO);
}
