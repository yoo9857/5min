shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "res://core/screen_color.gdshaderinc"
// 투석기가 던진 돌 하나 (war_shots.gd). part: 0 바위 (면을 깎아 만든 덩어리가 실제로 구른다) · 1 떨어질 때의 흙덩이와 먼지 · 2 땅의 그림자와 패인 자국
// flight = 0 → 1 날아온 몫, age = 땅에 닿은 뒤의 초 (나는 동안은 음수), rest = 박혀 있는 시간

uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform int part = 0;
uniform float seed = 0.0;
uniform float flight = 0.0;
uniform float age = -1.0;
uniform float rest = 9.0;
uniform float calm = 1.0;

const vec3 MOON = vec3(-0.52, 0.66, 0.54);
const int FACES = 17;

void vertex() {
	if (part < 2) {
		vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
		vec4 point = VIEW_MATRIX * MODEL_MATRIX[3] + vec4((VERTEX.xy + vec2(0.0, part == 1 ? 0.42 : 0.0)) * size, 0.0, 0.0);
		point.xyz *= 1.0 - 0.62 / max(1.0, -point.z);
		POSITION = PROJECTION_MATRIX * point;
	} else {
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0);
	}
}

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return texture(noise_lattice, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

float dice(float n) {
	return fract(sin(n * 91.7 + seed * 47.3) * 43758.5);
}

// 볼록한 덩어리: 고르게 흩은 면들로 구를 깎는다. 앞면 가운데 가장 가까운 것이 보이는 면이다
vec4 stone(vec2 q) {
	float turn = flight * 9.0 + seed * 6.28;
	float tip = flight * 5.6 + seed * 3.0;
	mat3 roll = mat3(vec3(cos(turn), 0.0, sin(turn)), vec3(0.0, 1.0, 0.0), vec3(-sin(turn), 0.0, cos(turn)))
		* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(tip), sin(tip)), vec3(0.0, -sin(tip), cos(tip)));
	float front = 9.0;
	float next = 9.0;
	float back = -9.0;
	vec3 facet = vec3(0.0, 0.0, 1.0);
	float own = 0.0;
	for (int i = 0; i < FACES; i++) {
		float k = float(i);
		float y = 1.0 - 2.0 * (k + 0.5) / float(FACES);
		float a = k * 2.39996 + 0.7 * dice(k);
		vec3 n = roll * vec3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y));
		float reach = 0.60 + 0.26 * dice(k + 20.0);
		float z = (reach - dot(n.xy, q)) / (abs(n.z) < 0.001 ? 0.001 : n.z);
		if (n.z > 0.0) {
			if (z < front) { next = front; front = z; facet = n; own = k; } else { next = min(next, z); }
		} else {
			back = max(back, z);
		}
	}
	float thick = front - back;
	if (thick <= 0.0) { return vec4(0.0); }
	float edge = next - front;
	// 그림 속 돌처럼: 면마다 세 톤, 붓 자국, 면이 만나는 곳의 먹선과 그 옆의 긁힌 빛
	vec2 brush = mat2(vec2(0.86, 0.5), vec2(-0.5, 0.86)) * (q + own * 1.7);
	float grain = lattice(brush * vec2(5.0, 9.0)) * 0.5 + lattice(brush * vec2(13.0, 21.0)) * 0.3 + lattice(q * 34.0) * 0.2;
	float lum = max(0.0, dot(facet, normalize(MOON))) + 0.34 * (grain - 0.5) + 0.12 * (dice(own + 70.0) - 0.5);
	vec3 c = mix(vec3(0.0050, 0.0040, 0.0085), vec3(0.0230, 0.0195, 0.0270), smoothstep(0.08, 0.26, lum));
	c = mix(c, vec3(0.0590, 0.0520, 0.0570), smoothstep(0.42, 0.58, lum));
	c = mix(c, vec3(0.1150, 0.1040, 0.1050), smoothstep(0.80, 0.92, lum));
	c *= 1.0 - 0.72 * (1.0 - smoothstep(0.0, 0.035, edge));
	c += vec3(0.040, 0.036, 0.038) * smoothstep(0.035, 0.055, edge) * (1.0 - smoothstep(0.06, 0.10, edge)) * smoothstep(0.35, 0.75, lum) * step(0.42, grain);
	// 달아오른 금: 날아오는 동안 밝고, 박힌 뒤 천천히 식는다. 몇 면에만, 가늘게
	float hot = age < 0.0 ? 1.0 : exp(-age * 0.42) * (0.86 + 0.14 * sin(age * 7.0));
	float bend = lattice(q * 2.1 + own * 5.3) * 0.7 + lattice(q * 6.3 + own * 2.9) * 0.3;
	float vein = (1.0 - smoothstep(0.0, 0.028, abs(bend - 0.5))) * step(0.45, dice(own + 40.0)) * smoothstep(0.30, 0.52, grain);
	float seep = (1.0 - smoothstep(0.0, 0.10, abs(bend - 0.5))) * step(0.45, dice(own + 40.0));
	c += vec3(0.20, 0.030, 0.002) * seep * hot;
	c = mix(c, mix(vec3(0.55, 0.075, 0.004), vec3(1.05, 0.36, 0.035), hot), vein * min(1.0, hot * 1.4));
	// 불에 싸인 가장자리
	c += vec3(0.50, 0.105, 0.008) * hot * (age < 0.0 ? 1.0 : 0.35) * smoothstep(0.55, 0.0, thick) * (0.5 + grain);
	c *= mix(age < 0.0 ? 0.75 : 0.15, 1.0, smoothstep(0.0, 0.16, thick));
	return vec4(c, smoothstep(0.0, 0.05, thick));
}

