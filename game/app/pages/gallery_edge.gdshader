// The enlarged illustration. Its sides melt into its own blurred light, so no frame or black bar is needed (feather 0 = plain edges). In portrait only its lower edge melts (foot).
// A change soaks outward from the face over the last picture, in one sheet, so nothing is ever drawn twice.
// `older` is there only when a change interrupts a change.
shader_type canvas_item;

uniform float feather = 0.14;
uniform float foot = 0.0;
uniform float bloom = 1.0;
uniform sampler2D before : filter_linear;
uniform float has_older = 0.0;
uniform float older_bloom = 1.0;
uniform sampler2D older : filter_linear;
uniform sampler2D fibre : repeat_enable, filter_linear;

void fragment() {
	if (bloom < 1.0) {
		float far = length((UV - vec2(0.5, 0.34)) * vec2(0.667, 1.0)) + (texture(fibre, UV * vec2(0.8, 1.2) + 0.17).r - 0.5) * 0.55;
		vec3 last = texture(before, UV).rgb;
		if (has_older > 0.5) {
			last = mix(texture(older, UV).rgb, last, smoothstep(0.0, 0.17, older_bloom * 1.42 - far));
		}
		COLOR.rgb = mix(last, COLOR.rgb, smoothstep(0.0, 0.17, bloom * 1.42 - far));
	}
	if (feather > 0.0) {
		COLOR.a *= smoothstep(0.0, feather, min(UV.x, 1.0 - UV.x));
	}
	if (foot > 0.0) {
		COLOR.a *= smoothstep(0.0, foot, 1.0 - UV.y);
	}
}
