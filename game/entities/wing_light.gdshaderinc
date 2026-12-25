// 용사 등의 빛 날개 (HeroWings). 그림도 윤곽선도 없는 빛이다: 어깨뼈에서 뿜어 나온 빛줄기가 굽이치며 흘러내리고, 그 사이에 오로라 막이 드리운다.
// 빛줄기의 길은 WingPlumage 의 표(plumage), 몸을 따라오는 모양은 용사가 조금 전에 지나온 자리(trail)가 정한다.
// 단위는 용사 그림 px(키 420), 원점은 날개뼈, 위가 +y. 전투(3D)와 로비(2D)가 같은 식을 쓴다. 색은 화면에 보이는 값(sRGB)으로 섞는다
// COLOR.r × 255 = 무엇: 0 빛줄기 · 10 어깨 빛 · 20 불티, COLOR.g × 255 = 번호. UV = 빛줄기 (너비 0~1, 뿌리 0 ~ 끝 1) · 네모 (0~1)
uniform sampler2D plumage : filter_nearest, repeat_disable;
uniform sampler2D grain : filter_linear, repeat_enable; // 고르게 흩은 값 (GRAIN × GRAIN)
uniform float side = 1.0;
uniform vec2 facing = vec2(0.0, 1.0); // 용사가 보는 화면 방향 (x 오른쪽, y 카메라 쪽)
uniform vec2 trail[6]; // 지금 자리에서 본, 조금씩 더 전에 있던 자리 (px, 위가 +y): 빛줄기의 뿌리 ~ 끝
uniform float reach = 1.0;
uniform float tilt = 0.0; // 바깥쪽으로 눕힌 각도 (라디안)
uniform float clock = 0.0;
uniform float flow = 0.0; // 빛이 흐른 양: 달리면 빨라진다. 시간에 빠르기를 곱하면 빠르기가 바뀔 때 물결이 튀므로 쌓아서 준다
uniform float phase = 0.0; // 날갯짓
uniform float swing = 0.07; // 날갯짓의 크기 (라디안)
uniform float spread = 1.0; // 0 접힘 ~ 1 펼침
uniform float flare = 0.0; // 공격 순간의 번쩍임
uniform float front = 0.0; // 1 = 등이 보여 몸 앞에 그린다
uniform float strength = 1.0;
uniform float bloom = 1.0; // 화면 빛 번짐이 있는 곳(전투)에서 가장 밝은 곳을 1 보다 밝게
uniform vec4 core = vec4(1.0); // 뜨거운 가운데
uniform vec4 tone = vec4(1.0); // 몸통
uniform vec4 rim = vec4(1.0); // 가장자리 · 끝

const float GRAIN = 64.0;
const float WING_TILT = 0.30; // 내려다보는 카메라: 뒤로 간 만큼 화면에서 위로

varying vec2 wing_at; // 빛줄기: x = 가운데에서 벗어난 거리 (wing_fold.y 로 나누면 너비 -1~1), y = 뿌리 0 ~ 끝 1
varying vec4 wing_id; // x = 무엇, y = 종류(0 막 · 0.5 줄기 · 1 실, 불티는 밝기), z = 제멋, w = 아래 0 ~ 위 1
varying vec2 wing_fold; // x = 띠의 꼬임: 1 앞면 ~ 0 모로 섬 ~ -1 뒷면, y = 띠의 폭 (폭이 변하는 띠는 거리와 폭을 따로 넘겨야 삼각형 사이에서 무늬가 꺾이지 않는다)
varying vec3 wing_show; // x = 몸 앞쪽으로 넘어온 부분은 0, y = 카메라에 가까운 정도 (px), z = 날개뼈에서 떨어진 거리 (px)

float wing_noise(vec2 p) {
	vec2 f = fract(p);
	return textureLod(grain, (floor(p) + f * f * (3.0 - 2.0 * f) + 0.5) / GRAIN, 0.0).r;
}

float wing_rand(float n) {
	return fract(sin(n * 12.9898 + 4.137) * 43758.5453);
}

vec2 wing_ray(float a) {
	return vec2(cos(a), sin(a));
}

vec2 wing_past(float t) {
	float k = clamp(t, 0.0, 1.0) * 4.999;
	int i = int(k);
	return mix(trail[i], trail[i + 1], smoothstep(0.0, 1.0, fract(k)) * 0.5 + fract(k) * 0.5);
}

