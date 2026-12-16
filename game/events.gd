## 전역 이벤트 버스 (autoload: Events)
## 모듈끼리 직접 참조하지 않고 신호로만 소통한다 → 한 모듈을 고쳐도 다른 모듈이 깨지지 않는다.
extends Node

signal battle_ended(victory: bool, reason: String, summary: Dictionary)
signal time_changed(remaining_sec: float, total_sec: float)

signal circle_hp_changed(current: float, maximum: float)
signal circle_destroyed

signal player_hp_changed(current: float, maximum: float)
signal player_downed(player: Node)
## 용사가 전투에 나왔다 (Player.setup). class_id = classes.csv id — 그 용사의 목소리 vo_<줄>_<id>
signal hero_spawned(class_id: String)
## 용사가 무기를 휘둘러(쏘아) 친 순간 — 그림의 타격 프레임. weapon_type = weapon_types.csv id (소리 atk_<종류>)
signal hero_attacked(weapon_type: String, position: Vector3)
signal monster_attacked(monster_id: String, origin: Vector3, target: Vector3)

## 몬스터가 피해를 입을 때마다 (연출 · 소리용). crit = 타워 치명타
signal monster_hit(position: Vector3, amount: float, crit: bool)
signal monster_killed(monster_id: String, position: Vector3, gold: int)
## 용사 · 무기의 자동 스킬이 터졌다 (SkillRunner → BattleFx)
signal hero_skill_fired(skill_id: String, position: Vector3, radius: float)
signal boss_spawned(monster_id: String)
signal boss_hp_changed(current: float, maximum: float)
signal wave_started(label: String)
## 무한 모드: 새 고리가 켜졌다 · 매 프레임 버틴 시간 · 지금 고리 · 다음 고리까지 남은 초
signal ring_started(ring: int)
signal endless_changed(elapsed_sec: float, ring: int, ring_left_sec: float)
## warnings: [{ id, name: 관문 이름, position: 관문 월드 위치 }], lead_sec: 웨이브 시작까지 남은 초
signal gate_warning(warnings: Array[Dictionary], lead_sec: float)
signal gate_spawned(gate_id: String)


signal gold_changed(gold: int)
signal tower_built(tower_id: String, site_index: int)
signal build_failed(message: String)
