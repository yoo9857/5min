shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"
uniform sampler2D crag : filter_linear, repeat_disable;
uniform sampler2D pair : filter_linear, repeat_disable;
uniform vec3 state;
varying vec3 pos;

void vertex() {
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	float lift = smoothstep(10.0,14.0,max(abs(VERTEX.x), VERTEX.z));
	vec3 up = normalize(mix(vec3(0.0,1.0,0.0), INV_VIEW_MATRIX[1].xyz, mix(0.16 + lift * 0.54,0.98,COLOR.b)));
	VERTEX += right * UV2.x + up * UV2.y;
	pos = VERTEX;
	// Small stones sit tight to the bank. Offset depth without lifting them off their contact point.
	vec4 eye = MODELVIEW_MATRIX * vec4(pos,1.0);
	eye.xyz *= 1.0 - 0.37*COLOR.b / max(1.0,-eye.z);
	POSITION = PROJECTION_MATRIX * eye;
}

void fragment() {
	vec4 art = COLOR.g > 0.5 ? texture(pair, vec2(0.21,0.69) + vec2(0.61,0.31)*UV) :
			texture(crag, vec2(0.09,0.45) + vec2(0.83,0.55)*UV);
	if (art.a < 0.48) { discard; }
	float moss = smoothstep(0.14, 0.35, art.g - art.b);
	float tone = dot(art.rgb, vec3(0.48, 0.32, 0.2));
	float shade = 0.56 + COLOR.r * 0.44;
	float light = smoothstep(0.19,0.91,tone) * shade;
	vec3 stone = mix(vec3(0.008,0.004,0.016), vec3(0.20,0.14,0.206), light * light);
	stone = mix(stone, vec3(0.106,0.041,0.056) * (light * light + 0.08), moss * 0.67);
	float shore = max(0.0, 1.0 - pos.y * 0.34);
	float shoulder = smoothstep(3.8,9.4,abs(pos.x));
	float outer = max(shoulder,smoothstep(-9.4,-5.5,pos.z));
	float heat = shore * shore * mix(0.06,0.4,outer);
	stone = mix(vec3(0.006,0.005,0.017) + vec3(0.052,0.06,0.129)*light*light,stone,outer);
	heat += 0.084 * shoulder * (1.0 - smoothstep(0.3,2.5,abs(abs(pos.x)-5.88)));
	heat *= 0.80 + 0.10 * sin(state.x * 2.6 + pos.y + pos.z) + state.y * 0.34;
	heat *= 1.0 - state.z * 0.83;
	stone += vec3(0.54,0.083,0.016) * mix(1.0,0.49,COLOR.b) * heat * (tone + 0.2);
	float backlight = smoothstep(3.6,8.28,pos.y)*smoothstep(0.25,0.7,tone);
	stone += vec3(0.148,0.042,0.017)*backlight*(0.42+state.y*0.39)*(1.0-0.78*state.z);
	float bounce = (1.0-smoothstep(0.08,1.42,pos.y))*COLOR.b*shoulder;
	stone += vec3(0.17,0.026,0.001)*bounce*heat*(0.36+light);
	stone += mix(vec3(0.009,0.026,0.053),vec3(0.108,0.031,0.012),outer) * smoothstep(0.68,0.87,tone);
	float far = smoothstep(16.0,22.0,length(pos.xz));
	ALBEDO = mix(stone, stone * 0.41 + mix(vec3(0.016,0.012,0.035),vec3(0.068,0.022,0.041),outer), far);
	ALBEDO = TO_SCREEN(ALBEDO);
}
