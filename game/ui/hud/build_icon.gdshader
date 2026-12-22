shader_type canvas_item;
render_mode unshaded;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// Average one screen pixel, weighted by coverage so transparent edges stay clean.
// Keep the full-size battle textures and their existing import settings.
vec4 sample_icon(vec4 texel) {
	return vec4(texel.rgb * texel.a, texel.a);
}

void fragment() {
	vec2 a = dFdx(UV) * 0.33;
	vec2 b = dFdy(UV) * 0.33;
	vec4 sum = sample_icon(texture(TEXTURE,UV-a-b)) + sample_icon(texture(TEXTURE,UV-a)) + sample_icon(texture(TEXTURE,UV-a+b))
			+ sample_icon(texture(TEXTURE,UV-b)) + sample_icon(texture(TEXTURE,UV)) + sample_icon(texture(TEXTURE,UV+b))
			+ sample_icon(texture(TEXTURE,UV+a-b)) + sample_icon(texture(TEXTURE,UV+a)) + sample_icon(texture(TEXTURE,UV+a+b));
	COLOR = tint * vec4(sum.rgb / max(sum.a,0.001),sum.a / 9.0);
}
