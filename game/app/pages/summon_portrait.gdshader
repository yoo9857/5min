shader_type canvas_item;
render_mode unshaded;

#include "res://game/app/pages/summon_sample.gdshaderinc"

uniform vec2 extent;
uniform vec2 neck;
uniform vec2 hair;
uniform vec2 hem;
uniform vec2 hand;
uniform vec2 focus;
uniform vec4 eye_l;
uniform vec4 eye_r;
uniform float breath;
uniform float nod;
uniform float wind;
uniform float lift;
uniform float blink;
uniform float flash;
uniform float shade;
uniform float opacity = 1.0;
uniform vec4 tint : source_color;

mat2 rotate_bone(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

// The feet remain planted. Head, hand and held item rotate about distinct pivots.
// Weights are in source pixels so the same gesture reads in a close-up and a slot.
void vertex() {
	vec2 p = UV * extent;
	float head = 1.0 - smoothstep(neck.y - 25.0, neck.y + 20.0, p.y);
	vec2 shaft = focus - hand;
	float handle = shaft.y < -40.0 ? -1.45 : -0.07;
	float along = clamp(dot(p - hand, shaft) / max(dot(shaft, shaft), 1.0), handle, 1.0);
	float arm = 1.0 - smoothstep(17.0, 55.0, length(p - hand - shaft * along));
	float fringe = 1.0 - smoothstep(10.0, 103.0, length(p - hair));
	float coat = 1.0 - smoothstep(8.0, 82.0, length(p - hem));
	float torso = 1.0 - smoothstep(neck.y, extent.y * 0.92, p.y);
	vec2 head_delta = (rotate_bone(nod) * (p - neck) - (p - neck)) * head;
	vec2 body_delta = vec2(1.2, -4.5) * breath * torso + head_delta;
	body_delta += vec2(-12.0, -6.0) * fringe * wind + vec2(-9.0, -3.0) * coat * wind;
	vec2 arm_delta = rotate_bone(-0.065 * lift) * (p - hand) - (p - hand) + vec2(0.0, -7.0 * lift);
	VERTEX = UV - vec2(0.5) + mix(body_delta, arm_delta, arm) / extent;
}

// Close the lids toward the lash line without shifting the eyebrows or cheek.
vec3 lid(vec3 skin, vec3 ink, vec2 p, vec4 eye) {
	vec2 d = (p - eye.xy) / max(eye.zw, vec2(1.0));
	if (eye.z > 0.0 && abs(d.x) < 1.55 && abs(d.y) < 1.32) {
		float lash = -1.0 + blink * 1.37 - d.x * d.x * 0.24;
		float mask = 1.0 - smoothstep(0.96, 1.43, length(d * vec2(0.92, 1.04)));
		float shut = smoothstep(0.34, 0.9, blink);
		float lid_mask = max(1.0 - smoothstep(lash, lash + 0.09, d.y), shut);
		ink = mix(ink, skin * vec3(1.0, 0.94, 0.89), mask * lid_mask * smoothstep(0.0, 0.38, blink));
		ink = mix(ink, vec3(0.17, 0.07, 0.06), (1.0 - smoothstep(0.075, 0.2, abs(d.y - lash))) * mask * blink);
	}
	return ink;
}

void fragment() {
	vec4 around = card_steps(UV, TEXTURE_PIXEL_SIZE);
	vec4 art = textureLod(TEXTURE, UV, 0.0);
	if (dot(around, around) > 0.0) {
		art = card_mix(textureLod(TEXTURE, UV + around.xy, 0.0), textureLod(TEXTURE, UV - around.xy, 0.0),
				textureLod(TEXTURE, UV + around.zw, 0.0), textureLod(TEXTURE, UV - around.zw, 0.0));
	}
	if (blink > 0.01) {
		vec3 skin_l = texture(TEXTURE, (eye_l.xy + vec2(0.0, eye_l.w * 1.25)) / extent).rgb;
		vec3 skin_r = texture(TEXTURE, (eye_r.xy + vec2(0.0, eye_r.w * 1.25)) / extent).rgb;
		art.rgb = lid(skin_l, art.rgb, UV * extent, eye_l);
		art.rgb = lid(skin_r, art.rgb, UV * extent, eye_r);
	}
	vec3 lit = art.rgb;
	if (flash > 0.001) {
		vec2 step_uv = vec2(2.5) / extent;
		float edge = 1.0 - min(texture(TEXTURE, UV + step_uv).a, texture(TEXTURE, UV - step_uv).a);
		lit += tint.rgb * flash * (0.42 + edge);
	}
	COLOR = vec4(mix(lit, tint.rgb * 0.12, shade), art.a * opacity);
}
