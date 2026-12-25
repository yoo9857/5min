## 용사 뼈대(HeroRig)를 재는 영역의 도우미
extends "res://tests/suite.gd"


## 모든 직업에 해당 방향 전용 그림과 손 좌표가 있어야 한다.
func _matches_view(body: AnimatedSprite3D, motion: StringName, direction: Vector2) -> bool:
	return body.animation == HeroRig.dir_anims(motion, direction)["anim"] and not body.flip_h


func _held_point(sprite: Sprite3D, pixel: Vector2) -> Vector2:
	var center := sprite.region_rect.get_center() if sprite.region_enabled else sprite.texture.get_size() * 0.5
	var offset := pixel - center
	var p := sprite.transform * (Vector3(-offset.x if sprite.flip_h else offset.x, offset.y if sprite.flip_v else -offset.y, 0.0) * sprite.pixel_size)
	return Vector2(p.x, p.y)
