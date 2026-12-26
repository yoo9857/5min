// A tower part on the builder's plan: a part that is not fitted yet is only its ink outline; once it is set in place the paint rises from its foot.
shader_type canvas_item;

// 0 = ink drawing on bare paper, 1 = painted.
uniform float dye = 1.0;
// How much the bare paper of the drawing hides what is printed under it.
uniform float cover = 0.80;
// A wet glint climbing the part when its combination answers: 0 = none, 1 = passed the top.
uniform float sheen = 0.0;
uniform vec3 sheen_tone : source_color = vec3(1.0, 0.8, 0.4);
// Tileable: r = broad blotches, g = paper grain.
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;
// Where this picture lies in its sheet (start uv, size uv). The whole texture unless it is one frame of an animation.
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);

const vec3 SEPIA = vec3(0.30, 0.17, 0.09);
const vec3 PLAN = vec3(0.17, 0.25, 0.42);
const vec3 PAPER = vec3(0.985, 0.935, 0.84);
const vec3 LUMA = vec3(0.30, 0.59, 0.11);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// The part pictures have no mipmaps and are drawn at about half their size here: four taps inside the pixel keep their outlines smooth.
vec4 soft(vec4 a, vec4 b, vec4 c, vec4 d) {
	vec4 sum = vec4(a.rgb * a.a, a.a) + vec4(b.rgb * b.a, b.a) + vec4(c.rgb * c.a, c.a) + vec4(d.rgb * d.a, d.a);
	return vec4(sum.rgb / max(sum.a, 0.0001), sum.a * 0.25);
}

float tone(vec4 dot_) {
	return mix(1.0, dot(dot_.rgb, LUMA), dot_.a);
}

void fragment() {
	vec2 spot = (UV - cell.xy) / cell.zw;
	vec2 across = dFdx(UV);
	vec2 down = dFdy(UV);
	vec2 near = across * 0.125 + down * 0.375;
	vec2 far = across * -0.375 + down * 0.125;
	vec4 part = soft(texture(TEXTURE, UV + near), texture(TEXTURE, UV + far), texture(TEXTURE, UV - near), texture(TEXTURE, UV - far)) * tint;
	float light = dot(part.rgb, LUMA);
	float neutral = 1.0 - smoothstep(0.05, 0.22, max(part.r, max(part.g, part.b)) - min(part.r, min(part.g, part.b)));
	float dark = (1.0 - smoothstep(0.03, 0.30, light)) * mix(0.35, 0.85, neutral);
	vec3 painted = mix(part.rgb, SEPIA, dark);
	painted = mix(painted, painted * PAPER, 0.6);
	float grain = texture(fibre, spot * 2.3).g;
	if (sheen > 0.0 && sheen < 1.0) {
		float climb = (1.0 - spot.y) - sheen * 1.5 + 0.25;
		float glint = smoothstep(-0.30, 0.0, climb) * (1.0 - smoothstep(0.0, 0.07, climb));
		painted = mix(painted, mix(sheen_tone, vec3(1.0, 0.98, 0.9), 0.35 + 0.65 * light), glint * 0.82);
	}
	if (dye >= 1.0) {
		COLOR = vec4(painted, part.a);
	} else {
		vec2 pen = max(TEXTURE_PIXEL_SIZE * 1.5, fwidth(UV) * 0.9);
		float side = tone(texture(TEXTURE, UV + vec2(pen.x, 0.0))) - tone(texture(TEXTURE, UV - vec2(pen.x, 0.0)));
		float rise = tone(texture(TEXTURE, UV + vec2(0.0, pen.y))) - tone(texture(TEXTURE, UV - vec2(0.0, pen.y)));
		float line = smoothstep(0.10, 0.42, length(vec2(side, rise)));
		line = max(line, 1.0 - smoothstep(0.05, 0.24, light));
		line *= 0.80 + 0.35 * grain;
		float hatch = smoothstep(0.62, 0.95, abs(fract((FRAGCOORD.x + FRAGCOORD.y) / 6.0) * 2.0 - 1.0)) * (1.0 - smoothstep(0.20, 0.46, light)) * 0.34;
		float ink = clamp(max(line, hatch), 0.0, 1.0);
		vec3 bare = mix(vec3(0.99, 0.955, 0.875), painted, 0.16);
		vec4 plan = vec4(mix(bare, PLAN, ink * 0.92), part.a * mix(cover, 1.0, ink));
		float water = texture(fibre, spot * 0.8 + 0.37).r;
		float front = dye * 1.32 - 0.10 - (1.0 - spot.y) - (water - 0.5) * 0.19;
		float wet = smoothstep(0.0, 0.085, front);
		float rim = wet * (1.0 - smoothstep(0.03, 0.17, front));
		vec4 done = vec4(painted * (1.0 - 0.20 * rim) + vec3(0.10, 0.07, 0.02) * rim, part.a);
		COLOR = mix(plan, done, wet);
	}
}