// 날개는 진짜 입체다: 등에 붙은 판이 뒤로 젖혀지고 바깥으로 갈수록 오목하게 감기며, 용사가 도는 만큼 같이 돈다 → 여덟 방향의 두께 · 원근이 저절로 맞는다.
// b = 날개 평면의 점 (바깥, 위), far = 뿌리 0 ~ 끝 1. 결과 z = 카메라에 가까운 정도(px)
vec3 wing_view(vec2 b, float far) {
	float turned = abs(facing.x);
	float flat_on = smoothstep(0.72, 1.0, turned);
	// 날갯짓은 어깨에서 시작해 끝으로 번진다. 내릴 때가 올릴 때보다 빠르다
	float beat = phase - far * 1.6 - side * 0.18;
	float stroke = swing * (sin(beat) + 0.30 * sin(beat * 2.0 + 0.7)) * (0.35 + 0.65 * far);
	float turn = stroke - tilt;
	b = vec2(b.x * cos(turn) - b.y * sin(turn), b.x * sin(turn) + b.y * cos(turn)) * reach;
	// 뒤로 젖힌 각도: 앞 · 뒤 · 사선은 활짝, 옆모습은 뒤로 모은다
	float swept = mix(0.14 - 0.24 * turned, 0.98, flat_on) + stroke * 1.1 + 0.20 * clamp(b.x / 200.0, 0.0, 1.3);
	vec2 plane = vec2(cos(swept), sin(swept)); // (바깥, 뒤)
	vec2 outer = side * vec2(-facing.y, facing.x); // 화면 바닥 (오른쪽, 카메라 쪽)
	vec2 floor_at = outer * plane.x * b.x - facing * (plane.y * b.x + 0.08 * max(b.y, 0.0));
	vec2 p = vec2(floor_at.x, b.y) * (1.0 + floor_at.y / 1100.0) - vec2(0.0, floor_at.y * WING_TILT);
	return vec3(p, floor_at.y);
}

vec3 wing_stream(int n, inout vec2 at, out vec4 id, out vec2 fold) {
	vec4 a = texelFetch(plumage, ivec2(n, 0), 0);
	vec4 b = texelFetch(plumage, ivec2(n, 1), 0);
	float u = at.y;
	float own = b.y * 6.2832;
	id = vec4(0.0, b.x, b.y, b.z);
	// 접으면 부채처럼 모이고, 숨 쉬듯 벌어졌다 모인다. 줄기마다 길어졌다 짧아진다
	float fan = mix(0.20, 1.0, spread) + 0.05 * sin(phase - 0.6) + 0.08 * flare;
	float angle = mix(0.55, a.x, fan) + 0.05 * sin(clock * 0.7 + own);
	float len = a.y * mix(0.35, 1.0, spread) * (1.0 + 0.10 * sin(clock * 0.6 + own * 1.7) + 0.14 * flare);
	float curl = a.w * (1.0 + 0.22 * sin(clock * 0.5 + own * 2.3));
	vec2 way = wing_ray(angle + curl * u * 0.5);
	vec2 across = wing_ray(angle + curl * u + 1.5708);
	// S 자로 흐르는 결: 어깨에서 솟았다가 휘어 내리고 끝이 다시 들린다. 이웃한 줄기는 날개깃처럼 차례로 (b.z), 물결은 뿌리에서 끝으로 천천히 번진다
	float turn_by = b.z * 1.5 + (b.y - 0.5) * 0.5;
	float sway = sin(flow * 0.95 - u * 2.2 - turn_by);
	float bow = sin(u * 5.7 - 0.35 + 0.45 * sway) + 0.34;
	float wave = (0.105 * bow + 0.060 * sway * u) * smoothstep(0.0, 0.34, u) * len;
	// 띠는 끝으로 갈수록 꼬이고, 꼬인 마디가 끝으로 흘러간다. 모로 선 곳은 가늘고 밝다
	fold.x = mix(1.0, cos(u * (2.3 + 1.2 * b.y) - flow * 0.55 + own), smoothstep(0.08, 0.45, u) * step(0.25, b.x));
	fold.y = a.z * 0.5 * mix(1.0, 0.16 + 0.84 * abs(fold.x), step(0.25, b.x)) * mix(0.45, 1.0, spread);
	at.x *= fold.y;
	vec2 p = way * len * u + across * (wave + at.x);
	vec3 out_at = wing_view(p, u);
	// 끝으로 갈수록 용사가 더 전에 있던 자리를 따라온다
	out_at.xy += wing_past(u * mix(0.72, 1.0, b.y)) * smoothstep(0.0, 0.35, u);
	return out_at;
}

