shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"
uniform sampler2D basalt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaza : source_color, filter_linear_mipmap, repeat_disable;
uniform float deck_y;
uniform float rail_offset;
uniform vec4 signal_state;
varying vec3 at;
varying float sun;
varying float upward;
varying vec3 world_at;

void vertex() {
	at = VERTEX;
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	upward = NORMAL.y;
	sun = max(0.0,dot(NORMAL,vec3(-0.51,0.75,0.42)));
}

void fragment() {
	vec2 p = at.xz - at.y*vec2(0.19,0.53);
	vec3 slab = LINEAR4(texture(basalt,p*0.28,-0.48)).rgb;
	float chips = smoothstep(0.026,0.197,dot(slab,vec3(0.26,0.56,0.18)));
	vec3 worn = LINEAR4(texture(plaza,p*vec2(0.21,0.097)+0.5,-0.27)).rgb;
	float grain = smoothstep(0.15,0.58,worn.r);
	float height = at.y-deck_y;
	float side = abs(at.x);
	float run = fract(0.18*at.z-0.85*signal_state.x);
	float wave = 1.0-smoothstep(0.0,0.34,abs(run-0.50));
	float active_side = float(signal_state.y > 2.5 || (world_at.x < 0.0) == (signal_state.z < 0.5)) * signal_state.w;
	float pulse = active_side*(0.32+0.68*wave);
	float kind = UV2.x;
	float cap = smoothstep(0.4,0.86,upward);
	float bounce = smoothstep(1.12,1.71,side)*(1.0-smoothstep(-0.55,0.17,height));
	vec3 amber = vec3(1.0,0.32,0.032);
	vec3 bronze = vec3(0.60,0.29,0.065)*(0.47+0.41*chips+0.30*grain);
	vec3 color = COLOR.rgb * vec3(0.48,0.49,0.67) * (0.43+0.51*chips+0.20*grain);
	color += cap*vec3(0.026,0.021,0.044)*chips;
	if (kind > 10.5) {
		float line = abs(side-rail_offset);
		float channel = 1.0-smoothstep(0.025,0.044,line);
		color = bronze*(0.82-0.68*channel);
		color += amber*channel*cap*(0.12+1.68*pulse);
	} else if (kind > 9.5) {
		color *= 0.58+0.31*smoothstep(-0.30,0.04,height);
		color += bronze*0.10*smoothstep(-0.037,0.046,height);
	} else if (kind > 8.5) {
		vec2 pylon = abs(UV-0.5);
		float bezel = pylon.x+0.73*pylon.y;
		float mark = 1.0-smoothstep(0.016,0.046,abs(bezel-0.265));
		color *= 0.47+0.53*smoothstep(0.19,0.42,bezel);
		color += bronze*mark*0.78;
		color += amber*(0.36+pulse)*(1.0-smoothstep(0.08,0.14,bezel));
	} else if (kind > 7.5) {
		color += amber*cap*(0.034+0.14*pulse);
	} else if (kind > 5.5) {
		float depth = mix(UV.x*0.31,0.31+UV.x*0.69,step(0.0,upward));
		float facet = 0.15+0.70*sun+0.07*chips;
		float rim = 1.0-smoothstep(0.0,0.075,min(UV.y,1.0-UV.y));
		float crest = 1.0-smoothstep(0.0,0.042,abs(depth-0.31));
		float core = 1.0-smoothstep(0.0,0.50,abs(depth-0.39));
		float gleam = 1.0-smoothstep(0.0,0.13,abs(depth-0.55+UV.y*0.20));
		vec3 gem = mix(vec3(0.26,0.002,0.004),vec3(1.21,0.16,0.004),facet);
		gem += vec3(1.0,0.50,0.05)*(rim*0.55+crest*0.50+core*(0.36+pulse));
		gem += vec3(1.0,0.82,0.42)*gleam*facet*facet;
		color = mix(gem,vec3(1.38,0.88,0.28),smoothstep(0.77,1.0,depth));
	} else if (kind > 3.5) {
		color = COLOR.rgb * vec3(1.15,1.08,0.88)*(0.55+0.55*chips+0.32*grain);
		color += vec3(0.16,0.12,0.055)*(1.0-smoothstep(0.0,0.20,abs(UV.x-0.82)));
	}
	if (kind < 5.5 || kind > 7.5) {
		color *= 0.54+0.82*sun;
		color += vec3(0.23,0.04,0.007)*bounce;
		color += amber*smoothstep(0.35,0.81,height)*(0.18+0.25*pulse);
	}
	ALBEDO = color;
	ALBEDO = TO_SCREEN(ALBEDO);
}
