## 스킬을 사용하는 용사와 맞는 적, 지면과 공중의 빛이 같은 팔레트를 사용한다.
extends RefCounted

## 먹 기술이 적을 칠 때 쓰는 빛 (흰색): BattleFx 가 이 색의 타격이면 치명타 불꽃 대신 먹 타격(흰 빛 한 줄 + 먹 튐)을 그린다
const INK_LIGHT := Color("f4f1ea")
## 문양 번호, 색, 마법진이 타는 시간, 판정 반경이 없는 기술의 표시 크기
const CAST := {
	"whirl":       [0, Color("41e6ff"), 0.58, 0.0],
	"earth_slam":  [1, Color("ffa33b"), 0.88, 0.0],
	"fireball":    [2, Color("ff6020"), 0.71, 0.0],
	"meteor":      [3, Color("ff7926"), 1.02, 0.0],
	"ring_shot":   [4, Color("ffe25c"), 0.57, 1.85],
	"star_rain":   [5, Color("af89ff"), 0.85, 2.45],
	"frost_nova":  [6, Color("58deff"), 1.05, 0.0],
	"chill_touch": [7, Color("66a6ff"), 0.82, 0.0],
	"second_wind": [8, Color("46ff94"), 1.02, 1.90],
	"prayer":      [9, Color("fff18b"), 1.18, 2.15],
	"battle_cry":  [10, Color("ffc22b"), 0.88, 2.38],
	"bloodlust":   [11, Color("ff294e"), 1.04, 1.91],
	"holy_light":  [12, Color("ffe594"), 1.02, 0.0],
	"lightning":   [13, Color("79afff"), 0.63, 0.0],
	"thorns":      [14, Color("9aef40"), 0.93, 0.0],
	"shadow_step": [15, Color("cf70ff"), 0.59, 0.0],
	"void_burst":  [16, Color("ad56ff"), 1.15, 0.0],
	"ink_flick":   [17, INK_LIGHT, 0.82, 0.0],
	"ink_brush":   [18, INK_LIGHT, 1.50, 0.0]
}

## 기술의 속성: 맞은 마물이 물들고 쓰러지는 모습 (game/entities/monster_fate.gd)
const FATE := {
	"fireball": &"burn", "meteor": &"burn", "frost_nova": &"freeze", "chill_touch": &"freeze", "lightning": &"shock",
	"void_burst": &"void", "shadow_step": &"void", "ink_flick": &"ink", "ink_brush": &"ink", "holy_light": &"holy"
}

## 먹으로 그리는 기술 (로웬): 섬광 대신 붓으로 벤 빛을 쓰고, 바닥 마법진도 먹으로 칠한다 (skill_floor 의 inked)
const INKED := [17, 18]


static func fate_of(id: String) -> StringName:
	return FATE.get(id, &"")


static func color_of(id: String) -> Color:
	return CAST[id][1] if CAST.has(id) else Color.TRANSPARENT
