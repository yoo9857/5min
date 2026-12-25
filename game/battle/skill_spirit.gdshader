shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// The guardian a hero's skill calls up (lion, wolf, phoenix, stag), the ink hawk and dragon, the shadow doubles.
// A guardian is not a picture on top of the fire: it is the fire. The skill's own gas (the turbulence and glow curve of
// skill_plasma) burns out of the picture's blurred outline and climbs from the hero's feet into it, the painting is lit
// with the same colours, and its outer strands turn into flame. The gas arrives first and leaves last: the painting
// takes shape inside it and burns away inside it.
// Instance data: x = cell + 0.9 * how much real fire is in the light, y = how much has taken shape, z = how much is
// spent, w = its own clock. The top row of the atlas is light, the middle one ink, the bottom one shadow.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
#include "res://game/battle/raid_fire.gdshaderinc"
#include "res://game/battle/skill_fire.gdshaderinc"
uniform vec2 grid = vec2(4.0, 3.0);
uniform float pull = 0.0;
// The quad is this many pictures wide: the gas needs room around the outline.
uniform float span = 1.5;
varying flat vec4 fx;
varying flat vec4 hue;

void vertex() {
	fx = INSTANCE_CUSTOM;
	hue = COLOR;
	vec3 root = MODEL_MATRIX[3].xyz;
	root += normalize(INV_VIEW_MATRIX[3].xyz - root) * pull;
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xy;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(root, 1.0) + vec4(p, 0.0, 0.0));
}

// How much of the picture is near p. A high lod is a blurred outline; the margin keeps it from reading the next cell.
float near(vec2 p, vec2 cell, float lod) {
	vec2 m = vec2(0.004 * exp2(lod));
	vec2 q = clamp(p, m, 1.0 - m);
	return LINEAR4(textureLod(atlas, (cell + q) / grid, lod)).a * (1.0 - smoothstep(0.0, 0.14, length(p - q)));
}

