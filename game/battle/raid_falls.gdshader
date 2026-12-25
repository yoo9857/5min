shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
uniform sampler2D lattice : filter_linear, repeat_enable;
uniform vec4 beat;
uniform float release;

// The ribbons shear sideways and accelerate over the lip. Break up the hot core with strips of black crust.
void fragment() {
	float t = beat.x;
	float v = UV.y;
	float x = UV.x + 0.032 * (texture(lattice,vec2(13.0*UV.x,4.0*v-t*2.3)/256.0).r-0.5);
	float s = texture(lattice, vec2(x*12.0, v*3.2-t*2.8)/256.0).r;
	float streak = texture(lattice, vec2(x*35.0+0.7*s,v*5.0-t*4.4)/256.0).r;
	float jet = texture(lattice, vec2(39.0+x*83.0,v*10.0-t*9.0)/256.0).r;
	float edge = min(x,1.0-x) - 0.076*s - 0.061*streak;
	float lip = min(1.0,smoothstep(0.012,0.28,v+0.16*(s-0.69)));
	float mist = smoothstep(0.82,0.99,v+0.052*streak);
	float rim = smoothstep(0.0,0.16,edge);
	float wake = smoothstep(0.72,1.0,v);
	float heat = s*0.39 + streak*0.43 + jet*0.18 + 0.075*wake;
	vec3 bed = mix(vec3(0.085,0.006,0.015),vec3(0.78,0.045,0.004),smoothstep(0.23,0.55,heat));
	bed += vec3(0.93,0.22,0.006)*smoothstep(0.49,0.78,heat);
	bed += vec3(0.49,0.37,0.063)*smoothstep(0.68,0.89,heat);
	float retreat = 1.0-0.8*release;
	float swell = 0.46+0.54*smoothstep(0.12,0.63,s+0.19*streak);
	ALBEDO = bed * vec3(1.0,0.75,0.49) * retreat * (0.20 + 0.105*wake + 0.048*beat.y + 0.137*beat.z)*swell;
	ALPHA = (0.8 + 0.2*rim)*rim*lip*(1.0-mist);
	ALBEDO = TO_SCREEN(ALBEDO);
}
