## 팔이 분리된 공격 전용. 어깨·팔꿈치·주먹을 잇는 두 그림의 배치를 로비와 전투에서 공유한다.
class_name HeroArm
extends RefCounted

const LINKS: Array[String] = ["sleeve", "glove"]


## 내려치기 키는 고정한 팔꿈치와 아래팔 각도를 그대로 쓴다. 나머지 키는 역기구학으로 푼다.
## x,y는 어깨, z,w는 바깥쪽을 기준으로 한
## 위팔과 아래팔의 절대각이다. 방향 전환 때 팔꿈치는 아래, 주먹은 위를 지나간다.
static func joint_key(arm: Dictionary, body: Dictionary, target: Dictionary, reverse := false) -> Vector4:
	var socket: Dictionary = target.get("socket", body) if reverse else body
	var origin := EquipPose.vec(socket["shoulder"], Vector2.ZERO)
	if body.has("forearm") and not reverse:
		return Vector4(origin.x, origin.y, 0.0, deg_to_rad(float(body["forearm"])))
	var hand := EquipPose.vec(target["main"], Vector2.ZERO)
	var upper := link_length(arm["sleeve"])
	var lower := link_length(arm["glove"])
	var reach := upper + lower
	var side := -1.0 if bool(body["left"]) != reverse else 1.0
	var span := hand - origin
	span.x = side * maxf(span.x * side, 0.28 * reach)
	span = span.limit_length(reach * 0.99)
	origin = hand - span
	var d := span.length()
	var angle := atan2(span.y, span.x * side)
	var a := angle + acos(clampf((d * d + upper * upper - lower * lower) / (2.0 * d * upper), -1.0, 1.0))
	var b := angle - acos(clampf((d * d + lower * lower - upper * upper) / (2.0 * d * lower), -1.0, 1.0))
	return Vector4(origin.x, origin.y, PI - a if reverse else a, -PI - b if reverse else b)


## 관절각 사이를 보간한 뒤 뼈 길이로 손 위치를 복원한다. 손과 장비는 항상 같은 좌표를 쓴다.
static func articulate(arm: Dictionary, frame: Dictionary, joints: Vector4) -> Dictionary:
	var side := -1.0 if frame["left"] else 1.0
	var origin := Vector2(joints.x, joints.y)
	var elbow := origin + Vector2(side * cos(joints.z), sin(joints.z)) * link_length(arm["sleeve"])
	var hand := elbow + Vector2(side * cos(joints.w), sin(joints.w)) * link_length(arm["glove"])
	frame["shoulder"] = [origin.x, origin.y]
	frame["joints"] = joints
	frame["elbow"] = elbow
	frame["main"] = [hand.x, hand.y]
	return frame


static func solve(arm: Dictionary, frame: Dictionary, size: Vector2, flip: bool) -> Array[Dictionary]:
	if not frame.has("shoulder"):
		return []
	var origin := EquipPose.vec(frame["shoulder"], Vector2.ZERO)
	var hand := EquipPose.vec(frame["main"], Vector2.ZERO)
	var left := bool(frame["left"]) != bool(frame.get("reverse", false))
	var elbow: Vector2 = frame["elbow"]
	if flip:
		origin.x = size.x - origin.x
		elbow.x = size.x - elbow.x
		hand.x = size.x - hand.x
	var back := bool(frame.get("arm_back", false))
	return [_link(arm["sleeve"], origin, elbow, left != flip, -1.5),
			_link(arm["glove"], elbow, hand, left != flip, -1.25 if back else 2.75)]


static func link_length(meta: Dictionary) -> float:
	return float(meta["end"][0]) - float(meta["start"][0])


## 시작 관절을 기준으로 회전한다. 좌향은 x축 회전에 이미 포함되므로 세로로만 뒤집는다.
static func _link(meta: Dictionary, start: Vector2, end: Vector2, mirror: bool, layer: float) -> Dictionary:
	var axis := end - start
	var ratio := maxf(0.01, axis.length() / link_length(meta))
	var offset := EquipPose.vec(meta["size"], Vector2.ZERO) * 0.5 - EquipPose.vec(meta["start"], Vector2.ZERO)
	offset.x *= ratio
	if mirror:
		offset.y = -offset.y
	return { "center": start + offset.rotated(axis.angle()), "angle": axis.angle(),
			"scale": ratio, "flip_v": mirror, "layer": layer }
