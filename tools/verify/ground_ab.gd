## 바닥 셰이더 A/B: 같은 전투 같은 프레임을 기준 셰이더 파일(예: 고치기 전 사본)과 지금 바닥 셰이더로 찍어 비교한다.
## 셰이더를 가볍게 고칠 때 모양이 그대로인지 숫자(평균 색 차이 · 6% 넘게 달라진 점 비율)와 그림(a · b · diff)으로 보고,
## 카메라를 조금 움직였을 때 바닥이 얼마나 자글거리는지(shimmer: 움직이기 전후 밝기 차이의 평균)도 둘 다 잰다.
##   godot --path . --resolution 720x1280 res://tools/verify/ground_ab.tscn -- <기준.gdshader 절대 경로> <결과 폴더> [직업] [스테이지 id] [--focus=x,z | --focus=stamp:<칸>]
## --focus: 카메라 초점을 월드 x,z 에 (stamp:2 = 그 칸 번호의 첫 스탬프 자리, 예: 동굴). 바닥이 조각마다 다른 셰이더 사본을 써도
## 모두 기준 하나로 바꿔 찍고 원래대로 돌려놓는다. diff.png: 회색 = 같음, 밝음/어두움 = 지금 쪽이 밝음/어두움 (차이 × 4). docs/PERFORMANCE.md
extends Node

const NUDGE := Vector3(0.037, 0.0, 0.023)

var battle: Battle
var root: Window


func _ready() -> void:
	root = get_tree().root
	_run.call_deferred()


func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args: Array[String] = []
	var focus := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--focus="):
			focus = a.get_slice("=", 1)
		else:
			args.append(a)
	var ref_path := args[0]
	var out := args[1]
	DirAccess.make_dir_recursive_absolute(out)
	Profile.unlock_all = true
	Profile.open("user://verify_ab.json")
	battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": args[2] if args.size() > 2 else "mage", "stage_id": args[3] if args.size() > 3 else "" })
	root.add_child(battle)
	for i: int in 90:
		await get_tree().process_frame
	get_tree().paused = true
	var mats: Array[ShaderMaterial] = []
	var own: Array[Shader] = []
	for n: Node in battle.find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).material_override as ShaderMaterial
		if m != null and m.shader != null and _is_ground(m.shader) and not mats.has(m):
			mats.append(m)
			own.append(m.shader)
	if focus != "":
		_aim(focus, mats[0])
	var ref := Shader.new()
	ref.code = FileAccess.get_file_as_string(ref_path)
	var live := await _shots(out + "/b_live")
	for m: ShaderMaterial in mats:
		m.shader = ref
	var refd := await _shots(out + "/a_reference")
	for i: int in mats.size():
		mats[i].shader = own[i]
	var a: Image = refd["image"]
	var b: Image = live["image"]
	var w := a.get_width()
	var h := a.get_height()
	var diff := Image.create(w, h, false, Image.FORMAT_RGB8)
	var sum := Vector3.ZERO
	var sum_a := Vector3.ZERO
	var sum_b := Vector3.ZERO
	var big := 0
	var n := 0
	for y: int in range(int(h * 0.12), int(h * 0.86), 2):
		for x: int in range(0, w, 2):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var d := Vector3(cb.r - ca.r, cb.g - ca.g, cb.b - ca.b)
			sum += d
			sum_a += Vector3(ca.r, ca.g, ca.b)
			sum_b += Vector3(cb.r, cb.g, cb.b)
			var m := maxf(absf(d.x), maxf(absf(d.y), absf(d.z)))
			if m > 0.06:
				big += 1
			n += 1
			diff.set_pixel(x, y, Color(clampf(0.5 + d.x * 4.0, 0, 1), clampf(0.5 + d.y * 4.0, 0, 1), clampf(0.5 + d.z * 4.0, 0, 1)))
	diff.save_png(out + "/diff.png")
	print("AB mean ref ", sum_a / n, " live ", sum_b / n, " mean diff ", sum / n, " pixels >6%: ", snappedf(100.0 * big / n, 0.1), "%")
	print("AB shimmer ref %.4f live %.4f (카메라를 조금 움직였을 때 밝기 변화 평균, 클수록 자글거림)" % [float(refd["shimmer"]), float(live["shimmer"])])
	get_tree().quit()


static func _is_ground(shader: Shader) -> bool:
	return shader.resource_path.ends_with("ground.gdshader") or str(shader.get_meta(&"source", "")).ends_with("ground.gdshader")


## 카메라 초점을 옮긴다: "x,z" 또는 "stamp:<칸>" (바닥 재질의 stamps 에서 w 가 그 칸인 첫 자리)
func _aim(focus: String, mat: ShaderMaterial) -> void:
	var at := Vector2.ZERO
	if focus.begins_with("stamp:"):
		var slot := focus.get_slice(":", 1).to_int()
		var spots: Variant = mat.get_shader_parameter("stamps")
		if spots is PackedVector4Array:
			for s: Vector4 in spots:
				if int(s.w) == slot and s.y > 0.0:
					at = Vector2(s.x, s.z)
					break
	else:
		at = Vector2(focus.get_slice(",", 0).to_float(), focus.get_slice(",", 1).to_float())
	battle._cam.position = Vector3(at.x, 0.0, at.y) + battle._cam_offset
	print("AB focus ", at)


## 지금 자리에서 한 장, 카메라를 NUDGE 만큼 옮겨 한 장 → 두 장의 밝기 차이 평균(자글거림)과 첫 장
func _shots(prefix: String) -> Dictionary:
	for i: int in 40:
		await get_tree().process_frame
	var still := root.get_texture().get_image()
	battle._cam.position += NUDGE
	for i: int in 3:
		await get_tree().process_frame
	var moved := root.get_texture().get_image()
	battle._cam.position -= NUDGE
	still.save_png(prefix + ".png")
	var total := 0.0
	var n := 0
	var h := still.get_height()
	for y: int in range(int(h * 0.12), int(h * 0.86), 2):
		for x: int in range(0, still.get_width(), 2):
			total += absf(still.get_pixel(x, y).get_luminance() - moved.get_pixel(x, y).get_luminance())
			n += 1
	return { "image": still, "shimmer": total / maxf(1.0, n) }
