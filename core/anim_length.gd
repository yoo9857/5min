## 프레임 애니메이션 한 바퀴의 길이 (초, speed_scale 1 기준). 용사(전투 · 로비)와 몬스터 · 타워가 함께 쓴다.
extends RefCounted


static func of(frames: SpriteFrames, anim: StringName) -> float:
	if frames == null or not frames.has_animation(anim):
		return 0.0
	var total := 0.0
	for i: int in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / maxf(0.01, frames.get_animation_speed(anim))
