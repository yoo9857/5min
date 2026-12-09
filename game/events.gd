## 전역 이벤트 버스 (autoload: Events)
## 모듈끼리 직접 참조하지 않고 신호로만 소통한다 → 한 모듈을 고쳐도 다른 모듈이 깨지지 않는다.
extends Node

signal battle_ended(victory: bool, reason: String, summary: Dictionary)
signal time_changed(remaining_sec: float, total_sec: float)

signal circle_hp_changed(current: float, maximum: float)
signal circle_destroyed

signal player_hp_changed(current: float, maximum: float)
signal player_downed(player: Node)

signal monster_killed(monster_id: String, position: Vector3, xp: int, gold: int)
signal boss_spawned(monster_id: String)
signal wave_started(label: String)

signal xp_changed(current: int, needed: int, level: int)
signal level_up(new_level: int)

signal gold_changed(gold: int)
signal tower_built(tower_id: String, site_index: int)
signal build_failed(message: String)
