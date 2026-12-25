shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D lattice : filter_linear, repeat_enable;
uniform sampler2D basalt : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 beat;
uniform float dawn;
varying vec2 at;
varying float bank;

void vertex() {
	at = VERTEX.xz;
	bank = max(smoothstep(4.6,10.1,abs(at.x)),smoothstep(-7.8,-3.4,at.y));
}

void fragment() {
	float t = beat.x;
	vec2 drift = vec2(-0.088,-0.11)*t;
	float n = texture(lattice, at*0.006 - t*0.00056).r;
	float veins = texture(lattice, (at+drift*1.22+0.33*n)*0.014).r;
	vec2 uv = at+drift+0.33*vec2(veins,n);
	float scoria = texture(lattice, (uv+0.28*veins)*0.038).r;
	vec3 plate = LINEAR4(texture(basalt,uv*0.17 + vec2(n,scoria)*0.012)).rgb;
	float v = dot(plate,vec3(0.29,0.48,0.23));
	float fissure = 1.0-smoothstep(0.036,0.126,v);
	float flux = veins*0.27 + n*0.31 + scoria*0.11 + fissure*0.45;
	float crust = smoothstep(0.45,0.52, flux);
	vec3 color = mix(vec3(0.031,0.007,0.023), vec3(0.56,0.028,0.002), smoothstep(0.22,0.47,flux));
	color = mix(color,vec3(1.42,0.16,0.004),crust);
	color += vec3(0.96,0.52,0.05)*smoothstep(0.54,0.76,flux);
	vec3 cooled = vec3(0.019,0.011,0.034) + plate * vec3(0.17,0.11,0.17);
	cooled += vec3(0.18,0.016,0.009) * smoothstep(0.56,0.86,flux);
	float fold = abs(veins+0.21*scoria+0.14*n-0.65);
	float seam = 1.0-smoothstep(0.008,0.075,fold);
	float raft = smoothstep(0.11,0.22,fold)*smoothstep(0.36,0.67,scoria);
	color = mix(color,cooled*2.1,raft*0.87);
	color += vec3(1.39,0.53,0.047)*seam*smoothstep(0.23,0.73,flux);
	vec3 molten = color * (0.302 + 0.132*beat.z + beat.y*0.036);
	ALBEDO = mix(cooled,molten,bank)*(1.0-0.81*dawn);
	ALBEDO = TO_SCREEN(ALBEDO);
}
