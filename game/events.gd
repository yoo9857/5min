## 전역 이벤트 버스 (autoload: Events)
## 모듈끼리 직접 참조하지 않고 신호로만 소통한다 → 한 모듈을 고쳐도 다른 모듈이 깨지지 않는다.
extends Node

# 전투 흐름
signal battle_started(class_id: String)
signal battle_ended(victory: bool, reason: String, summary: Dictionary)
signal time_changed(remaining_sec: float, total_sec: float)

# 마법진
signal circle_hp_changed(current: float, maximum: float)
signal circle_destroyed

# 플레이어
signal player_hp_changed(current: float, maximum: float)
signal player_downed(player: Node)

# 몬스터·웨이브
signal monster_killed(monster_id: String, position: Vector3, xp: int)
signal boss_spawned(monster_id: String)
signal wave_started(label: String)

# 성장
signal xp_changed(current: int, needed: int, level: int)
signal level_up(new_level: int)
