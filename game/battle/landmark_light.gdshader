shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

void fragment() {
	vec2 p = (UV-0.5)*vec2(5.5,4.0);
	// UV2.x is the same whole number at every vertex, but interpolation across the triangle can land a hair off it
	// (6.9999995), so round it to an int first: comparing the raw float switched the light on and off per pixel.
	int kind = int(round(abs(UV2.x)));
	vec2 q = p*vec2(kind==5 ? 1.39 : 1.0,1.0);
	float contact = 1.0-smoothstep(0.25,1.39,length((q-vec2(0.0,0.14))*vec2(1.0,2.21)));
	vec2 cast = q-vec2(0.44,0.40);
	cast.x -= cast.y*0.49;
	float penumbra = 1.0-smoothstep(0.20,1.47,length(cast));
	float ao = 0.58*contact+0.24*penumbra;
	vec3 light = vec3(0.008,0.021,0.027);
	float glow = 0.0;
	if (kind >= 17) {
		// 전쟁터: 까닭 없는 빛은 두지 않는다 (불빛은 WarField 의 빛 웅덩이). 무거운 몸의 접지 그늘만
		light = vec3(0.012,0.008,0.020);
		ao = min(0.86, ao * 1.34);
	} else if (kind >= 11) {
		light = vec3(0.033,0.080,0.17);
		ao *= 0.86;
		float x = kind == 11 ? -0.81 : (kind == 13 ? -0.27 : 0.02);
		float pool = 1.0-smoothstep(0.03,1.44,length((p-vec2(x*sign(UV2.x),0.41))*vec2(0.81,1.15)));
		if (kind != 12 && kind != 16) {
			glow = pool*pool*(0.33+0.046*sin(2.65*(TIME+UV2.y)));
			light = mix(light,vec3(1.29,0.61,0.085),glow/max(ao+glow,0.0001));
		}
	} else if (kind==5 || kind==6 || kind==7) {
		float t = TIME+UV2.y;
		float lantern = 0.56+0.17*sin(t*2.65)+0.06*sin(t*13.0);
		vec2 lamp = kind==5 ? vec2(0.89,0.19) : vec2(0.69,0.38);
		lamp.x *= sign(UV2.x);
		vec2 d = (p-lamp)*vec2(0.85,1.03);
		float pool = 1.0-smoothstep(0.12,1.51,length(d));
		glow = pool*pool*lantern*(kind==5 ? 0.39 : 0.58);
		vec3 tint = kind==7 ? vec3(0.48,0.19,1.0) : vec3(1.22,0.50,0.049);
		light = mix(light,tint,glow/max(ao+glow,0.0001));
	}
	ALBEDO = light;
	ALPHA = clamp(ao+glow,0.0,0.85);
	ALBEDO = TO_SCREEN(ALBEDO);
}