void fragment() {
	vec2 pic = (UV - 0.5) * span + 0.5;
	float up = 1.0 - pic.y;
	float id = floor(fx.x + 0.02);
	float ember = clamp((fx.x - id) / 0.9, 0.0, 1.0);
	vec2 cell = vec2(mod(id, grid.x), floor(id / grid.x));
	bool ink = cell.y > 0.5 && cell.y < 1.5;
	bool shade = cell.y > 1.5;
	float t = fx.w;
	vec3 spin = eddies(vec3(up * 8.6 - t * 5.6, pic.x * 7.4 + id * 1.7, id + t * 0.9), t * 0.8);
	float curls = spin.x + 0.35 * spin.y;

	// The gas: it climbs, so what burns here came from a little lower down.
	float spent = fx.z;
	vec2 lick = pic + vec2(spin.z * 0.12, 0.075 + 0.1 * spin.x + 0.1 * spent);
	float body = near(lick, cell, 3.6);
	float air = near(pic + vec2(spin.z * 0.06, 0.05), cell, 5.2);
	// The column that carries it out of the magic circle, narrow at the hero and as wide as the neck above.
	float lane = abs(pic.x - 0.5 + spin.z * 0.05) / (0.13 + 0.42 * smoothstep(0.0, 0.42, up));
	float foot = up + 0.02 - 0.1 * smoothstep(0.0, 0.2, abs(pic.x - 0.5)) + 0.07 * spin.x;
	float column = (1.0 - lane) * (1.0 - smoothstep(0.24, 0.52, up)) * smoothstep(-0.05, 0.07, foot);
	float reach = length((pic - vec2(0.5, 0.9)) * vec2(1.0, 0.86));
	float front = fx.y * 1.75 - reach * 1.15 - 0.3 * spin.y;
	// Hottest along the outline and in the column; behind the painting it only smoulders.
	float outline = body * (1.0 - 0.45 * near(pic, cell, 3.0));
	float heat = max(outline * 1.0 + air * 0.6 - 0.56, shade ? -1.0 : column * 0.95 - 0.12) + curls * 0.95;
	heat -= 1.1 * spent * spent + 0.75 * spent * up + 2.4 * max(0.0, -0.16 - front);
	// Only the column at the feet burns white; around the painting the gas keeps its colour, or it reads as a pale cut-out rim.
	float white = max(ember, smoothstep(0.22, -0.06, up));
	float knee = mix(0.7, 1.5, white);
	heat = heat > 0.0 ? knee * (1.0 - exp(-1.25 * heat / knee)) : heat * 1.25;
	float fed = heat * mix(0.94, 1.05, white) + mix(0.1, 0.2, white) + 0.14 * curls;
	float gas = smoothstep(-0.2, 0.42, heat) * smoothstep(0.03, 0.26, air + 1.6 * max(0.0, column));
	float glow = air * 0.3 * (1.0 - spent) * smoothstep(-0.3, 0.1, front);
	vec3 fire = mix(element(fed, hue.rgb), radiance(fed), ember);
	fire = mix(mix(hue.rgb * hue.rgb * 0.7 + hue.rgb * 0.08, vec3(0.82, 0.169, 0.015), ember), fire, gas);
	float veil = max(gas * 0.94, glow);
	float hot = smoothstep(0.55, 1.25, heat);

	// The painting, stirred by the same gas: the face holds still, everything loose streams.
	float loose = smoothstep(0.1, 0.44, length(pic - vec2(0.5, 0.44)));
	vec2 uv = pic + vec2(spin.z * 0.05, 0.035 * spin.x) * loose * (ink ? 0.5 : (shade ? 0.6 : 1.0));
	vec4 c = LINEAR4(texture(atlas, (cell + clamp(uv, vec2(0.006), vec2(0.994))) / grid));
	c.a *= step(abs(pic.x - 0.5), 0.5) * step(abs(pic.y - 0.5), 0.5);
	vec3 paint = pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	float l = dot(paint, vec3(0.3, 0.59, 0.11));
	float core = near(uv, cell, 3.0);
	float strand = 1.0 - smoothstep(0.34, 0.9, core + 0.24 * spin.x);
	float left = 0.92 + 0.3 * spin.y + 0.34 * core - spent * 2.3;
	float edge = min(front, left);
	float a = c.a * smoothstep(0.0, 0.16, edge);
	float burn = 1.0 - smoothstep(0.02, 0.3, edge);
	if (ink) {
		// Ink: the gas is a wash that bleeds into the paper, black where it is thick.
		float wet = smoothstep(-0.1, 0.5, heat - 0.32);
		fire = mix(vec3(0.27, 0.265, 0.3), vec3(0.035, 0.032, 0.045), wet);
		veil = max(wet * 0.72, gas * 0.34);
		hot = 0.0;
		// One ink for all: the painting is read as wet black on paper, like the splashes around it.
		float page = smoothstep(0.08, 0.84, l);
		paint = mix(vec3(0.055, 0.052, 0.075), vec3(0.86, 0.855, 0.85), page);
		paint = mix(paint, vec3(0.03, 0.028, 0.045), max(burn * 0.9, strand * 0.35));
	} else if (shade) {
		// A shadow gives off dark smoke, lit only a little by its own blades.
		fire = mix(hue.rgb * hue.rgb * 0.16, hue.rgb * 0.62, smoothstep(0.0, 0.66, heat));
		veil *= 0.8;
		hot = 0.0;
		paint = mix(paint, element(l * 0.9 + 0.1 * spin.x, hue.rgb), 0.3);
		paint = mix(paint, fire * 1.3, clamp(strand * 0.45 + burn * 0.8, 0.0, 0.9));
	} else {
		// Lit from below by the circle and from inside by its own gas.
		// A pale picture would burn white all over: its brightness is read against its own surroundings.
		vec4 wide = LINEAR4(textureLod(atlas, (cell + clamp(uv, vec2(0.05), vec2(0.95))) / grid, 3.6));
		float mean = pow(max(dot(wide.rgb, vec3(0.3, 0.59, 0.11)), 0.0), 1.0 / 2.2);
		float fuel = l * l * 0.98 - 0.95 * max(0.0, mean - 0.58) + 1.3 * (l - mean) * smoothstep(0.55, 0.75, mean) + 0.03;
		fuel += 0.16 * curls * (0.3 + loose) + 0.1 * (1.0 - up);
		vec3 lit = mix(element(fuel, hue.rgb), radiance(fuel), ember);
		paint = mix(paint * mix(vec3(1.0), hue.rgb, 0.35), lit, mix(0.6, 0.82, smoothstep(0.6, 0.78, mean)));
		paint = mix(paint, fire, clamp(strand * 0.5 + burn, 0.0, 1.0));
		hot = max(hot * (1.0 - a), max(burn * 0.9, smoothstep(0.72, 1.0, l) * 0.5));
	}
	// Tongues lick over its lower part, so the column runs in front of it as well as behind.
	float over = shade ? 0.0 : smoothstep(0.34, -0.02, up - 0.2 * spin.x) * gas * 0.85;
	a *= 1.0 - over;
	float alpha = a + (1.0 - a) * veil;
	vec3 rgb = (paint * a + fire * (1.0 - a) * veil) / max(alpha, 0.001);
	vec2 rim = abs(UV - 0.5);
	alpha *= 1.0 - smoothstep(0.42, 0.5, max(rim.x, rim.y));
	ALBEDO = pow(max(rgb, vec3(0.0)), vec3(2.2)) * (1.0 + 0.6 * hot);
	ALPHA = clamp(alpha * hue.a, 0.0, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
