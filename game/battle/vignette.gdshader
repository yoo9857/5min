shader_type canvas_item;

// Screen-edge darkening over the 3D battle view (under the HUD): pulls the eye to the centre and adds depth.
uniform float strength = 0.35;
uniform float start = 0.45;
uniform vec4 tone : source_color = vec4(0.05, 0.09, 0.07, 1.0);
uniform vec4 light : source_color;
uniform float shaft = 0.0;

float beam(float u, float axis, float radius) {
	return 1.0 - smoothstep(radius*0.2, radius, abs(u-axis));
}

void fragment() {
	float d = length((UV - 0.5) * vec2(1.0, 1.15));
	float edge = smoothstep(start*0.78, 0.87, d) * strength;
	float u = (UV.x + 0.77 * UV.y + 0.012*sin(TIME * 0.36)) / (1.0+0.38*UV.y);
	float beams = beam(u, 0.84, 0.085) + 0.57*beam(u, 0.76, 0.022) + 0.63*beam(u, 0.97, 0.045);
	float veil = shaft * beams * (1.0 - smoothstep(0.13,0.69,UV.y));
	COLOR = vec4(mix(tone.rgb, light.rgb, veil / max(0.0001, edge + veil)), edge + veil);
}
