## 여백을 잘라 붙인 유닛 시트 (tools/art/pack_sheets.py): 자른 뒤에도 칸 크기 · 발 자리가 그대로인지, 뒤집어 쓰는 마물이 좌우로 밀리지 않는지,
## 용의 컷이 제 묶음 안에 있고 옆 컷이 비치지 않게 가려지는지.
extends RefCounted

const KINS: Array[String] = ["frost/", "castle/"]


func run(check: Callable) -> void:
	_monsters(check)
	_sharp(check)
	_heroes(check)
	_dragon(check)


func _monsters(check: Callable) -> void:
	var ids: PackedStringArray = []
	for id: String in GameDB.monsters:
		ids.append(id)
	for kin: String in KINS:
		for folder: String in DirAccess.get_directories_at("res://art/sprites/" + kin):
			ids.append(kin + folder)
	var bad: PackedStringArray = []
	var sheets := 0
	for id: String in ids:
		var data := SpriteVisual.frames_of(id)
		if data.is_empty():
			continue
		var parts := _parts(data["frames"])
		sheets += int(not parts.is_empty())
		for part: AtlasTexture in parts:
			var right := part.get_size().x - part.margin.position.x - part.region.size.x
			if not _whole(part) or part.get_height() != int(data["frame_h"]) or not is_equal_approx(part.margin.position.x, right):
				bad.append(id)
				break
	check.call(bad.is_empty() and sheets > 10, "유닛 시트: 마물 %d종의 칸 크기 그대로, 좌우를 같은 만큼 잘라 뒤집어도 제자리 %s" % [sheets, ", ".join(bad)])


## 큰 모니터용 두 배 시트: 작은 시트와 컷 번호 · 재생 순서가 같고, 칸과 여백이 정확히 배수라 발 자리와 크기가 같으며, 휴대폰 묶음에서는 빠진다
func _sharp(check: Callable) -> void:
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg").split("\nplatform=")
	var kept: PackedStringArray = []
	for preset: String in presets.slice(1):
		if (preset.begins_with("\"iOS\"") or preset.begins_with("\"Android\"")) and not "art/sprites/*_hd*" in preset.get_slice("exclude_filter=", 1).get_slice("\n", 0):
			kept.append(preset.get_slice("\n", 0))
	check.call(kept.is_empty(), "유닛 시트: 휴대폰 묶음에 두 배 시트가 들어가지 않는다 %s" % ", ".join(kept))
	for id: String in GameDB.monsters:
		var folder := "res://art/sprites/%s/" % id
		if not FileAccess.file_exists(folder + id + "_hd.json"):
			continue
		var small: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + id + ".json"))
		var large: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + id + "_hd.json"))
		var times := float(large["scale"])
		var found := 0
		for page: Dictionary in [large["atlas"]] + (large["atlas_more"] as Array):
			found += (page["cells"] as Dictionary).size()
		var same: bool = small["anims"] == large["anims"] and found == int(small["frame_count"]) and times > 1.0
		for key: String in ["frame_w", "frame_h"]:
			same = same and is_equal_approx(float(small[key]) * times, float(large[key]))
		same = same and is_equal_approx(float(small["pad"][1]) * times, float(large["pad"][1]))
		var data := SpriteVisual.frames_of(id)
		var part := (data["frames"] as SpriteFrames).get_frame_texture(&"idle", 0) as AtlasTexture
		var wanted := SpriteVisual.SHARP.wanted()
		same = same and is_equal_approx(float(data["scale"]), times if wanted else 1.0) and SpriteVisual.SHARP.pictures(folder, id).has(part.atlas.resource_path)
		check.call(same, "유닛 시트: %s 두 배 시트의 컷 %d장이 작은 시트와 같은 순서 · 같은 발 자리" % [id, found])


func _heroes(check: Callable) -> void:
	var bad: PackedStringArray = []
	for hero: String in GameDB.classes:
		var parts := _parts(SpriteVisual.frames_of(HeroLook.body_id(hero))["frames"])
		for part: AtlasTexture in parts:
			var cut := SpriteVisual.cut_of(part)
			var middle: Vector2 = cut["middle"]
			var box: Vector4 = cut["cell"]
			var full := part.atlas.get_size()
			# 그림판 가운데 + 절반 크기로 되짚은 왼쪽 위가 여백의 시작과 같아야 윤곽 빛이 몸에 붙는다
			var corner := part.get_size() * 0.5 + Vector2(middle.x, -middle.y) - part.region.size * 0.5
			if not _whole(part) or not corner.is_equal_approx(part.margin.position) \
					or not (Vector2(box.x, box.y) * full).is_equal_approx(part.region.position):
				bad.append(hero)
				break
		if parts.is_empty():
			bad.append(hero)
	check.call(bad.is_empty(), "유닛 시트: 용사 %d명의 칸 크기와 윤곽 빛 자리가 자르기 전과 같다 %s" % [GameDB.classes.size(), ", ".join(bad)])


func _dragon(check: Callable) -> void:
	for path: Array in [[RaidDragon.META, RaidDragon.SHEET], [RaidDragon.ENTRY_META, RaidDragon.ENTRY_SHEET]]:
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path[0]))
		var pages: Array[Texture2D] = []
		for i: int in int(meta["sheets"]):
			pages.append(load(path[1] % i) as Texture2D)
		var total := 0
		for clip: Dictionary in (meta["clips"] as Dictionary).values():
			total = maxi(total, int(clip["first"]) + int(clip["count"]))
		var rects: Array = meta["rects"]
		var ok := rects.size() == total
		var used := {}
		for i: int in rects.size():
			var r: Array = rects[i]
			var full := pages[int(r[0])].get_size()
			var box := Rect2(r[1], r[2], r[3], r[4])
			var cell := RaidDragon._cell(meta, pages, i)
			var back := (Vector2(cell.x, cell.y) + Vector2(float(r[5]) / float(meta["cell"][0]), float(r[6]) / float(meta["cell"][1])) * Vector2(cell.z, cell.w)) * full
			ok = ok and Rect2(Vector2.ZERO, full).encloses(box) and back.distance_to(box.position) < 0.01
			for other: Rect2 in used.get(int(r[0]), []):
				ok = ok and not other.intersects(box)
			used.get_or_add(int(r[0]), []).append(box)
		check.call(ok, "용 시트 %s: 컷 %d장이 겹치지 않고 제자리로 돌아간다" % [str(path[0]).get_file(), total])


static func _parts(frames: SpriteFrames) -> Array[AtlasTexture]:
	var out: Array[AtlasTexture] = []
	for anim: String in frames.get_animation_names():
		for i: int in frames.get_frame_count(anim):
			var part := frames.get_frame_texture(anim, i) as AtlasTexture
			if part != null and part.atlas != null and not out.has(part):
				out.append(part)
	return out


## 잘린 조각이 그림 안에 있고, 여백을 더하면 원래 칸 크기다
static func _whole(part: AtlasTexture) -> bool:
	return Rect2(Vector2.ZERO, part.atlas.get_size()).encloses(part.region) and part.margin.position.x >= 0.0 and part.margin.position.y >= 0.0 \
			and part.region.size.x <= part.get_width() and (part.region.size + part.margin.size).is_equal_approx(part.get_size())
