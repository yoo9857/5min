shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Coordinates inside each frame, with the painted stonework anchored to the ground.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform int kind;
uniform bool flip;
uniform vec4 sun : source_color;
uniform vec4 shade : source_color;
uniform float power = 1.0;
uniform vec2 activity;
varying float phase;

void vertex() {
	phase = MODEL_MATRIX[3].x * 0.78 + MODEL_MATRIX[3].z * 0.44;
	vec4 center = VIEW_MATRIX * MODEL_MATRIX[3];
	// A shallow view-space inset keeps the painted foot from sinking into the bank.
	vec4 point = center + vec4(VERTEX.xy, 0.0, 0.0);
	point.xyz *= 1.0 - 0.52 / max(1.0, -center.z);
	POSITION = PROJECTION_MATRIX * point;
}

void fragment() {
	vec2 uv = vec2(flip ? 1.0 - UV.x : UV.x, UV.y);
	float t = TIME + phase;
	float breath = 0.5 + 0.5 * sin(t * 2.65);
	vec2 q = (uv - vec2(0.5, 0.568)) * vec2(1.0, 0.89);
	float radius = length(q);
	vec2 still_uv = uv;
	if (kind == 0) {
		// Blend the two colours after sampling. Blending the coordinates pinches the ring every half turn.
		float spin = TIME * 0.64 + 0.24 * activity.y;
		vec2 vortex = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * q;
		uv = vec2(0.5, 0.568) + vortex * vec2(1.0, 1.124);
	} else if (kind == 1) {
		// Lift the suspended gem inside the two gold prongs.
		float gem = 1.0 - smoothstep(0.16, 0.19, abs(uv.x - 0.485) + abs(uv.y - 0.27) * 0.63);
		uv.y += gem * 0.013 * sin(t * 2.1);
	} else if (kind == 4) {
		uv.y += smoothstep(0.52, 0.94, uv.x) * (1.0 - smoothstep(0.16, 0.29, uv.y)) * 0.023 * sin(4.0*t - uv.x*9.0);
	} else if (kind == 8) {
		uv.x += (0.004 * sin(t*1.76 + uv.y*7.0) + 0.002 * sin(t*3.5 + uv.x*5.0)) * (1.0-smoothstep(0.3,0.62,uv.y));
	}
	vec4 src = texture(atlas, region.xy + clamp(uv, vec2(0.006), vec2(0.994)) * region.zw, -0.48);
	if (kind == 0) {
		uv = still_uv;
		vec4 door = texture(atlas, region.xy + clamp(uv, vec2(0.006), vec2(0.994)) * region.zw, -0.48);
		src = mix(src, door, smoothstep(0.165, 0.259, radius));
	}
	if (src.a < 0.42) { discard; }
	vec3 light = mix(vec3(1.0), mix(shade.rgb, sun.rgb, 1.0-uv.y), 0.42);
	vec3 ink = src.rgb * light * clamp(power, 0.56, 1.08);
	ink *= 1.0 - 0.28 * smoothstep(0.72, 1.0, uv.y);
	if (kind == 0) {
		float core = 1.0 - smoothstep(0.224, 0.309, radius);
		float ruby = smoothstep(0.08,0.43,src.r - max(src.g,src.b));
		float burst = activity.y;
		float wave = 1.0 - smoothstep(0.01,0.065,abs(radius - 0.31*(1.0-burst)));
		ink *= 0.87 + 0.16*breath;
		ink += vec3(1.0,0.036,0.012) * ruby * (0.21 + breath*0.28 + activity.x + burst);
		ink += vec3(1.55,0.27,0.09) * core * burst * (wave + 0.22);
	} else if (kind == 1 || kind == 10 || kind == 7) {
		float luminous = kind == 7 ? src.b - src.g : min(src.g,src.b) - src.r;
		float glint = 1.0 - smoothstep(0.008, 0.073, abs(uv.y + 0.28*uv.x - fract(t*0.31)*1.75));
		ink += src.rgb * smoothstep(0.09,0.48,luminous) * (0.37 + 0.45*breath + 1.65*glint);
	} else if (kind == 5 || kind == 6 || kind == 8 || kind == 2) {
		vec2 lamp = kind == 5 ? vec2(0.847,0.35) : vec2(0.79,0.817);
		float glow = kind == 8 ? smoothstep(0.48,0.96,src.g)*src.r : 1.0-smoothstep(0.02,0.22,distance(uv,lamp));
		if (kind == 2) { glow = 0.32 * src.r * smoothstep(0.35, 0.7, src.g); }
		ink += vec3(1.0,0.48,0.095)*glow*(0.44+0.24*breath+0.075*sin(13.0*t));
	}
	ALBEDO = ink;
}
