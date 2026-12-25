shader_type canvas_item;
render_mode unshaded;
// 랭킹 월계관: 가끔 빛이 한 줄 지나가고 보석이 은은히 숨 쉰다. phase = 순위마다 어긋나는 박자, gem = 보석의 높이
uniform float phase;
uniform float gem;

varying vec4 fade;

void vertex() {
	fade = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE,UV);
	float t = mod(TIME*0.22+phase*0.2,1.);
	float sweep = abs(UV.x-UV.y*0.32+0.6-t*3.6);
	float polish = 1.-smoothstep(0.,0.12,sweep);
	float jewel = 1.-smoothstep(0.,0.09,length(UV-vec2(0.5,gem)));
	float breath = 0.5+0.5*cos(TIME*2.1+2.09*phase);
	paint.rgb += (polish*0.26*smoothstep(0.35,0.85,paint.r)+jewel*breath*0.22)*vec3(1.,0.94,0.8);
	COLOR = paint*fade;
}
