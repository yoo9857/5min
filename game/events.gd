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
## 등에 단 빛 날개가 바뀌었다 ("" = 떼어 냄, HeroWings.wear)
signal wings_changed(wing_id: String)
## 용사나 무기의 오로라 단계가 올랐다 (AuraSheet)
signal aura_changed
## 용사가 무기를 휘둘러(쏘아) 친 순간 — 그림의 타격 프레임. weapon_type = weapon_types.csv id (소리 atk_<종류>)
signal hero_attacked(weapon_type: String, position: Vector3)
## 온몸으로 베는 용사가 앞발을 구른 순간 (연출용). foot = 디딘 자리, heavy = 콤보의 마무리 일격
signal hero_stomped(foot: Vector3, direction: Vector3, heavy: bool)
signal monster_attacked(monster_id: String, origin: Vector3, target: Vector3)
## 정예 · 보스가 때리려고 팔을 들기 시작했다 (sec 뒤에 닿는다)
signal monster_winding(monster_id: String, unit: Node3D, way: Vector3, sec: float)

## 몬스터가 피해를 입을 때마다 (연출 · 소리용). crit = 타워 치명타
## edge = 상성 배수 (Affinity). 1 보다 크면 약점, 작으면 잘 안 통한 타격
signal monster_hit(position: Vector3, amount: float, crit: bool, edge: float)
## 타워와 기술이 맞은 그림 위의 위치. 피해 숫자의 기준은 계속 발밑이다.
signal monster_impact(contact: Vector3, push: Vector3, hue: Color, crit: bool, force: float)
signal monster_killed(monster_id: String, position: Vector3, gold: int)
## 기술의 속성으로 쓰러져 사라지기 시작했다 (연출용): 재 · 얼음 조각 · 먹물이 그 자리에서 흩어진다
signal monster_fell(fate: StringName, position: Vector3, height: float, push: Vector3)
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
## 타워의 공격 (연출용, game/battle/tower_fx.gd). look = data/config/tower_fx.json 의 모습, weapon = 조립 타워의 무기 id (기본 타워는 ""),
## tip = 포구, goal · at = 노린 · 맞은 자리의 발밑, lift = 맞는 높이, sec = 닿기까지
signal tower_fired(look: String, weapon: String, tip: Vector3, goal: Vector3, target: Node3D, lift: float, sec: float)
signal tower_struck(look: String, weapon: String, tip: Vector3, at: Vector3, lift: float, splash: float, crit: bool)
## 광선이 표적을 비추고 있다 (때릴 때마다). key = 광선 하나의 이름, heat = 같은 적을 오래 비춰 달아오른 정도 0~1
signal tower_shone(key: int, look: String, weapon: String, tip: Vector3, at: Vector3, target: Node3D, lift: float, heat: float)
## 얼음 · 회복 타워가 둘레로 숨결을 내보냈다 · 그 숨결이 유닛에 닿았다
signal tower_breathed(key: int, look: String, tip: Vector3, at: Vector3, radius: float)
signal tower_touched(look: String, tip: Vector3, target: Node3D)
signal boss_spawned(monster_id: String)
signal boss_hp_changed(current: float, maximum: float)
## 시간이 다 됐는데 보스가 살아 있다: 수호석의 빛이 작은 마물을 쓸고 마지막 결전이 이어진다 · 그 보스가 쓰러졌다 (Showdown)
signal showdown_started(monster_id: String)
signal showdown_won
## 이 판의 시작을 서버에 끝내 알리지 못했다 → 기록 · 보상이 남지 않는다 (HttpBackend, 알게 된 때 바로)
signal battle_unrecorded
signal wave_started(label: String)
## 무한 모드: 새 고리가 켜졌다 · 매 프레임 버틴 시간 · 지금 고리 · 다음 고리까지 남은 초
signal ring_started(ring: int)
## 전장의 땅이 울렸다 (연출용): 투석기의 돌이 박힌 자리와 세기 0~1. 가까울수록 화면이 크게 흔들린다 (BattleFx)
signal ground_shook(at: Vector3, force: float)
## 시공의 틈 (NightWatch): 땅이 갈라지기 시작(lead 초 뒤 열림) · 열림(sec 초 동안) · 닫힘(sealed = 문지기를 쓰러뜨렸다). gate = 맵의 봉인 자리
signal rift_stirred(world: Dictionary, gate: String, lead: float)
signal rift_opened(world: Dictionary, gate: String, sec: float)
signal rift_closed(world: Dictionary, gate: String, sealed: bool)
## 틈의 손맛 (소리): 땅에서 하늘로 첫 벼락이 꽂혔다
signal rift_struck(at: Vector3)
## 허공의 유리에 금이 한 번 뻗었다 (share = 몇째 몫 0 ~ 1)
signal rift_cracked(at: Vector3, share: float)
## 문지기가 쓰러져 조각이 한 점으로 빨려 든다
signal rift_drawn(at: Vector3)
## 열리기 직전, 안에서 밀어낸다
signal rift_strained(at: Vector3)
## 문지기가 틈 속의 길을 걸어 다가온다: 한 발 (near = 다가온 몫 0 ~ 1)
signal rift_trod(at: Vector3, near: float)
## 문지기가 틈에서 걸어 나와 땅을 디뎠다
signal rift_guarded(at: Vector3)
## 변이가 밤에 새겨지거나 아물었다 (stacks = 지금 겹친 수)
signal night_scarred(world: Dictionary, stacks: int)
## 밤이 때리는 방식 하나에 익숙해졌다 (NightWard.learn)
signal night_hardened(strike: String, level: int)
signal endless_changed(elapsed_sec: float, ring: int, ring_left_sec: float)
## warnings: [{ id, name: 관문 이름, position: 관문 월드 위치 }], lead_sec: 웨이브 시작까지 남은 초
signal gate_warning(warnings: Array[Dictionary], lead_sec: float)
signal gate_spawned(gate_id: String)


signal gold_changed(gold: int)
signal tower_built(tower_id: String, site_index: int)
signal build_failed(message: String)
