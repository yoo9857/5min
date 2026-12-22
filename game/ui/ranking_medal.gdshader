shader_type canvas_item;
render_mode unshaded;
uniform float rank_index;

varying vec4 fade;

void vertex() {
	fade = COLOR;
}

float star(vec2 d) {
	vec2 delta = abs(d);
	float horizontal = delta.x*15.0+delta.y*170.0;
	float vertical = delta.x*162.0+delta.y*12.0;
	return pow(max(0.,1.-min(horizontal,vertical)),1.45);
}

void fragment() {
	vec2 uv = vec2((UV.x+rank_index)/3.,UV.y*200./312.);
	vec4 paint = texture(TEXTURE,uv);
	float t = mod(TIME*0.29+rank_index*0.20,1.);
	float sweep = abs(UV.x-UV.y*0.32+0.6-t*3.3);
	float polish = 1.-smoothstep(0.0,0.12,sweep);
	float strength = 0.38+0.27*(rank_index<0.5 ? 1. : 0.);
	float gem = 1.-smoothstep(0.0,0.082,length(UV-vec2(0.5,0.156)));
	float glint = pow(0.5+0.5*cos(TIME*3.25+2.09*rank_index),3.);
	paint.rgb += (polish*strength*smoothstep(0.26,0.81,paint.r)+gem*glint*0.46)*vec3(1.,0.93,0.76);
	float pin = star(UV-vec2(0.50,0.132))*glint;
	if(rank_index<0.5) {
		vec2 folded = vec2(min(UV.x,1.-UV.x),UV.y);
		float wave = pow(max(0.,cos(3.85*TIME+UV.x*1.8)),5.);
		pin += star(folded-vec2(0.19,0.45))*wave;
		pin += star(folded-vec2(0.045,0.206))*0.72*(1.-glint);
	}
	paint.rgb = mix(paint.rgb,vec3(1.,0.983,0.84),min(pin*1.5,1.));
	paint.a = max(paint.a,pin);
	COLOR = paint*fade;
}
