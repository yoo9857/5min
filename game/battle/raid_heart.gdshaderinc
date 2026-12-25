// One painted tree shared by the briefing and battlefield. Keep the roots and heart anchored.
// 2D 로도 쓴다 (screen_color.gdshaderinc 를 끼우지 않은 셰이더에서는 읽은 그대로)
#ifndef LINEAR4
#define LINEAR4(c) (c)
#endif
uniform sampler2D tree : source_color, filter_linear_mipmap, repeat_disable;

vec4 ward_heart(vec2 uv, float t, vec3 tint, float hp, float impact) {
	float life = smoothstep(0.0, 0.32, hp);
	float beat = 0.5 + 0.5*sin(t*2.45);
	float breeze = sin(t*1.87-uv.y*4.0) + 0.42*sin(3.6*t+uv.x*7.0);
	float canopy = (1.0-smoothstep(0.24,0.58,uv.y)) + 0.6*smoothstep(0.22,0.47,abs(uv.x-0.5))*(1.0-smoothstep(0.45,0.7,uv.y));
	vec2 wind = vec2(0.005*breeze, 0.004*sin(2.4*t+uv.x*8.0));
	vec4 bark = LINEAR4(texture(tree, uv + wind*canopy*life, -0.42));
	vec2 core = (uv-vec2(0.493,0.539))/vec2(0.068,0.098);
	float radius = abs(core.x)+abs(core.y);
	float stone = 1.0-smoothstep(0.88,1.21,radius);
	float aura = exp(-0.46*dot(core,core));
	float hit = abs(impact);
	vec3 light = mix(tint, impact > 0.0 ? vec3(1.35,0.10,0.02) : vec3(0.13,1.5,0.52), hit);
	// The glow travels up the orange fissures, leaving the red foliage untouched.
	float ember = smoothstep(0.12,0.42,bark.r-bark.b)*smoothstep(0.35,0.61,uv.y);
	float flow = 0.5+0.5*sin(4.1*t+uv.y*23.0+uv.x*8.0);
	vec3 rgb = bark.rgb + vec3(0.50,0.083,0.008)*ember*flow;
	float luma = dot(rgb,vec3(0.22,0.69,0.09));
	float warning = 1.0-smoothstep(0.22,0.88,hp);
	rgb = mix(rgb, (luma+0.28)*light, max(warning,hit)*stone);
	rgb += light*((0.10+0.28*beat+hit)*aura+0.17*hit*(1.0-uv.y));
	rgb = mix(vec3(0.39,0.33,0.41)*luma,rgb,0.25*step(0.001,hp)+0.75*life);
	return vec4(rgb, bark.a);
}
