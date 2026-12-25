shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// The light a blade leaves in the air (HeroSwing.draw). One ribbon along the path of the swing: a hard white cutting line on
// the outside, the weapon's light burning off behind it as gas torn along the sweep. It thins from the inside while it ages,
// so the picture is a crescent with two sharp horns. Same light and gas as the blade that then flies out (hero_attack).
// UV.x = age (0 just cut, 1 gone), UV.y = hand to tip, UV2.x = distance travelled by the tip, UV2.y = how full the ribbon is
// along its length (0 = closed to a point: the oldest end, and the newest once the blade has stopped). Colour = light, its alpha = strength.
uniform float blaze = 0.; // how far the weapon has been enhanced (AuraLook.power): the ribbon burns in the weapon's own colour
varying vec2 along;

void vertex() {
	along = UV2;
}

float seed1(float v) {
	return fract(sin(v*41.57)*1463.91);
}

float vapor(vec2 p) {
	vec2 f = fract(p);
	vec2 u = f*f*(3.-2.*f);
	float base = dot(floor(p),vec2(1.,57.));
	return mix(mix(seed1(base),seed1(base+1.),u.x),mix(seed1(base+57.),seed1(base+58.),u.x),u.y);
}

void fragment() {
	float age = clamp(UV.x,0.,1.);
	float full = clamp(along.y,0.,1.);
	float s = UV.y;
	// Just behind the steel the light ends at the tip; further back it has spread a little beyond it.
	float outer = mix(.78,.985,smoothstep(0.,.2,age));
	float inner = mix(outer-.02,mix(.02,.9,pow(age,1.25)),full);
	float body = (s-inner)/max(.02,outer-inner);
	float flow = .62*vapor(vec2(along.x*1.5,s*13.-along.x*.5))+.38*vapor(vec2(along.x*3.4+9.,s*31.));
	float torn = body+(flow-.5)*(.75+.5*age);
	float inside = 1.-smoothstep(outer-.012,outer+.012,s);
	float gone = 1.-smoothstep(.5,1.,age+(flow-.5)*.45);
	float cover = smoothstep(.06,.62,torn)*inside*gone;
	float horn = mix(1.,clamp(full*1.7,.04,1.),min(blaze,1.)); // 강화한 궤적의 흰 날은 끝으로 갈수록 가늘어진다
	float edge = smoothstep(outer-.09*horn,outer-.025*horn,s)*inside*(1.-smoothstep(.62,1.,age))*smoothstep(0.,.3,full);
	float heat = 1.-smoothstep(0.,.75,age);
	float core = clamp(edge*1.1+smoothstep(.72,1.25,torn)*heat*.62,0.,1.);
	// The deep shade keeps the light readable on pale sand and snow.
	vec3 hue = COLOR.rgb;
	vec3 paint = mix(hue*vec3(.22,.3,.5),hue*1.28,smoothstep(.12,.66,torn));
	paint = mix(paint,vec3(1.,.995,.95),core);
	// The body keeps its colour (only the cutting edge is white) and tongues of light tear off along the sweep.
	vec3 deep = pow(hue,vec3(1.6));
	paint = mix(paint,deep*1.5+vec3(1.)*core*.55,.72*blaze);
	float lick = smoothstep(.50,.84,vapor(vec2(along.x*5.2-TIME*3.,s*9.+TIME*2.2)))*inside*(1.-smoothstep(.35,1.,age))*smoothstep(.15,.7,s);
	paint += (deep*2.2+.25*hue)*lick*blaze+vec3(1.)*edge*.5*blaze;
	ALBEDO = paint;
	ALPHA = clamp(max(cover*(.34+.6*smoothstep(.1,.9,torn)),edge),0.,1.)*COLOR.a*mix(1.,smoothstep(0.,.62,full)*(1.-.35*age),min(blaze,1.));
	ALBEDO = TO_SCREEN(ALBEDO);
}
