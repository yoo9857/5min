## 촬영 장면을 queue_free()한 뒤에 호출한다. 마지막 프레임의 효과음이 남은 채 종료하지 않도록 한다.
extends RefCounted


static func drain(tree: SceneTree) -> void:
	if Sfx.music != null:
		Sfx.music.stop_now()
	await tree.process_frame
	for sound: String in Sfx.played:
		Sfx.stop(sound)
	## 장면 정리나 PNG 저장에 걸린 직전 프레임의 시간은 오디오 정리 시간에 포함하지 않는다.
	## 저속 렌더에서도 메인 루프가 돌고 고정 FPS 촬영에서도 오디오 스레드에 실제 시간이 주어져야 한다.
	var deadline := Time.get_ticks_msec() + 150
	var last_frame := Engine.get_process_frames() + 3
	while Time.get_ticks_msec() < deadline or Engine.get_process_frames() < last_frame:
		await tree.process_frame
