## 스킬을 사용하는 용사와 맞는 적, 지면과 공중의 빛이 같은 팔레트를 사용한다.
extends RefCounted

## 먹 기술이 적을 칠 때 쓰는 빛 (흰색): BattleFx 가 이 색의 타격이면 별 모양 번쩍임 대신 먹 타격(흰 빛 한 줄 + 먹 튐)을 그린다
const INK_LIGHT := Color("f4f1ea")
## 문양 번호, 색, 잔광 시간, 판정 반경이 없는 기술의 표시 크기, 공중 그림 반폭과 반높이
const CAST := {
	"whirl":       [0, Color("41e6ff"), 0.58, 0.0, 2.25, 1.40],
	"earth_slam":  [1, Color("ffa33b"), 0.88, 0.0, 2.10, 1.75],
	"fireball":    [2, Color("ff6020"), 0.71, 0.0, 1.80, 2.10],
	"meteor":      [3, Color("ff7926"), 1.02, 0.0, 2.87, 3.30],
	"ring_shot":   [4, Color("ffe25c"), 0.57, 1.85, 1.85, 1.40],
	"star_rain":   [5, Color("af89ff"), 0.85, 2.45, 2.25, 1.95],
	"frost_nova":  [6, Color("58deff"), 1.05, 0.0, 2.40, 1.75],
	"chill_touch": [7, Color("66a6ff"), 0.82, 0.0, 1.70, 1.55],
	"second_wind": [8, Color("46ff94"), 1.02, 1.90, 1.54, 1.95],
	"prayer":      [9, Color("fff18b"), 1.18, 2.15, 1.83, 2.60],
	"battle_cry":  [10, Color("ffc22b"), 0.88, 2.38, 2.20, 1.85],
	"bloodlust":   [11, Color("ff294e"), 1.04, 1.91, 1.92, 1.84],
	"holy_light":  [12, Color("ffe594"), 1.02, 0.0, 2.87, 2.92],
	"lightning":   [13, Color("79afff"), 0.63, 0.0, 1.98, 3.15],
	"thorns":      [14, Color("9aef40"), 0.93, 0.0, 1.92, 1.65],
	"shadow_step": [15, Color("cf70ff"), 0.59, 0.0, 1.78, 1.63],
	"void_burst":  [16, Color("ad56ff"), 1.15, 0.0, 2.10, 1.68],
	"ink_flick":   [17, INK_LIGHT, 0.82, 0.0, 1.90, 1.70],
	"ink_brush":   [18, INK_LIGHT, 1.50, 0.0, 2.90, 1.90]
}

## 옛 그림 층 (SkillFx): 솟는 기둥 · 공중 그림 한 장 · 흩날리는 파편. 불길 묶음(SkillPlasma)이 맡은 뒤로 스티커처럼 떠 보이던 것은 그리지 않는다
## (문양 번호 → 빼는 층): 대지 강타의 바위와 네모 파편 · 화염구와 유성의 불꽃 그림과 돌 조각 · 서리의 얼음 창과 결정 ·
## 함성과 피의 갈망의 윤곽선 불꽃과 흰 곡선 · 성광의 날개와 흰 깃 · 가시 덩굴의 구슬 줄기와 잎사귀 판.
## 먹물 날리기 · 일필휘지(17 · 18)는 먹(SkillPlasma 의 INK 판 + 지면의 먹 자국)만 그리고 옛 층은 하나도 쓰지 않는다.
## 지면은 모든 기술이 같은 마법진(skill_floor.gdshader) 위에 서고, FLOOR_DIM 으로 문양 번호마다 진하기를 낮출 수 있다.
const STACK := 1
const AIR := 2
const MOTES := 4
const HIDE := { 1: STACK | AIR | MOTES, 2: AIR | MOTES, 3: AIR | MOTES, 6: STACK | AIR | MOTES, 7: STACK | AIR | MOTES,
	10: STACK | AIR, 11: STACK | AIR, 12: STACK | AIR, 14: STACK | AIR, 17: STACK | AIR | MOTES, 18: STACK | AIR | MOTES }
const FLOOR_DIM := {}
## 먹으로 그리는 기술 (로웬): 빛줄기 테두리(SkillPlasma.halo)를 세우지 않고, 바닥 마법진도 먹으로 칠한다 (skill_floor 의 inked)
const INKED := [17, 18]


static func hidden(mode: int) -> int:
	return int(HIDE.get(mode, 0))


static func floor_strength(mode: int) -> float:
	return float(FLOOR_DIM.get(mode, 1.0))


static func color_of(id: String) -> Color:
	return CAST[id][1] if CAST.has(id) else Color.TRANSPARENT
