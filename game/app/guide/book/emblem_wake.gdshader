// A picture on the guidebook's page that has not been coloured yet: only brown ink is left. wake 0 -> 1 lets the paint soak in from the middle, with the ragged edge the page's own fibre gives it.
shader_type canvas_item;

uniform float wake : hint_range(0.0, 1.0) = 0.0;
// Tileable: r = broad blotches, g = paper grain.
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float light = dot(paint.rgb, vec3(0.30, 0.59, 0.11));
	float grain = texture(fibre, UV * 1.3).g;
	vec3 ink = mix(vec3(0.34, 0.21, 0.12), vec3(0.90, 0.78, 0.58), smoothstep(0.04, 0.86, light)) * (0.93 + 0.14 * grain);
	float water = texture(fibre, UV * 0.42 + 0.23).r;
	float front = wake * 1.46 - length(UV - vec2(0.5, 0.54)) - (water - 0.5) * 0.62;
	float soaked = smoothstep(0.0, 0.15, front);
	float shore = soaked * (1.0 - smoothstep(0.10, 0.30, front)) * step(wake, 0.999);
	COLOR = vec4(mix(ink, paint.rgb, soaked) * (1.0 - 0.16 * shore), paint.a * mix(0.66, 1.0, soaked));
}
