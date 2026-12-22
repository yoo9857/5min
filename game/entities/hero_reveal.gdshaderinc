// 용사 투시 창: 용사가 이 물체(나무 · 바위 · 덤불 · 타워) 뒤에 있으면, 용사 둘레 타원만 부드럽게 반투명으로 그려 용사가 비쳐 보이게 한다.
// 앞뒤는 깊이로 가린다 (모두 같은 visual.billboard_pull 로 당겨져 밑동 자리대로). 두 번 그린다:
//   본 그리기(불투명 · 깊이 씀)   — 창 안(hero_veil_d < 1)을 버린다
//   창 그리기(next_pass, 반투명) — 창 안만, 용사 겹(우선순위 16~30)보다 뒤에(Visuals.HERO_VEIL_PRIORITY) 그려 용사 위에 반투명으로 덮는다.
//                                  가운데 불투명도 keep → 가장자리 1 이라 바깥의 불투명한 부분과 이음매 없이 이어진다.
// 비용: 용사 자리(뷰 공간)와 "이 물체가 창에 닿을 수 있나"는 정점에서 한 번만(flat) 정하고, 닿지 않는 물체의 조각은 계산 없이 지나간다.
// 전역 값(project.godot [shader_globals])은 Battle._update_hero_reveal 이 매 프레임 넣는다.
//   hero_reveal       = (용사 몸 가운데: 발을 당긴 자리에서 카메라 위쪽으로 올린 월드 xyz, 반지름 월드 w — 0 이면 끔)
//   hero_reveal_shape = (가운데 불투명도 keep, 앞뒤 여유 월드, 가로 ÷ 세로, 가장자리 부드러움 시작 0~1)
global uniform vec4 hero_reveal;
global uniform vec4 hero_reveal_shape;

// 정점 단계: 밑동(origin_world) 둘레 size 안에 용사 창이 닿을 수 없으면 true
bool hero_veil_far(vec3 origin_world, float size) {
	return hero_reveal.w <= 0.0 || distance(origin_world.xz, hero_reveal.xz) > size + hero_reveal.w * 2.0;
}

// 정점 단계: 용사 몸 가운데의 뷰 공간 위치 (flat varying 으로 넘긴다)
vec3 hero_veil_view(mat4 view_matrix) {
	return (view_matrix * vec4(hero_reveal.xyz, 1.0)).xyz;
}

// 창이 0 에서 다 열리기까지의 앞뒤 거리 (뷰 깊이). 여유(margin)를 음수로 두어 용사가 물체 깊이를 넘기 전에 다 열리게 한다:
// 넘는 순간 깊이 검사가 용사를 가리므로, 그때 창이 덜 열려 있으면 용사가 통째로 사라졌다 다시 나타난다
// (2026-12-17: 여유 0.12 + 여는 거리 0.6 이라 나무를 지날 때마다 약 0.5칸 동안 용사가 사라졌다 — tools/verify/occlusion_sweep 의 seen)
#define HERO_VEIL_OPEN 0.1

// 창 안에서의 거리 (0 = 가운데, 1 = 가장자리). 이 조각이 용사보다 (여유만큼) 앞이 아니면 2.0.
// 앞선 만큼(여유 → 여유 + HERO_VEIL_OPEN) 창이 점점 커진다
// view_pos = 이 조각의 뷰 공간 위치 (카메라를 향한 판이라 판 전체가 같은 깊이), hero = hero_veil_view
float hero_veil_d(vec3 view_pos, vec3 hero) {
	float front = view_pos.z - hero.z;
	if (hero.z >= -0.01 || front <= hero_reveal_shape.y) {
		return 2.0;
	}
	float open = smoothstep(hero_reveal_shape.y, hero_reveal_shape.y + HERO_VEIL_OPEN, front);
	float k = view_pos.z / hero.z;
	return length((view_pos.xy - hero.xy * k) / (vec2(hero_reveal_shape.z, 1.0) * hero_reveal.w * k)) / max(open, 0.001);
}

// 창 그리기의 불투명도: 가운데 keep → 가장자리 1
float hero_veil_alpha(float d) {
	return mix(hero_reveal_shape.x, 1.0, smoothstep(hero_reveal_shape.w, 1.0, d));
}

// 용사가 물체 깊이를 넘은 뒤 물체를 용사 위에 덮는 정도: 넘는 순간 0 (앞에 있을 때와 같은 모습) → HERO_VEIL_SINK 뒤에서 1
#define HERO_VEIL_SINK 0.4
float hero_veil_behind(vec3 view_pos, vec3 hero) {
	return smoothstep(0.0, HERO_VEIL_SINK, view_pos.z - hero.z);
}

// 아래 그리기(용사보다 먼저, 창 안)의 깊이: 용사보다 앞인 물체를 용사 바로 뒤로 민다. 앞일수록 덜 밀어 물체끼리의 앞뒤는 그대로
// (한 MultiMesh 안은 정렬되지 않으므로 겹친 두 그루가 깊이로 가려져야 한다). 용사 겹은 몸 가운데에서 앞뒤로 0.06 안이라 0.15 를 띄운다
float hero_under_depth(vec3 view_pos, vec3 hero, mat4 projection) {
	float z = view_pos.z;
	if (z > hero.z - 0.15) {
		z = hero.z - 0.15 - 0.1 * exp(hero.z - view_pos.z);
	}
	vec4 clip = projection * vec4(view_pos.xy, z, 1.0);
	return clip.z / clip.w;
}
