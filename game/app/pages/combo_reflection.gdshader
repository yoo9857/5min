shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D lattice : filter_linear,repeat_enable;
uniform vec4 aura : source_color;
uniform vec4 edge : source_color;
uniform int style;
uniform vec3 timing;

float grain(vec2 p) {
	vec2 f = fract(p);
	return texture(lattice,(floor(p)+f*f*(3.0-2.0*f)+0.5)/vec2(textureSize(lattice,0))).r;
}

void fragment() {
	vec2 p = (UV-0.5)*vec2(696.,210.);
	vec2 q = abs(p);
	float r = length(vec2(q.x-254.,q.y));
	float age = timing.x;
	float hit = timing.y;
	float a = timing.z*smoothstep(-0.16,0.01,age);
	vec4 base = texture(TEXTURE, UV);
	float rail = max(smoothstep(47.,62.,q.y),smoothstep(135.,190.,q.x));
	float safe = smoothstep(42.,50.,r)*rail*base.a;
	float polish = smoothstep(0.08,0.83,dot(base.rgb,vec3(0.56,0.33,0.11)));
	float t = q.x/349.;
	float crest = 0.5+0.5*sin(0.08*p.y+5.*t-9.*age);
	float glint = exp(-abs(t-1.82*age+0.09+0.0013*p.y)*14.);
	float tone = (0.19+hit*0.39+glint*0.33+0.17*crest);
	float white = glint*0.45;
	float f = 0.;
	vec3 light = mix(aura.rgb,edge.rgb,0.36*polish+0.26*crest);
	if (style==2) {
		vec2 veins = p*vec2(0.11,0.23);
		float rind = grain(veins*0.21);
		float crack = grain(veins+vec2(0.28,rind*3.51));
		float freeze = smoothstep(-0.16,0.21,age-t*0.26+crack*0.085);
		float melt = smoothstep(0.57,0.91,age+(0.62-rind)*0.63);
		float cold = freeze*(1.-melt);
		f = cold*smoothstep(0.19,0.76,0.48*rind+0.52*crack);
		tone += 0.57*f;
		light = mix(light,vec3(0.37,0.84,1.),f);
		white += cold*pow(crack,5.)*0.78;
	} else if (style==3) {
		float delay = p.x<0. ? 0.0 : 0.18;
		float charge = 1.-smoothstep(0.,0.19,abs(age-delay-0.12*(1.-t)));
		float flash = 1.-smoothstep(0.,0.095,abs(age-0.41-t*0.145));
		float ring = 1.-smoothstep(0.,7.5,abs(r-53.));
		tone += 0.6*(charge+flash);
		white += (ring*0.69+polish*0.31)*(charge+flash);
		light = mix(light,vec3(0.38,0.28,1.),0.44);
	} else {
		float reflection = grain(p*vec2(0.036,0.07)+vec2(age*2.85,-age*1.9));
		tone += reflection*reflection*0.59;
		white += pow(reflection,6.)*0.39;
	}
	float alpha = min(0.94,tone*(0.14+0.83*polish+0.18*f))*safe*a;
	vec3 lit = light*(0.48+0.64*polish)+edge.rgb*(0.27+0.13*f)*polish;
	COLOR = vec4(lit*alpha+vec3(white*safe*a*(0.19+polish*0.59)),alpha);
}
