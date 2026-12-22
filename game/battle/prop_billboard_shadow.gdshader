shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

varying flat vec2 profile;

void vertex() {
	profile = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 q = UV - .5;
	float tree = step(.5, profile.x);
	float low = 1. - step(-.25, profile.x);
	vec2 axis = q * vec2(1., 1.83);
	float ambient = 1. - smoothstep(.01, .43, length(axis));
	float contact = 1. - smoothstep(.015, .27, length(axis * vec2(1.+.6*tree,1.7)));
	vec2 d = q - vec2(.107,.087)*tree;
	d.x -= d.y * (profile.y - 0.5) * 0.58;
	float penumbra = 1. - smoothstep(.11,.37,length(d*vec2(1.,1.09)));
	float shade = ambient*.29 + contact*.28 + penumbra*tree*.26;
	ALBEDO = vec3(.006,.028,.031);
	ALPHA = shade * (1. - .36*low);
}
