shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 조립형 특별 타워 부품 한 장의 본 그리기. 깊이를 쓴다: Sprite3D 의 OPAQUE_PREPASS 는 Mobile 렌더러에서 깊이를 쓰지 않아, 나중에 그려진 나무 · 바위가
// 앞에 세운 타워를 덮었다 (2026-12-23, tools/verify/tower_sweep -- --props). 내용은 tower_body.gdshaderinc, 재질 사슬은 TowerArt
#define PART
#include "res://game/entities/tower_body.gdshaderinc"
