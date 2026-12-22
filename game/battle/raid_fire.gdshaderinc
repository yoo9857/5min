// RGBA 채널 네 개를 함께 보간한다. xyz는 흐르는 방향, 걸친 폭, 화면 앞뒤의 깊이다.
uniform sampler3D flow_field : filter_linear, repeat_enable;

vec4 turbulence(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = p-cell;
	return textureLod(flow_field, (cell + f*f*(3.0-2.0*f) + 0.5)/48.0, 0.0) - 0.5;
}

// 연기처럼 어두운 가스에서 주황, 금색, 백열까지 연속적인 발광 곡선. 가는 섬유의 밀도는 알파에 남긴다.
vec3 radiance(float fuel) {
	float h = clamp(fuel,0.0,1.48);
	return vec3(1.0-exp2(-8.9*h), 1.0-exp2(-2.74*h*h), 1.0-exp2(-0.80*h*h*h*h));
}

// 큰 와류에서 미세한 불티까지 같은 가스 덩어리와 함께 이동한다.
// 뒤의 두 옥타브는 흐름에 수직으로 감아 번지는 폭과 전진 속도를 분리한다.
vec3 eddies(vec3 q, float t) {
	vec4 curl = turbulence(q);
	vec3 wake = q + vec3(curl.y,-curl.x,curl.z) * vec3(0.68,1.17,0.81);
	vec4 body = turbulence(wake*vec3(1.87,2.26,2.0) + vec3(t*1.29,0.0,-t*0.81));
	vec4 lace = turbulence(wake*vec3(3.8,5.4,4.3)+body.xyz*1.65 + vec3(0.0,-t,t*1.17));
	vec4 fleck = turbulence(wake*vec3(8.6,12.5,9.1)+lace.yxz*1.54 + vec3(-1.8*t,0.0,2.2*t));
	float mass = dot(vec4(curl.w,body.x,lace.y,fleck.z),vec4(0.91,0.68,0.40,0.24));
	float grain = dot(vec3(body.z,lace.x,fleck.y),vec3(0.72,0.42,0.24));
	return vec3(mass,grain,curl.x*0.76+body.w*0.40+lace.w*0.18);
}