vec3 wing_place(vec2 uv, float kind, float n, out vec2 at, out vec4 id, out vec2 fold) {
	fold = vec2(1.0);
	vec2 corner = uv * 2.0 - 1.0;
	at = corner;
	id = vec4(kind, 1.0, 0.0, 1.0);
	if (kind > 19.0) {
		float seed = wing_rand(n * 3.7 + side);
		float life = fract(clock * mix(0.10, 0.22, seed) + seed * 7.0);
		float a = mix(-0.5, 1.3, wing_rand(n + 9.0));
		vec3 p = wing_view(wing_ray(a) * mix(60.0, 210.0, wing_rand(n + 21.0)), 0.8);
		p.xy += wing_past(0.25 + 0.75 * life) * mix(1.5, 4.5, life) + vec2(sin(clock * 1.1 + seed * 9.0) * 13.0, life * 42.0 - 10.0);
		p.xy += corner * mix(2.2, 5.6, seed * seed);
		id.y = sin(3.14159 * life) * mix(0.3, 1.0, wing_rand(n + 3.0)) * spread;
		return p;
	}
	if (kind > 9.0) {
		return wing_view(vec2(30.0, 14.0), 0.0) + vec3(corner * vec2(92.0, 86.0) * reach, 0.0);
	}
	at = vec2(corner.x, uv.y);
	return wing_stream(int(n), at, id, fold);
}

// 몸 앞에 그리는 날개라도 얼굴 쪽(보는 방향)으로는 넘어오지 않고, 머리 · 몸 위를 지나는 동안은 옅다. p = 날개뼈에서의 자리
float wing_clear(vec2 p) {
	float ahead = p.x * sign(facing.x);
	float column = 1.0 - smoothstep(42.0, 104.0, abs(p.x));
	float head = column * smoothstep(-10.0, 50.0, p.y) * (1.0 - smoothstep(0.75, 0.97, abs(facing.x)));
	return (1.0 - front * smoothstep(0.75, 0.97, abs(facing.x)) * smoothstep(10.0, 26.0, ahead)) * (1.0 - 0.80 * front * head);
}

