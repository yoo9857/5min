## 팔이 분리된 공격 전용. 어깨·팔꿈치·주먹을 잇는 두 그림의 배치를 로비와 전투에서 공유한다.
class_name HeroArm
extends RefCounted

const LINKS: Array[String] = ["sleeve", "glove"]


static func solve(arm: Dictionary, frame: Dictionary, size: Vector2, flip: bool) -> Array[Dictionary]:
	if not frame.has("shoulder"):
		return []
	var origin := EquipPose.vec(frame["shoulder"], Vector2.ZERO)
	var hand := EquipPose.vec(frame["main"], Vector2.ZERO)
	var upper := _length(arm["sleeve"])
	var lower := _length(arm["glove"])
	var reach := upper + lower
	var left := bool(frame["left"])
	var side := -1.0 if left else 1.0
	origin.x = hand.x - side * maxf((hand.x - origin.x) * side, reach * 0.24)
	var limit := size.x * 0.5 - side * reach * 0.48
	origin.x = side * maxf(side * limit, side * origin.x)
	var across := maxf(0.0, (hand.x - limit) * side)
	origin.y = minf(origin.y, hand.y - 0.33 * reach + across)
	var span := hand - origin
	if span.length() > reach * 1.04:
		origin = hand - span.limit_length(reach * 1.04)
		span = hand - origin
	var axis := span.normalized()
	var bend := Vector2(-axis.y, axis.x) * side
	var flex := sqrt(maxf(0.0, 1.0 - span.length_squared() / (reach * reach)))
	var elbow := origin + span * (upper / reach) + bend * (lower * 0.8 * flex)
	if flip:
		origin.x = size.x - origin.x
		elbow.x = size.x - elbow.x
		hand.x = size.x - hand.x
	var back := bool(frame.get("arm_back", false))
	var sleeve_back := back or frame.has("cast") or frame.has("slash")
	return [_link(arm["sleeve"], origin, elbow, left != flip, -1.5 if sleeve_back else 0.75),
			_link(arm["glove"], elbow, hand, left != flip, -1.25 if back else 2.75)]


static func _length(meta: Dictionary) -> float:
	return float(meta["end"][0]) - float(meta["start"][0])


## 시작 관절을 기준으로 회전한다. 좌향은 x축 회전에 이미 포함되므로 세로로만 뒤집는다.
static func _link(meta: Dictionary, start: Vector2, end: Vector2, mirror: bool, layer: float) -> Dictionary:
	var axis := end - start
	var ratio := maxf(0.01, axis.length() / _length(meta))
	var offset := EquipPose.vec(meta["size"], Vector2.ZERO) * 0.5 - EquipPose.vec(meta["start"], Vector2.ZERO)
	offset.x *= ratio
	if mirror:
		offset.y = -offset.y
	return { "center": start + offset.rotated(axis.angle()), "angle": axis.angle(),
			"scale": ratio, "flip_v": mirror, "layer": layer }
