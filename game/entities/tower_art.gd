## 조립형 히어로 타워 그림 (docs/DESIGN_TOWER_CRAFT.md 3장). art/parts/parts.json 의 이음점으로 받침 · 몸체 · 타워 무기 · 룬을 쌓는다.
## 로비 조립 화면(TowerAssembly)과 전투(이 노드)가 같은 layout() 을 쓴다 → 두 곳의 모습이 같다.
## 무기는 8방향: 그림 5방향(s · se · e · ne · n) + 왼쪽 3방향은 좌우 반전. aim() 으로 몬스터 쪽, fire() 로 반동.
## 지을 때 play_build() — 받침 → 몸체 → 무기 → 룬이 차례로 떨어져 쌓인다.
## 몸체는 두 장: 전체(body) + 앞 난간·앞벽만 오린 그림(front, parts.json body.front). 무기를 그 사이에 그린다.
class_name TowerArt
extends Node3D

const PARTS_DIR := "res://art/parts/"
const META_PATH := "res://art/parts/parts.json"
const SLOTS: Array[String] = ["base", "body", "weapon", "rune"]
## 그리는 순서: 무기 받침대가 몸체의 앞 난간(front) 뒤에 앉아 성벽 안에 들어간 것처럼 보이게
const LAYERS: Array[String] = ["base", "body", "weapon", "front", "rune"]
## 8방향(동쪽부터 시계방향: 동 · 남동 · 남 · 남서 · 서 · 북서 · 북 · 북동) → [그림 칸(s=0 se=1 e=2 ne=3 n=4), 좌우 반전]
const DIR_FRAMES := [[2, false], [1, false], [0, false], [1, true], [2, true], [3, true], [4, false], [3, false]]
const SOUTH := 2
## 층마다 카메라 쪽으로 더 당기는 거리 (같은 평면 깜빡임 방지 + 룬이 맨 앞)
const LAYER_PULL := 0.035
const PART_SHADER := preload("res://game/entities/tower_part.gdshader")
const UNDER_SHADER := preload("res://game/entities/tower_part_under.gdshader")
const VEIL_SHADER := preload("res://game/entities/tower_part_veil.gdshader")
const RECOIL_PX := 16.0
const RECOIL_SEC := 0.1
const RUNE_BOB_PX := 7.0
const RUNE_BOB_SPEED := 2.2
const DROP_PX := 320.0
const DROP_SEC := 0.24
const DROP_STAGGER := 0.13
const SQUASH := Vector2(1.16, 0.84)

static var _meta: Dictionary = {}
static var _meta_loaded := false

var pull := 0.0
var _pulled_from := Vector3.INF
var _pulled_by := 0.0
var _layers: Dictionary = {}
var _rest: Dictionary = {}
var _equipped: Dictionary = {}
var _dir := SOUTH
## 무기 방향 그림 (frame 번호 → 그림). 지을 때 모두 읽어 붙들어 둔다 — 방향이 바뀔 때마다 읽으면 놓았던 그림을 디스크에서 다시 읽어
## 멈칫한다 (특별 타워 첫 발포 +10ms, docs/PERFORMANCE.md)
var _weapon_frames: Dictionary = {}
var _recoil_t := 0.0
var _t := 0.0


static func meta() -> Dictionary:
	if not _meta_loaded:
		_meta_loaded = true
		var data: Variant = JsonIO.read(META_PATH)["data"] if FileAccess.file_exists(META_PATH) else null
		_meta = data if data is Dictionary else {}
	return _meta


## 부품 그림이 바뀌었을 때 (개발용 자동 갱신)
static func clear_cache() -> void:
	_meta_loaded = false


## 그 부품의 그림 · 이음점을 가진 id: tower_parts 의 art 가 있으면 그것(그림을 빌려 씀), 없으면 자기 id
static func art_id(part_id: String) -> String:
	var part: Variant = GameDB.tower_parts.get(part_id)
	var borrowed := str((part as Dictionary).get("art", "")) if part is Dictionary else ""
	return borrowed if borrowed != "" else part_id


static func _art_ids(equipped: Dictionary) -> Dictionary:
	var out := {}
	for slot: String in equipped:
		out[slot] = art_id(str(equipped[slot]))
	return out


## 조립 위치: 각 부위 그림 바닥(룬은 중심)의 높이, 받침 바닥에서 위로 픽셀. 부품이나 이음점이 없으면 빈 사전.
static func layout(equipped: Dictionary) -> Dictionary:
	var m := meta()
	equipped = _art_ids(equipped)
	for slot: String in SLOTS:
		if not m.has(str(equipped.get(slot, ""))):
			return {}
	var base: Dictionary = m[equipped["base"]]
	var body: Dictionary = m[equipped["body"]]
	var weapon: Dictionary = m[equipped["weapon"]]
	var y_body := float(base["top"]) - float(body["sit"])
	return {
		"base": 0.0, "body": y_body,
		"weapon": y_body + float(body["top"]) - float(weapon["sit"]),
		"rune": y_body + float(body["rune"]),
	}