vec4 thrown(vec2 uv) {
	vec2 q = vec2(uv.x - 0.5, 0.5 - uv.y) * 2.0;
	float sink = age < 0.0 ? 0.0 : smoothstep(rest - 2.6, rest, age) * 1.1;
	vec4 c = stone(q + vec2(0.0, sink));
	if (age >= 0.0) {
		// 밑동은 튀어 오른 흙에 묻힌다
		float bank = -0.40 + 0.15 * lattice(vec2(q.x * 3.0 + seed * 40.0, 3.0)) + 0.10 * lattice(vec2(q.x * 9.0, seed * 30.0)) - 0.30 * q.x * q.x;
		c.rgb = mix(c.rgb, vec3(0.020, 0.012, 0.012), 1.0 - smoothstep(bank, bank + 0.22, q.y));
		c.a *= smoothstep(bank - 0.03, bank + 0.03, q.y);
	}
	return vec4(c.rgb * c.a, c.a);
}

vec4 burst(vec2 uv) {
	vec2 q = vec2((uv.x - 0.5) * 7.0, (1.0 - uv.y) * 5.0 - 0.4);
	float t = max(age, 0.0);
	vec4 sum = vec4(0.0);
	// 먼지: 낮게 퍼지는 덩이들. 가장자리는 몽글몽글하고 위쪽만 달빛을 받는다
	float spread = 1.0 - exp(-t * 3.4);
	float dust = -1.0;
	float lift = 0.0;
	float weight = 0.0001;
	for (int i = 0; i < 8; i++) {
		float k = float(i);
		float way = (k - 3.5) / 3.5;
		vec2 at = vec2(way * (0.7 + 1.8 * spread) + 0.3 * (dice(k) - 0.5), 0.10 + (1.0 - abs(way)) * (0.5 + 1.0 * spread) * (0.55 + 0.6 * dice(k + 9.0)));
		float r = (0.42 + 0.78 * spread) * (0.75 + 0.5 * dice(k + 5.0)) * (1.0 - 0.25 * abs(way));
		float d = 1.0 - length(q - at) / r;
		float near = max(0.45 - abs(dust - d), 0.0) / 0.45;
		dust = max(dust, d) + near * near * 0.11;
		float w = exp(6.0 * d);
		lift += w * (q.y - at.y) / r;
		weight += w;
	}
	float curl = lattice(q * 2.4 + seed * 60.0 - vec2(0.0, t * 0.8)) * 0.6 + lattice(q * 5.6 + seed * 20.0) * 0.4;
	float body = dust + (curl - 0.5) * 0.75;
	float thin = 1.0 - smoothstep(0.35, 1.6, t);
	float cover = smoothstep(0.02 + 0.45 * (1.0 - thin), 0.16 + 0.55 * (1.0 - thin), body) * smoothstep(-0.30, 0.02, q.y + 0.42 * (curl - 0.5)) * 0.84 * (0.35 + 0.65 * thin);
	vec3 haze = mix(vec3(0.022, 0.014, 0.018), vec3(0.108, 0.078, 0.080), smoothstep(-0.3, 0.7, lift / weight + 1.3 * (curl - 0.5)));
	haze += vec3(0.75, 0.22, 0.03) * exp(-t * 6.0) * (1.0 - smoothstep(0.0, 1.6, length(q - vec2(0.0, 0.5))));
	sum = vec4(haze * cover, cover);
	// 흙덩이: 저마다 포물선으로 튀어 올랐다 떨어진다. 몇은 아직 불이 붙어 있다
	for (int i = 0; i < 20; i++) {
		float k = float(i);
		vec2 push = vec2((dice(k + 60.0) - 0.5) * 6.4, 3.4 + 4.2 * dice(k + 80.0));
		vec2 at = vec2(push.x * t, push.y * t - 5.4 * t * t);
		if (at.y < -0.05 && t > 0.1) { continue; }
		float spin = t * (5.0 + 9.0 * dice(k + 30.0)) + k;
		vec2 p = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * (q - at);
		bool lit = dice(k + 120.0) > 0.60;
		float size = lit ? 0.022 + 0.030 * dice(k + 100.0) : 0.050 + 0.10 * dice(k + 100.0);
		float d = max(max(abs(p.x) * 0.95, abs(p.y) * 1.25), (abs(p.x) + abs(p.y)) * 0.74);
		float a = 1.0 - smoothstep(size * 0.86, size, d);
		vec3 clod = lit ? mix(vec3(1.5, 0.52, 0.06), vec3(0.6, 0.08, 0.005), clamp(t * 1.1, 0.0, 1.0)) : mix(vec3(0.010, 0.006, 0.007), vec3(0.060, 0.038, 0.034), step(0.0, p.y - p.x));
		sum = vec4(mix(sum.rgb, clod, a), max(sum.a, a));
	}
	// 부딪히는 순간의 빛
	float flash = exp(-t * 15.0) * calm;
	sum.rgb += vec3(1.5, 0.80, 0.28) * flash * pow(max(0.0, 1.0 - length((q - vec2(0.0, 0.4)) * vec2(0.55, 0.8))), 2.0);
	return sum;
}

