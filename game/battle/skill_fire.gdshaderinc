// The colour of a skill's burning gas, shared by the flames (skill_plasma) and the guardians made of them (skill_spirit).
// Shadowed rim, saturated body and a near-white core for any hue.
vec3 element(float fuel, vec3 hue) {
	float f = clamp(fuel,0.0,1.48);
	float body = 1.0-exp2(-5.6*f);
	float core = 1.0-exp2(-1.25*f*f*f);
	vec3 deep = hue*hue*0.62+hue*vec3(0.05,0.02,0.10);
	return mix(mix(deep,hue,body),mix(hue,vec3(1.0,0.99,0.95),0.88),core);
}
