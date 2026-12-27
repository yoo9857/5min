## 조합의 문장 그림과 색 · 소리. 문장은 tower_skin.medallion, 색과 소리는 종이에 찍히는 조합 그림(tower_bond)이 쓴다.
extends RefCounted

const CRESTS := preload("res://art/collection/trim/combo_crests.svg")
## 문장 시트 칸, 후광, 명문, 첫 타격음, 이어지는 타격 시각과 소리. 키는 번역에 영향받지 않는 part_sets.id.
const SETS := {
	"dragon_breath":[0,Color("ff4a0e"),Color("ffd45a"),"raid_breath",0.29,"cannon_fire"],
	"frost_beam":[1,Color("168aff"),Color("92ffff"),"laser_beam",0.57,"skill_frost_nova"],
	"thunder_volley":[2,Color("8042ff"),Color("bfeaff"),"atk_wand",0.41,"skill_lightning"],
	"tailwind":[3,Color("1bbab0"),Color("b5ffe4"),"skill_whirl",0.38,"arrow_whoosh"],
	"lionheart":[4,Color("ee361b"),Color("ffbf54"),"skill_earth_slam",0.32,"crit"],
	"tidal_echo":[5,Color("116fe8"),Color("66fff9"),"skill_chill_touch",0.44,"ice_pulse"],
	"eclipse":[6,Color("9036ff"),Color("f5beff"),"skill_void_burst",0.48,"atk_staff"],
	"heartwood":[7,Color("0bc581"),Color("deff87"),"skill_second_wind",0.54,"heal_chime"],
	"daybreak":[8,Color("ff8a0c"),Color("fff4a2"),"skill_holy_light",0.36,"heal_chime"],
	"stolen_hour":[9,Color("159acd"),Color("ffde84"),"raid_tick",0.51,"raid_bell_high"],
	"afterglow":[10,Color("ff6c20"),Color("fff693"),"skill_prayer",0.62,"heal_chime"],
	"briar_crown":[11,Color("e02764"),Color("ffa1ce"),"skill_thorns",0.45,"atk_sword"],
	"northern_star":[12,Color("5445ff"),Color("e5dbff"),"skill_star_rain",0.52,"ice_pulse"]
}
