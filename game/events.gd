## 전역 이벤트 버스 (autoload: Events)
## 모듈끼리 직접 참조하지 않고 신호로만 소통한다 → 한 모듈을 고쳐도 다른 모듈이 깨지지 않는다.
extends Node

signal battle_ended(victory: bool, reason: String, summary: Dictionary)
signal time_changed(remaining_sec: float, total_sec: float)

signal circle_hp_changed(current: float, maximum: float)
signal circle_destroyed

signal player_hp_changed(current: float, maximum: float)
## 무적 판정을 통과한 실제 피격만 연출한다. push는 공격자에게서 멀어지는 방향. hero 는 Player —
## 여기서 클래스 이름으로 적지 않는다: 자동 로드가 Player 를 부르면 게임 전체 그림 · 셰이더가 첫 화면 전에 줄줄이 읽혀 실행 직후 6초 넘게 멈춘다
signal player_hurt(hero: Node3D, loss: float, push: Vector3)
signal player_downed(player: Node)
## 용사가 전투에 나왔다 (Player.setup). class_id = classes.csv id — 그 용사의 목소리 vo_<줄>_<id>
signal hero_spawned(class_id: String)
## 용사가 무기를 휘둘러(쏘아) 친 순간 — 그림의 타격 프레임. weapon_type = weapon_types.csv id (소리 atk_<종류>)
signal hero_attacked(weapon_type: String, position: Vector3)
signal monster_attacked(monster_id: String, origin: Vector3, target: Vector3)

## 몬스터가 피해를 입을 때마다 (연출 · 소리용). crit = 타워 치명타
signal monster_hit(position: Vector3, amount: float, crit: bool)
## 타워와 기술이 맞은 그림 위의 위치. 피해 숫자의 기준은 계속 발밑이다.
signal monster_impact(contact: Vector3, push: Vector3, hue: Color, crit: bool, force: float)
signal monster_killed(monster_id: String, position: Vector3, gold: int)
## 자동 스킬이 곧 터진다 (연출용): lead 초 동안 용사 발밑에 마법진이 써진다
signal hero_skill_charging(skill_id: String, lead: float)
## 용사 · 무기의 자동 스킬이 터졌다 (SkillRunner → BattleFx)
signal hero_skill_fired(skill_id: String, position: Vector3, radius: float)
## 여러 번 나눠 때리는 스킬의 둘째 타격부터, 그리고 늦게 떨어지는 첫 타격 (balance hero_skills.pulses). main = 그 스킬의 결정타
signal hero_skill_pulsed(skill_id: String, position: Vector3, radius: float, main: bool)
## 둘레 사격 스킬이 쏘기 시작했다 (연출용). count 발을 gap 초 간격으로 돌려 쏘고, 탄은 speed 로 reach 까지 간다
signal hero_volley_fired(skill_id: String, origin: Vector3, count: int, gap: float, speed: float, reach: float)
## 기본 공격 콤보의 마무리 일격이 나갔다 (연출용). from = 무기 끝, to = 노린 자리, sec = 닿기까지, melee = 근접 무기
signal hero_finisher_fired(from: Vector3, to: Vector3, sec: float, hue: Color, melee: bool)
## 용사의 탄(기본 공격 · 둘레 사격)이 적에게 닿았다 (연출용). direction = 날아간 방향, hue = 무기 빛, power > 1 = 콤보의 마무리 일격
signal hero_blow_landed(contact: Vector3, direction: Vector3, hue: Color, power: float, tip: Vector3)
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
