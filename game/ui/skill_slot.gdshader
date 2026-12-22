// Battle skill slot art (SkillButton): the skill's own gold-rimmed medal is the frame. Inside the medal's inner disc the
// cooldown sweep greys and darkens the art from 12 o'clock counter-clockwise with a thin bright leading edge; when ready
// a soft light band sweeps across the art every few seconds; "flash" whitens it for a moment when the skill fires.
shader_type canvas_item;

uniform float cool : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float inner = 0.375;
uniform vec4 lead_color : source_color = vec4(1.0, 0.92, 0.66, 1.0);
uniform float shine_period = 3.2;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = UV - 0.5;
	float r = length(p);
	float a = fract(atan(p.x, -p.y) / 6.2831853 + 1.0);
	float aa = length(fwidth(p)) / (6.2831853 * max(r, 0.02)) * 1.5;
	float disc = 1.0 - smoothstep(inner - 0.012, inner + 0.004, r);
	float cooling = step(0.0001, cool);
	float shade = smoothstep(1.0 - cool - aa, 1.0 - cool + aa, a) * cooling * disc;
	float grey = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 rgb = mix(c.rgb, mix(c.rgb, vec3(grey), 0.8) * 0.38, shade);
	float lead = (1.0 - smoothstep(0.0, aa * 2.2, abs(a - (1.0 - cool)))) * disc * cooling * step(cool, 0.999) * smoothstep(0.03, 0.12, r);
	rgb = mix(rgb, lead_color.rgb, lead * 0.9);
	float t = fract(TIME / shine_period);
	float band = 1.0 - smoothstep(0.0, 0.07, abs((UV.x + UV.y) * 0.5 - (t * 1.8 - 0.4)));
	rgb += vec3(1.0, 0.96, 0.82) * band * 0.32 * (1.0 - cooling) * disc;
	rgb = mix(rgb, vec3(1.0, 0.98, 0.9), flash * 0.65 * disc);
	COLOR = vec4(rgb, c.a);
}