## 무기 꼭대기까지의 전체 높이 (픽셀)
static func total_height(equipped: Dictionary) -> float:
	var lay := layout(equipped)
	if lay.is_empty():
		return 0.0
	var sizes: Array = (meta()[art_id(str(equipped["weapon"]))] as Dictionary).get("sizes", [[0, 0]])
	var tallest := 0.0
	for sz: Variant in sizes:
		tallest = maxf(tallest, float(sz[1]))
	return float(lay["weapon"]) + tallest


## 부품 그림 (무기는 frame = 방향 칸)
static func texture(part_id: String, frame: int = 0) -> Texture2D:
	var path := texture_path(part_id, frame)
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null


## 부품 하나가 쓰는 그림 모두 (출전하는 로딩 화면이 미리 읽는다, arrival_cache.gd)
static func pictures(part_id: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for file: Variant in (meta().get(art_id(part_id), {}) as Dictionary).get("files", []):
		out.append(PARTS_DIR + str(file))
	if front_path(part_id) != "":
		out.append(front_path(part_id))
	return out


static func texture_path(part_id: String, frame: int = 0) -> String:
	var files: Array = (meta().get(art_id(part_id), {}) as Dictionary).get("files", [])
	return "" if files.is_empty() else PARTS_DIR + str(files[clampi(frame, 0, files.size() - 1)])


## 부품 그림에서 기둥 가운데(center_x)가 그림 가운데에서 얼마나 떨어져 있나 (픽셀). 장식이 한쪽으로 튀어나와도 탑 축을 맞춘다.
static func center_offset(part_id: String) -> float:
	var entry: Dictionary = meta().get(art_id(part_id), {})
	var sz: Array = entry.get("size", [0, 0])
	return float(sz[0]) * 0.5 - float(entry.get("center_x", float(sz[0]) * 0.5))


## 몸체의 앞 난간 그림 (없으면 null — 그러면 무기가 몸체 위에 그냥 얹힌다)
static func front_texture(body_id: String) -> Texture2D:
	var path := front_path(body_id)
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null


static func front_path(body_id: String) -> String:
	var file := str((meta().get(art_id(body_id), {}) as Dictionary).get("front", ""))
	return PARTS_DIR + file if file != "" else ""


## 무기 그림에서 회전축(받침대 가운데)이 그림 가운데에서 얼마나 떨어져 있나 (픽셀, 반전 반영)
static func mount_offset(part_id: String, frame: int, flipped: bool) -> float:
	var entry: Dictionary = meta().get(art_id(part_id), {})
	var sizes: Array = entry.get("sizes", [])
	var mounts: Array = entry.get("mount_x", [])
	if frame >= sizes.size() or frame >= mounts.size():
		return 0.0
	var off := float(sizes[frame][0]) * 0.5 - float(mounts[frame])
	return -off if flipped else off


## 월드 방향(xz) → 8방향 번호 (0 동, 2 남 = 화면 아래, 4 서, 6 북 = 화면 위)
static func dir_index(world_dir: Vector3) -> int:
	if Vector2(world_dir.x, world_dir.z).length() < 0.001:
		return SOUTH
	return posmod(roundi(atan2(world_dir.z, world_dir.x) / (PI / 4.0)), 8)


## canopy = 수호 나무 뒤에 세웠으면 그 나무 (MagicCircle.canopy_in_front), 아니면 0
func build(equipped: Dictionary, world_height: float, canopy := Vector4.ZERO) -> bool:
	var total := total_height(equipped)
	if total <= 0.0:
		return false
	_equipped = equipped.duplicate()
	_weapon_frames.clear()
	for pair: Array in DIR_FRAMES:
		var f := int(pair[0])
		if not _weapon_frames.has(f):
			_weapon_frames[f] = texture(str(equipped["weapon"]), f)
	var pixel := world_height / total
	var lay := layout(equipped)
	var grade := SpriteVisual.world_grade()
	for slot: String in LAYERS:
		var s := Sprite3D.new()
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.material_override = _material(slot, world_height, canopy)
		s.pixel_size = pixel
		s.modulate = grade
		add_child(s)
		_layers[slot] = s
		_pulled_from = Vector3.INF
	for slot: String in ["base", "body", "front", "rune"]:
		var s: Sprite3D = _layers[slot]
		_paint(s, front_texture(str(equipped["body"])) if slot == "front" else texture(str(equipped[slot])))
		var h := float(s.texture.get_height()) if s.texture != null else 0.0
		var y := float(lay["body" if slot == "front" else slot]) + (0.0 if slot == "rune" else h * 0.5)
		_rest[slot] = Vector2(center_offset(str(equipped["body" if slot == "front" else slot])), y)
		s.offset = _rest[slot]
	_rest["weapon_y"] = float(lay["weapon"])
	_apply_weapon()
	return true


## 부품 한 장의 재질: 본 그리기 → 아래 그리기 → 덮개 (기본 타워 TowerFireFx 와 같은 차례, tower_body.gdshaderinc).
## 덮개는 앞 부품부터 그린다: 앞 부품이 깊이를 쓰면 겹친 뒤 부품은 버려져, 뒤에 선 용사 위에 한 겹만 덮인다
static func _material(slot: String, world_height: float, canopy: Vector4) -> ShaderMaterial:
	var rear := canopy.w > 0.0
	var part := ShaderMaterial.new()
	part.shader = PART_SHADER
	part.render_priority = Visuals.REAR_TOWER_PRIORITY if rear else 0
	var under := ShaderMaterial.new()
	under.shader = UNDER_SHADER
	under.render_priority = Visuals.REAR_TOWER_PRIORITY if rear else Visuals.HERO_UNDER_PRIORITY
	var veil := ShaderMaterial.new()
	veil.shader = VEIL_SHADER
	var last := LAYERS.size() - 1
	veil.render_priority = Visuals.HERO_VEIL_PRIORITY + last - LAYERS.find(slot) - (LAYERS.size() if rear else 0)
	veil.set_shader_parameter("canopy", canopy)
	under.next_pass = veil
	part.next_pass = under
	for mat: ShaderMaterial in [part, under, veil]:
		mat.set_shader_parameter("height", world_height)
	return part


## 그림을 바꾼다: 판 크기는 Sprite3D 가, 칠은 세 재질이 쓴다
static func _paint(s: Sprite3D, tex: Texture2D) -> void:
	if s.texture == tex:
		return
	s.texture = tex
	var mat := s.material_override
	while mat != null:
		(mat as ShaderMaterial).set_shader_parameter("sprite_tex", tex)
		mat = mat.next_pass


func aim(world_dir: Vector3) -> void:
	var d := dir_index(world_dir)
	if d != _dir:
		_dir = d
		_apply_weapon()


func facing() -> int:
	return _dir


func fire() -> void:
	_recoil_t = RECOIL_SEC


## 무기가 겨눈 쪽 끝의 자리 (발밑 기준, 화면 평면의 월드 길이)
func muzzle() -> Vector2:
	var s: Sprite3D = _layers.get("weapon")
	if s == null or s.texture == null:
		return Vector2.ZERO
	var a := float(_dir) * PI / 4.0
	var half := s.texture.get_size() * 0.5
	return ((_rest["weapon"] as Vector2) + Vector2(cos(a) * half.x * 0.84, -sin(a) * half.y * 0.6)) * s.pixel_size


## 지을 때: 받침 → 몸체 → 무기 → 룬이 위에서 떨어져 쿵 하고 끼워진다
func play_build() -> void:
	for i: int in LAYERS.size():
		var s: Sprite3D = _layers[LAYERS[i]]
		var rest: Vector2 = s.offset
		s.offset = rest + Vector2(0, DROP_PX)
		s.modulate.a = 0.0
		s.scale = Vector3.ONE
		var tw := create_tween()
		tw.tween_interval(DROP_STAGGER * _drop_order(LAYERS[i]))
		tw.tween_property(s, "modulate:a", 1.0, DROP_SEC * 0.4)
		tw.parallel().tween_property(s, "offset", rest, DROP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(s, "scale", Vector3(SQUASH.x, SQUASH.y, 1.0), 0.06)
		tw.tween_property(s, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## 앞 난간은 몸체와 같이 떨어진다
static func _drop_order(layer: String) -> int:
	return SLOTS.find("body" if layer == "front" else layer)


func _apply_weapon() -> void:
	var s: Sprite3D = _layers.get("weapon")
	if s == null:
		return
	var frame: int = DIR_FRAMES[_dir][0]
	var flipped: bool = DIR_FRAMES[_dir][1]
	_paint(s, _weapon_frames[frame] if _weapon_frames.has(frame) else texture(str(_equipped["weapon"]), frame))
	s.flip_h = flipped
	var h := float(s.texture.get_height()) if s.texture != null else 0.0
	_rest["weapon"] = Vector2(mount_offset(str(_equipped["weapon"]), frame, flipped), float(_rest["weapon_y"]) + h * 0.5)
	s.offset = _rest["weapon"]


func _process(delta: float) -> void:
	_t += delta
	var rune: Sprite3D = _layers.get("rune")
	if rune != null and _rest.has("rune"):
		rune.offset.y = (_rest["rune"] as Vector2).y + sin(_t * RUNE_BOB_SPEED) * RUNE_BOB_PX
	var weapon: Sprite3D = _layers.get("weapon")
	if weapon != null and _rest.has("weapon") and _recoil_t > 0.0:
		_recoil_t = maxf(0.0, _recoil_t - delta)
		var a := float(_dir) * PI / 4.0
		var back := -Vector2(cos(a), -sin(a)) * RECOIL_PX * (_recoil_t / RECOIL_SEC)
		weapon.offset = (_rest["weapon"] as Vector2) + back
	_pull_layers()


func _pull_layers() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_inside_tree():
		return
	var away := cam.global_position - global_position
	if pull == _pulled_by and away.distance_squared_to(_pulled_from) < SpriteVisual.PULL_STEP * SpriteVisual.PULL_STEP:
		return
	_pulled_from = away
	_pulled_by = pull
	var to_cam := away.normalized()
	for i: int in LAYERS.size():
		var s: Sprite3D = _layers.get(LAYERS[i])
		if s != null:
			s.position = to_cam * (pull + LAYER_PULL * i)
