shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

#include "res://game/entities/hero_reveal.gdshaderinc"

varying flat vec3 hero;
varying vec3 world;
uniform sampler2D noise_lattice : filter_linear, repeat_enable;

float grain(vec2 p) {
	vec2 f = fract(p);
	return texture(noise_lattice,(floor(p)+f*f*(3.0-2.0*f)+0.5)/vec2(textureSize(noise_lattice,0))).r;
}

void vertex() {
	hero = hero_veil_view(VIEW_MATRIX);
	world = VERTEX;
	if (UV2.x == 3.0) {
		VERTEX.x += 0.081*UV.y*sin(TIME*8.7+VERTEX.x*5.1);
		VERTEX.y += 0.088*UV.y*sin(TIME*12.0+VERTEX.z*7.4);
	}
}

void fragment() {
	if (hero_reveal.w > 0.0) {
		float d = hero_veil_d(VERTEX,hero);
		if (d < 1.0 && hero_veil_alpha(d) < fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(0.06711,0.00584))))) {
			discard;
		}
	}
	vec3 paint = COLOR.rgb;
	float t = UV2.x;
	float edge = min(UV.x,1.0-UV.x);
	float seam = 1.0-smoothstep(0.0,0.061,edge);
	vec2 brush = world.xz+world.y*vec2(0.72,1.62);
	float flake = grain(brush*19.0);
	float mottling = grain(brush*5.1+0.55*flake);
	float wear = 0.46*flake+0.54*mottling;
	float patina = sin(world.x*12.0+world.z*18.3+sin(24.0*world.y)+1.92*mottling);
	if (t < 0.5) {
		float lip = smoothstep(0.79,0.96,UV.y+0.22*(wear-0.5));
		float frost = smoothstep(0.52,0.68,paint.b);
		paint *= (0.22 + 0.43*UV.y + 0.07*patina + 0.71*wear)*(1.0-0.37*seam);
		paint += vec3(0.106,0.125,0.17)*lip*wear;
		paint = mix(paint,mix(vec3(0.31,0.5,0.76),vec3(0.98,1.0,1.05),0.38*UV.y+0.71*wear),frost*0.86);
	} else if (t < 1.5) {
		float split = fract(world.y*1.3+world.x*0.91+0.42*world.z+0.039*flake);
		float crack = smoothstep(0.954,0.993,split)*smoothstep(0.27,0.67,mottling);
		float band = smoothstep(0.69,0.97,split);
		float highlight = smoothstep(0.92,1.0,sin(world.y*3.6+world.x*1.9-TIME*1.35));
		paint *= (0.26+0.88*UV.y+0.41*wear)*(0.58+0.38*band+0.26*mottling);
		paint += vec3(0.18,0.62,0.97)*(seam*0.54+0.28*band+0.36*crack);
		paint += vec3(0.61,0.79,0.95)*(seam*0.62+0.25*flake)*highlight;
	} else if (t < 2.5) {
		float shine = smoothstep(0.74,1.0,sin(5.1*UV.x+world.y*2.3+wear));
		paint *= 0.22+0.38*UV.y+0.57*wear;
		paint += vec3(0.51,0.33,0.096)*(0.23*seam+shine);
	} else {
		float flicker = 0.89 + 0.11*sin(TIME*6.6+world.x*3.3);
		paint *= flicker;
		if (t < 3.5) {
			float hot = clamp(1.0-UV.y+0.42*mottling-0.22,0.0,1.0);
			paint = mix(vec3(1.0,0.095,0.008),vec3(1.0,0.89,0.29),hot*flicker);
		} else {
			paint += vec3(0.54,0.21,0.035)*smoothstep(0.01,0.4,edge);
		}
	}
	ALBEDO = paint;
	ALBEDO = TO_SCREEN(ALBEDO);
}
