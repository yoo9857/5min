shader_type canvas_item;
render_mode unshaded;
uniform float time_s;

void fragment() {
	float t = mod(time_s,3.46);
	float u = UV.x+.37*(UV.y-.5)-(t-.92)*2.06+.20;
	float specular = exp(-abs(u)*22.)+.40*exp(-abs(u-.085)*44.);
	float key = smoothstep(.28,.84,dot(COLOR.rgb,vec3(.56,.37,.07)));
	COLOR.rgb += specular*key*vec3(.45,.56,.69);
}