// 미리 곱한 색 (rgb = 더하는 빛, a = 뒤를 가리는 정도): 밝은 풀밭에서도 하얗게 뜨지 않고 금빛이 남을 만큼만 가린다
vec4 wing_light(vec2 at, vec4 id, vec3 show, vec2 twist) {
	float lit = strength * show.x;
	if (id.x > 9.0) {
		float soft = max(0.0, 1.0 - length(at));
		if (id.x > 19.0) {
			float a = smoothstep(0.0, 0.8, soft) * id.y * lit * (1.0 + flare);
			return vec4(mix(tone.rgb, core.rgb, soft) * a * 1.25 * bloom, a * 0.35);
		}
		float a = soft * soft * (0.34 + 0.05 * sin(clock * 1.7)) * mix(1.0, 0.40, front) * lit * (1.0 + mix(1.2, 0.3, front) * flare);
		return vec4(mix(tone.rgb, core.rgb, soft * 0.7) * a, a * 0.35);
	}
	float x = at.x / twist.y;
	float fold = twist.x;
	float u = at.y;
	float seed = id.z;
	float run = flow * 0.38 + seed * 9.0;
	// 등에서는 스며 나오듯 밝아지고, 끝은 옅어지며 사라진다
	// 등이 보일 때는 몸 위를 지나는 만큼 더 옅고, 공격의 번쩍임도 몸 밖에서 터진다
	float away = smoothstep(24.0, 120.0, show.z);
	float born = smoothstep(2.0, 46.0, show.z) * mix(1.0, 0.34 + 0.66 * away, front);
	float burst = flare * mix(1.0, away, max(front, 0.5));
	float gone = pow(max(1.0 - u, 0.0), 0.75);
	// 빛이 뿌리에서 끝으로 뭉쳤다 풀렸다 하며 흘러간다
	float pulse = 0.55 + 0.70 * wing_noise(vec2(u * 3.2 - run * 2.0, seed * 37.0));
	float beat = fract(u * 0.75 - flow * 0.29 + seed * 5.0) - 0.5;
	pulse += 0.55 * exp(-beat * beat * 90.0);
	// 공격하면 빛의 파동이 뿌리에서 끝으로 터져 나간다
	float shock = u - (1.0 - flare) * 1.25;
	float surge = exp(-shock * shock * 38.0) * smoothstep(0.0, 0.12, flare) * away;
	// 위의 긴 줄기가 주인공, 아래는 받쳐 준다
	pulse *= mix(0.62, 1.18, smoothstep(0.1, 0.9, id.w)) * (1.0 + 0.9 * surge);
	if (id.y < 0.25) {
		// 오로라 막: 아래 가장자리가 밝고 위로 풀어지며, 세로 빛살이 커튼 주름처럼 천천히 옮겨 다닌다
		float up = x * 0.5 + 0.5;
		float hem = smoothstep(0.0, 0.5, up) * pow(max(1.0 - up, 0.0), 1.3) * 1.5 * mix(0.35, 1.0, id.w) * (1.0 - 0.6 * u);
		float ray = wing_noise(vec2(u * 15.0 - run * 0.9, seed * 11.0 + up * 0.5)) * 0.6 + wing_noise(vec2(u * 34.0 + run * 0.7, seed * 19.0 + up * 0.4)) * 0.4;
		float fold = wing_noise(vec2(u * 3.0 - run * 1.1, seed * 5.0));
		float a = hem * (0.18 + 1.05 * ray * ray) * (0.35 + 0.95 * fold) * born * gone * smoothstep(0.0, 0.18, u) * lit * 0.95 * (1.0 + 0.8 * burst);
		vec3 hue = mix(tone.rgb, rim.rgb, clamp(up * 1.5 + u * 0.35 - 0.25, 0.0, 1.0));
		hue = mix(hue, core.rgb, clamp((1.0 - up) * ray * 0.55 + burst * 0.4, 0.0, 1.0));
		return vec4(hue * a, a * 0.55);
	}
	bool fine = id.y > 0.75;
	// 빛줄기: 어깨에서 좁게 나와 넓어졌다가 끝에서 뾰족하게 사라지는 띠. 아래 가장자리에 뜨거운 줄이 흐르고 위로 옅어진다
	float thin = (0.30 + 0.70 * smoothstep(0.0, 0.34, u)) * pow(max(1.0 - u, 0.0001), 0.55);
	float across = x / thin;
	float open = smoothstep(0.0, 0.45, abs(fold)); // 모로 선 마디에서는 두 가장자리가 하나로 만나 줄이 끊기지 않는다
	float leaf = across * (fold < 0.0 ? -1.0 : 1.0);
	float round_body = exp(-across * across * 3.4);
	float body = fine ? round_body : mix(round_body, smoothstep(-1.0, -0.55, leaf) * pow(clamp((1.0 - leaf) / 1.55, 0.0, 1.0), 1.35), open);
	body *= 1.0 - smoothstep(0.88, 1.0, abs(x));
	float hot = leaf + (fine ? 0.0 : 0.52 * open);
	float edge = 1.0 - abs(fold); // 모로 서면 빛이 겹쳐 밝아진다
	float thread = exp(-hot * hot * (fine ? 7.0 : 26.0));
	float silk = 0.45 + 0.85 * wing_noise(vec2(across * 3.4 + seed * 29.0, u * 2.6 - run * 1.4));
	float a = (body * (fine ? 0.10 : 0.92) * silk + thread * body * (fine ? 0.45 : 0.50)) * pulse * born * gone * lit * (1.0 + 0.45 * burst) * (0.85 + 0.55 * edge) * (fold < 0.0 ? mix(1.0, 0.80, open) : 1.0);
	float heat = clamp(thread * (fine ? 0.65 : 0.95) * (1.0 - 0.80 * u) * pulse + body * silk * (0.10 + 0.22 * (1.0 - u)) + edge * thread * 0.25 + surge * 0.25 + burst * 0.10, 0.0, 1.0);
	vec3 hue = mix(rim.rgb, tone.rgb, clamp(body * silk * 1.25 + 0.10 - u * 0.22 + thread * 0.5 - (fold < 0.0 ? 0.25 * open : 0.0), 0.0, 1.0));
	hue = mix(hue, core.rgb, heat);
	a = min(a, 1.0);
	return vec4(hue * a * (1.0 + (bloom - 1.0) * heat * 0.8), a * 0.80);
}
