// Paint thrown behind the tower when a combination locks: gouache in three layers with a darker dried shore. The four ways follow the combinations: tongues that rise, arms that turn, shards that shoot out, rings that roll.
shader_type canvas_item;

uniform vec3 deep : source_color = vec3(0.8, 0.2, 0.05);
uniform vec3 bright : source_color = vec3(1.0, 0.8, 0.3);
// 0 = rise, 1 = turn, 2 = shards, 3 = rings.
uniform int way = 0;
uniform float age = 0.0;
// 0..1 how far the paint has been thrown, 0..1 how much of it is still there.
uniform float grow = 1.0;
uniform float left = 1.0;
// Tileable: r = broad blotches, g = paper grain.
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;

float cloud(vec2 at) {
	return texture(fibre, at).r * 0.68 + texture(fibre, at * 2.3 + 0.31).r * 0.32;
}

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

float shards(float turn, float far, float count, float shift) {
	float at = (turn / TAU + 0.5) * count + shift;
	float id = mod(floor(at), count);
	float tall = 0.46 + 0.54 * hash(id + shift * 7.0);
	float lean = 0.28 + 0.44 * hash(id * 3.1 + 2.0);
	float across = fract(at);
	float edge = across < lean ? across / lean : (1.0 - across) / (1.0 - lean);
	return tall * edge - far;
}

float join(float a, float b, float soft) {
	float near = max(soft - abs(a - b), 0.0) / soft;
	return max(a, b) + near * near * soft * 0.25;
}

// Seven brush strokes that start in one body, sway as they climb and end in a point; the outer ones are shorter and lean outward.
float tongues(vec2 at) {
	float curl = texture(fibre, vec2(at.x * 0.16, at.y * 0.10 + age * 0.22)).r - 0.5;
	float body = (grow * 0.50 - length(vec2(at.x * 0.90, (at.y - 0.16) * (at.y > 0.16 ? 1.55 : 0.80)))) * 1.35;
	for (int i = 0; i < 7; i++) {
		float n = float(i);
		float seat = (n - 3.0) / 3.0;
		float tall = grow * (1.16 - 0.46 * seat * seat - 0.34 * hash(n + 4.0)) * (0.93 + 0.07 * sin(age * 7.0 + n * 2.1));
		float foot = 0.34 * grow;
		float climb = (foot - at.y) / (tall + foot);
		if (climb <= 0.0 || climb >= 1.0) { continue; }
		float middle = seat * (0.44 + 0.17 * climb) + (0.05 * sin(climb * 5.2 + n * 1.9 - age * 5.0) + curl * 0.34) * climb;
		float wide = (0.15 + 0.05 * hash(n + 9.0)) * pow(1.0 - climb, 0.80) * smoothstep(0.0, 0.30, climb);
		body = join(body, (wide - abs(at.x - middle)) * 2.5, 0.14);
	}
	return body;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float grain = texture(fibre, UV * 2.9).g;
	float depth;
	if (way == 0) {
		depth = tongues(at);
	} else if (way == 1) {
		float spin = turn + far * 3.4 - age * 3.3;
		float arm = cloud(vec2(cos(spin), sin(spin)) * 0.17 + 0.4) - 0.5;
		float bands = 0.5 + 0.5 * sin(spin * 3.0 + arm * 5.0);
		depth = grow * (0.62 + 0.30 * bands) + arm * 0.55 - far;
	} else if (way == 2) {
		float near = shards(turn, far / max(grow, 0.05), 19.0, 0.0);
		float back = shards(turn, far / max(grow * 0.86, 0.05), 27.0, 0.37);
		depth = max(near, back) * 0.9 + (cloud(at * 0.3) - 0.5) * 0.10;
	} else {
		float swell = cloud(vec2(cos(turn), sin(turn)) * 0.20 + age * 0.12) - 0.5;
		float roll = 0.5 + 0.5 * sin(far * 17.0 - age * 13.0 + swell * 5.0);
		depth = grow * 0.92 + swell * 0.36 - far - 0.20 * roll * smoothstep(0.2, 0.7, far);
	}
	depth += (grain - 0.5) * 0.05;
	depth = min(depth, (1.0 - far) * 1.6);
	float dry = (1.0 - left) * 1.15 + (cloud(UV * 0.9 + 0.13) - 0.5) * 0.5 * (1.0 - left);
	depth -= dry;
	float body = smoothstep(0.0, 0.035, depth);
	float inner = smoothstep(0.15, 0.21, depth + (grain - 0.5) * 0.05);
	float core = smoothstep(0.33, 0.42, depth + (grain - 0.5) * 0.06);
	float shore = body * (1.0 - smoothstep(0.015, 0.07, depth));
	vec3 paint = mix(mix(deep, vec3(1.0, 0.95, 0.84), 0.22), mix(deep, bright, 0.45), inner);
	paint = mix(paint, mix(bright, vec3(1.0, 0.98, 0.88), 0.30), core);
	paint = mix(paint, deep * 0.62, shore * 0.75);
	paint *= 0.92 + 0.14 * grain;
	COLOR = vec4(paint, body * (0.66 + 0.24 * inner) * smoothstep(0.0, 0.22, left));
}
