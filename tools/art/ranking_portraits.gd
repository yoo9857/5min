## godot --headless --path . --script res://tools/art/ranking_portraits.gd
## 원화와 도감의 눈 좌표에서 순위표에 쓰는 얼굴만 모은다. 런타임은 테이블에 없는 새 직업만 도감 축소본을 쓴다.
extends SceneTree

const FOCUS := {
	"swordsman":Vector3(0.50,0.44,0.82),"mage":Vector3(0.50,0.50,0.84),"lancer":Vector3(0.50,0.50,0.80),
	"paladin":Vector3(0.50,0.42,0.80),"assassin":Vector3(0.50,0.50,0.78),"priest":Vector3(0.50,0.50,0.82),
	"warlock":Vector3(0.50,0.50,0.80),"frost_witch":Vector3(0.50,0.50,0.84),"druid":Vector3(0.50,0.49,0.92),
	"pyromancer":Vector3(0.50,0.50,0.80),"archivist":Vector3(0.50,0.47,0.80),"knight":Vector3(0.50,0.51,0.76),
	"berserker":Vector3(0.48,0.48,0.84),"bellkeeper":Vector3(0.52,0.50,0.79)
}
const SIZE := 192


func _init() -> void:
	_pack.call_deferred()


func _pack() -> void:
	var collection := load("res://game/app/pages/collection_art.gd") as GDScript
	var art := load("res://game/ui/ranking_art.gd") as GDScript
	var atlas := Image.create(SIZE*4,SIZE*4,false,Image.FORMAT_RGB8)
	var list: Array = art.FACES
	if list.size()>16:
		quit(1)
		return
	for i: int in list.size():
		var hero: String = list[i]
		var source := Image.load_from_file("res://art/collection/"+hero+".png")
		if source==null or source.is_empty():
			quit(1)
			return
		var eye: Vector2 = collection.EYES[hero]
		var focus: Vector3 = FOCUS.get(hero,Vector3(0.5,0.5,1.))
		var center := eye+(Vector2(focus.x,focus.y)-Vector2.ONE*0.5)*162.
		var scale_px := source.get_width()/408.
		var edge := roundi(focus.z*162.*scale_px)
		var rect := Rect2i(Vector2i((center*scale_px-Vector2.ONE*edge*0.5).round()),Vector2i.ONE*edge)
		if not Rect2i(Vector2i.ZERO,source.get_size()).encloses(rect):
			push_error(hero)
			quit(1)
			return
		var crop := source.get_region(rect)
		crop.convert(Image.FORMAT_RGB8)
		crop.resize(SIZE,SIZE,Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),Vector2i(i%4,i/4)*SIZE)
	var error := atlas.save_png("res://art/collection/trim/rank_faces.png")
	print("Portraits ",list.size()," / ",atlas.get_size()," ",error_string(error))
	quit(error)