vec4 scar(vec2 uv) {
	vec2 q = uv * 2.0 - 1.0;
	float d = length(q);
	if (age < 0.0) {
		// 다가올수록 작고 짙어지는 그림자
		float fall = smoothstep(0.45, 1.0, flight);
		float shade = (1.0 - smoothstep(0.10, mix(0.95, 0.40, fall), d)) * fall * 0.62;
		return vec4(vec3(0.004, 0.002, 0.006) * shade, shade);
	}
	float a = atan(q.y, q.x);
	float ray = lattice(vec2(a * 3.2 + seed * 50.0, seed * 9.0)) * 0.6 + lattice(vec2(a * 9.0, seed * 21.0)) * 0.4;
	float rough = lattice(q * 7.0 + seed * 33.0);
	float soot = 1.0 - smoothstep(0.30, 0.62 + 0.40 * ray, d + 0.12 * (rough - 0.5));
	float rim = smoothstep(0.24, 0.34, d) * (1.0 - smoothstep(0.36, 0.50, d + 0.10 * (rough - 0.5)));
	float ebb = 1.0 - smoothstep(rest - 1.6, rest, age);
	vec3 c = mix(vec3(0.004, 0.0025, 0.004), vec3(0.075, 0.040, 0.034), rim * (0.4 + 0.6 * smoothstep(-0.4, 0.5, -q.y - q.x * 0.6)) * (0.6 + 0.7 * rough));
	c += vec3(0.42, 0.075, 0.006) * exp(-age * 1.3) * (1.0 - smoothstep(0.05, 0.40, d)) * smoothstep(0.42, 0.62, rough);
	float cover = soot * 0.84 * ebb;
	return vec4(c * cover, cover);
}

void fragment() {
	vec4 c = part == 0 ? thrown(UV) : (part == 1 ? burst(UV) : scar(UV));
	if (c.a + c.r < 0.004) { discard; }
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a, 0.0, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
