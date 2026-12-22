// Preserve the ink outline, warm eyes and bronze trim, with cool half-tones
// on the exposed stone, fur and skin. Lobby and battlefield share these stops.
vec3 frost_paint(vec3 src) {
	float light = dot(src,vec3(0.25,0.63,0.12));
	float fire = smoothstep(0.11,0.34,src.r-max(src.b,src.g)) * smoothstep(0.3,0.72,src.r);
	float glow = smoothstep(0.06,0.33,min(src.g,src.b)-src.r);
	vec3 coat = mix(vec3(0.008,0.016,0.049),vec3(0.07,0.29,0.56),smoothstep(0.013,0.23,light));
	coat = mix(coat,vec3(0.78,0.97,1.1),smoothstep(0.16,0.68,light));
	coat += glow*vec3(0.03,0.54,0.76);
	return mix(coat,src,fire);
}
