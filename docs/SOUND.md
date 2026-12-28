# 소리 · 목소리 · 음악: 「온빛 소리」

《5분만 버텨!》의 소리 전부를 한곳에 모은 문서다: 규칙, 지금 게임에 든 것, 게임에서 나는 방식, 만들고 고르는 도구, 검사, 사용자가 귀로 정한 것, 비용, 남은 일.
그림이 "손으로 그린 동화책 · 돌과 양피지 · 따뜻한 금빛"이듯, 소리도 한 사람이 만든 것처럼 들려야 한다. 모두 ElevenLabs 로 만들었다 (몬스터 공격 소리 5개만 합성음).

| 무엇 | 목록 · 설정 | 지시문 | 도구 | 파일 |
|---|---|---|---|---|
| 효과음 | `data/config/sfx.json` | `art/audio/sfx_prompts.json` | `tools/audio/gen_sfx_eleven.py` | `art/audio/sfx/<이름>.wav` (`_2` · `_3` = 번갈아 트는 후보) |
| 용사 목소리 | `sfx.json` 의 `vo_*` | `art/audio/voice_prompts.json` | `tools/audio/gen_voice_eleven.py` | `art/audio/sfx/vo_<줄>_<용사>.wav` |
| 배경음악 · 출전 팡파르 | `data/config/music.json` (팡파르는 `sfx.json` 의 `sortie`) | `art/audio/music_prompts.json` | `tools/audio/gen_music_eleven.py` | `art/audio/music/<곡>.ogg`, `art/audio/sfx/sortie.wav` |

원본(생성된 그대로)은 `art/audio/raw/` (`.gdignore`, 지우지 않는다 — 고르기만 바꿔 다시 다듬는다). 트는 곳은 `game/audio/sfx.gd` (`Sfx`) 와 그 안의 `game/audio/music_player.gd` (`Sfx.music`).

## 0. 지금 게임에 든 것 (2026-12-16)

| 묶음 | 수 | 이름 |
|---|---|---|
| 기본 효과음 | 26 | hit · crit · kill · hurt · circle_hit · build · deny · click · supply · warn · boss · win · lose · heal_chime · arrow_whoosh · cannon_fire · ice_pulse · laser_beam · gacha_charge · gacha_burst · gacha_card · gacha_rare · gacha_seal · gacha_legend · `cast_magic` (마법 시전음) · `sortie` (출전 팡파르) |
| 책 화면 | 6 | page_turn(책장 넘김) · page_pick(카드 톡) · paper_open(종이 폄) · ink_bloom(물감 번짐) · pen_tick(펜촉) · seal_stamp(봉인 도장) — 2026-12-24, 새로 만들지 않고 있던 원본에서 잘랐다 (`python tools/audio/cut_book_sfx.py`, 크레딧 0) |
| 소환의 긴장 | 6 | gacha_beat(심장: 한 번 뛰는 소리를 0.17초 사이로 두 번, 낮게 틀면 암전의 울림) · gacha_chain(사슬 끊김) · gacha_rise(빛깔이 오름) · gacha_hush(암전) · gacha_crack(금) · gacha_tense(떨림) — ElevenLabs, 2026-12-23. 트는 시각은 `summon_plan.gd` |
| 무기 휘두름 | 7 | `atk_<weapon_types id>`: sword · axe · spear · hammer · dagger · staff · wand |
| 몬스터 처치 | 20 | `kill_<겉모습>` — 겉모습마다 하나 (없으면 공통 `kill`) |
| 스킬 | 19 + 12 | `skill_<skills id>` (자동 스킬마다, 쓰는 순간) + `land_<skills id>` (결정타가 닿는 순간. 여러 번 때리는 기술 12개, ElevenLabs, 2026-12-23) |
| 몬스터 공격 | 20 + 3 | `foe_<겉모습>` — 겉모습 20종(`data/config/foe_fx.json` 의 strikes)마다 하나. 보스 셋은 팔을 들 때 `rise_<겉모습>` 도 난다 (ElevenLabs, 2026-12-23) |
| 조립 타워 | 7 + 7 | `tower_<속성>` 쏘는 소리 · `burst_<속성>` 터지는 소리 (ElevenLabs, 2026-12-23) |
| 용사 목소리 | 36 | `vo_skill_*` · `vo_hurt_*` · `vo_down_*` × 12명 |
| 배경음악 | 10 | 로비 `lobby_f` · 숲 전투 `battle_f` `battle_g` · 겨울 전투 `winter_c` `winter_d` · 보스 `boss_b` `frost_boss_b` `boss`(무한 모드) `raid_b`(레이드) · 승리 `victory` |

| 곡 | 어디서 | 조 · 빠르기 | 악기 · 느낌 | 반복 |
|---|---|---|---|---|
| `lobby` | 로비 | F 장조 108 | 마림바 · 유리 첼레스타 · 피치카토 · 부드러운 금관, 밝은 행진 | 16마디 35.5초 |
| `battle_f` | 보통 전투 | D 단조 126 | 현악 반복 음형 · 나무 북 · 마림바 · 하프 · 낮은 피아노 (금관 · 높은 목관 없음), 리듬 중심의 긴장 | 34마디 64.8초 |
| `boss` | 무한 모드의 보스 | D 단조 124 | 몰아치는 낮은 현악 · 나무 북 · 호른, 웅장 | 34마디 65.8초 |
| `battle_g` | 숲 전투 둘째 곡 (판마다 번갈아) | D 단조 120 | 통나무 북 · 낮은 피치카토 · 짧은 비올라, 숲의 추격 | 24마디 48.0초 |
| `boss_b` | 숲의 보스 | D 단조 118 | 발걸음처럼 무거운 하프타임 큰북 · 돌 부딪는 저음 · 낮은 호른 | 24마디 48.9초 |
| `raid_b` | 잿불룡 레이드 | D 단조 132 | 달리는 저음 현악 · 큰북 합주 · 네 음 호른 · 청동 종 | 24마디 43.6초 |
| `victory` | 이긴 뒤 보상 화면 (`victory_delay_sec` 뒤) | F 장조 96 | 하프 · 피아노 · 첼레스타, 낮고 따뜻하게 | 16마디 40.0초 |
| `sortie` (효과음) | 출전 버튼 | D 단조 120 | 트럼펫 두 대의 부름 → 2.2초에 마무리 화음 | 3.6초 한 번 |

**2026-12-19 바뀐 것** (사용자가 귀로 고름): 하루 동안 Suno 시험곡(로비 · 겨울 전투 둘 · 서리 골렘)을 넣어 봤다가 게임 안에서 '어울리지 않는다' → 사용자: "일레븐랩스로, 심플하고 집중, 몰입감 있게".
지금 게임 곡: 로비 `lobby_f` (F 장조 92, 펠트 피아노 · 첼레스타 · 현악 패드 · 피치카토, 한 동기 반복), 겨울 챕터(얼어붙은 고개) 전투는 `music.json` `chapters.pass` = `winter_c` (126, 스타카토 현악 · 낮은 피아노 · 타이코)
· `winter_d` (132, 하프 · 스피카토 · 프레임 드럼) 를 판마다 번갈아, `boss_stages.pass_10` = `frost_boss_b` (124, 낮은 현악 · 타이코 · 낮은 호른 조금).
지시 원칙 (앞선 ElevenLabs 곡이 '너무 빠른 전조와 다이나믹' 이었다): 한 조로 끝까지 · 고른 세기 · 구간 지시를 거의 같게 · 선율보다 리듬 · 부정어에 key change · modulation · build-up · drum fills.
조 흔들림 검사(10초 창): winter_c 끝까지 D 단조, frost_boss_b 마지막 창만 흔들림, winter_d 는 D 단조 ↔ D 장조를 오간다.
옛 로비 곡(`lobby` · `lobby_a`~`lobby_d`)은 아무 장면도 틀지 않아 2026-12-22 에 게임에서 뺐다. 지시문과 원본 mp3 는 `art/audio/raw/music/` 에 그대로 있고, 홈페이지 배경음(`tools/web_img.py`)은 같은 폴더의 `lobby.ogg` 로 만든다.

Suno 곡은 `music_prompts.json` 에 `"source": "suno"` · `loop.start_sec` 로 남아 있지만 **무료 계정 곡이라 상업 사용 불가** → 게임 밖 `art/audio/raw/music/suno_review/` 에만 둔다.

## 1. 규칙

**효과음**

1. **마법 걸린 장난감.** 진짜 무기 · 진짜 폭발 대신 나무 · 놋쇠 · 유리로 만든 동화책 소품의 소리. 무겁게 울려도 둥글고 귀엽게.
2. **온빛 차임이 서명이다.** 좋은 일(처치 · 건설 · 회복 · 보상 · 희귀 · 전설)에는 따뜻한 유리 종 반짝임이 두 음 올라간다 (`sfx_prompts.json` 의 `chime`). 나쁜 일에는 쓰지 않는다.
   수호석(생명나무)이 맞을 때는 거꾸로 두 음 내려간다: 나무 껍질 "퍽" + 온빛이 흔들리는 반짝임 (0.7초에 한 번, 후보 3개).
3. **마물은 말랑하게.** 폭신한 퍽 · 고무 같은 펑. 비명 · 피 · 무서운 소리 없음 (세계관: 마물은 무섭기보다 성가신 존재). — 효과음 규칙이다. 음악에는 그대로 쓰지 않는다 (규칙 13).
4. **한 음계.** 음이 있는 소리(`tonal`)는 F 장조 5음 음계(F G A C D)의 가장 가까운 음으로 맞춘다 → 겹쳐도 화음. F 는 생성된 소리들이 가장 덜 옮겨도 되는 조라서 골랐다 (평균 0.24 반음). 1 반음 넘게 어긋나면 억지로 맞추지 않는다.
5. **폰 스피커가 기준.** 70Hz 아래는 자른다. 저음 몸통이 큰 소리(타격 · 수호석 · 보스 · 도끼 · 캐논 …)는 `phone_bass` 로 저음의 배음(250~2500Hz)을 섞는다 (폰은 200Hz 아래를 거의 못 낸다).
6. **타격감 = 가장 큰 순간을 타격 프레임에.** 휘두름(`atk_*`)은 그림의 타격 프레임(`Events.hero_attacked`)에, 처치(`kill_*`)는 쓰러지는 순간에. 생성된 휘두름은 0.1~0.2초 늦게 커서 `lead_ms` 만 남기고 앞을 자른다.
   앞머리가 생명인 소리(타격 · 치명타 · 처치)는 리미터를 2dB 까지만 (`limit_db`). 타격은 "딱(고음) + 쿵(저음)" 두 겹, 60~250Hz 가 30% 안팎.
7. **크기 층** (`mix_lu` = 파일 음량 + `volume_db`, 게임 안 크기): 큰 사건(승리 · 패배 · 경고 · 보스 · 전설 · 출전, -15~-20) > 스킬(-21) > 목소리 기합(-22) > 처치 · 치명타(-22~-24) > 피격 목소리(-24) > 타격 · 수호석 · 시전음(-25) > 휘두름(-28) > 화살 · 레이저(-27~-31). 자주 나는 소리가 큰 사건보다 크면 `sfx_audit` 가 잡는다.
8. **자주 나는 소리는 후보를 번갈아** (`variants`, 방금 튼 것은 건너뜀) + `pitch_jitter`. 같은 소리는 `min_gap_sec` 안에 다시 안 튼다.
9. **무기 · 몬스터 · 스킬마다 제 소리.** 이름이 표의 id 를 따른다 (린트 `sfx`). 마법 스킬 11개(`sfx.json` 의 `cast_magic.for`)는 공통 시전음 `cast_magic` 을 밑에 깐다. 검 · 창 · 함성 계열은 기합만.

**목소리**

10. **한 용사 = 한 목소리, 말 없이.** 기합(스킬, 6초에 한 번) · 피격(2.5초에 한 번, 쓰러지는 순간엔 안 냄) · 쓰러짐. 말이 없어 언어 4개 모두 그대로.
    같은 용사가 다른 사람처럼 들리지 않게 Voice Design 으로 한 목소리가 다섯 마디(기합 · 기합 · 피격 · 피격 · 쓰러짐)를 한 번에 읽은 것을 잘라 쓴다.
11. **배역** (2026-12-16 사용자 확인): 소년 = 리오 · 테오 · 비요 · 카이 · 녹스 · 모스, 소녀 = 미아 · 세라 · 솔라 · 엘린 · 네바 · 피아 (솔라 = 종지기의 딸).
    ElevenLabs 는 아이 목소리 지시를 막는다 → 애니메이션처럼 20대 성우가 소년 · 소녀 용사를 연기하는 목소리로 쓴다 (사용자가 시도를 직접 허락함).

**음악**

12. **같은 장난감 오케스트라, 같은 음.** 로비 F 장조, 전투 · 보스 D 단조 (F 장조의 나란한조 → 효과음 5음 음계와 음이 같아 겹쳐도 화음). 가사 · 합창 없음. 곡 · 가수 · 작곡가 이름을 지시문에 쓰지 않는다 (약관).
13. **보통 전투는 리듬 중심의 긴장, 웅장함은 보스에게.** 전투 곡에는 금관(트럼펫 · 호른)과 높은 목관(플루트 · 클라리넷의 "삐리리" 꾸밈음) · 빠르고 높은 실로폰 · 글로켄 런을 넣지 않는다.
14. **반복은 티 나지 않게.** 도입부는 한 번, 그 뒤를 반복. 반복 길이는 잰 빠르기의 딱 마디 수 (박이 안 밀림). 곡 끝에 턴어라운드 → 주제 A 를 한 번 더 넣게 짜서 이음매가 "주제 A ↔ 주제 A" 사이에 온다 (§3).
15. **출전 → 전투의 흐름.** 출전 버튼(전투 장면으로 떠나는 순간) = 트럼펫 팡파르 `sortie` + 로비 곡 0.4초에 빼기 → 전투 화면이 보이고 팡파르가 끝나면 전투 곡을 도입부(첫 북소리)부터.
    보스가 나오면 보스 곡으로 1.2초 동안 넘긴다. 전투가 끝나면 서서히 멈춰 승리 · 패배 소리가 들리게. 음악 크기는 전투 효과음 전체보다 약 9 LU 아래.

**전체**

16. **겹쳐도 깨지지 않게.** Master 버스 끝에 리미터 (`default_bus_layout.tres`, -0.5dB). 2026-12-16 전투 녹음 (목소리 · 시전음 · 몬스터 소리 포함): 잘린 표본 0, 봉우리 -0.5dBFS, 전체 -15.5 LUFS, 폰 대역 -18.3 LUFS.

## 2. 게임에서 나는 방식

| 언제 (신호) | 소리 |
|---|---|
| 몬스터가 맞음 (`monster_hit`) | `hit` (타워 치명타면 `crit`) |
| 몬스터가 쓰러짐 (`monster_killed`) | `kill_<몬스터>`, 없으면 `kill` |
| 용사가 휘두른 타격 프레임 (`hero_attacked`) | `atk_<무기 종류>` |
| 자동 스킬 (`hero_skill_fired`) | 마법이면 `cast_magic` + `skill_<스킬>` + 그 용사의 `vo_skill_*` (패시브는 조용히) |
| 결정타 (`hero_skill_pulsed`) | `land_<스킬>` — 피해 시간표의 결정타와 같은 프레임. 첫 타격이 결정타인 기술(`follow`)은 뒤따르는 타격에서 |
| 속성으로 쓰러짐 (`monster_fell`) | `fell_<속성>` 6개 (`skill_fx.json` 의 `fates` 마다 하나) — `kill_*` 위에 작게 겹친다 |
| 공명 필살기 (`hero_skill_fired` + `SkillRunner.resonant_in`) | 위에 `resonance` 를 겹친다 — 두 유리종이 한 화음으로 합쳐지는 금빛 음 (2026-12-20, ElevenLabs 후보 3개 · 168 크레딧) |
| 긴 밤 — 시공의 틈 (`game/audio/rift_score.gd`, 2026-12-28) | 순서가 곧 긴장이다. ① 벼락 `rift_strike`(0.4초 뒤 한 번 더 튄다) + `raid_bell_low` ② 금이 뻗을 때마다 `rift_crack`(후보 셋을 번갈아, 갈수록 높게), 그 위에 한 겹씩: 공기가 빨려 드는 `raid_breath` → 유리가 떠는 `gacha_tense` → 터지기 직전 뚝 멈추는 `gacha_charge` ③ 안에서 밀 때 `gacha_beat`, 음악이 숨을 죽인다 (`soften` 16dB) ④ 열림 `rift_shatter` + `rift_crack` + `land_void_burst`, 음악이 돌아온다 ⑤ 문지기가 다가오는 발소리 셋(`land_earth_slam` 을 낮고 작게, 갈수록 크게) → 문턱을 넘는 `land_earth_slam` ⑥ 닫힘 `raid_breath` → `land_earth_slam` + `gacha_burst` + `resonance`, 놓침 `rift_shatter` + `raid_toll`. 그 밖: 밤의 적응 `raid_echo` · 돌시계 마지막 5초 `pen_tick` · 새 고리 `raid_bell_low`. `rift_*` 셋만 이 틈을 위해 만들었다 (ElevenLabs, 후보 10개 · 512 크레딧). 눈앞의 틈은 손에도 온다 (`buzz` 의 strike · burst). 재는 법: `night_shots -- rift film movie` 를 `--write-movie` 로 찍으면 소리까지 담긴다 |
| 몬스터 공격 (`monster_attacked`) | `foe_*` — 겨울 고개는 같은 역할도 종마다 다른 소리(`FrostRoster.look`). 잡몹은 무리에서 한 번, 정예 · 보스는 따로 |
| 보스가 팔을 든다 (`monster_winding`) | `rise_*` — 때리기 직전의 예고. 이어서 `foe_*` 가 터질 때 음악이 잠깐 비켜난다 |
| 용사가 맞음 (`player_hp_changed` 감소) | `hurt` + `vo_hurt_*` (0 이 되는 순간은 목소리 없음, 새 전투 첫 알림은 무시) |
| 용사가 쓰러짐 (`player_downed`) | `vo_down_*` |
| 수호석이 맞음 (`circle_hp_changed` 감소) | `circle_hit` |
| 마지막 결전 시작 / 보스를 잡음 (`showdown_started` · `showdown_won`) | `skill_holy_light` / `land_holy_light` (따로 만든 소리는 아직 없다) |
| 타워 발사 (`TowerFireFx`) | `arrow_whoosh` · `cannon_fire` · `ice_pulse` · `laser_beam` · `heal_chime` |
| 조립 타워 (`TowerFx`) | 쏠 때 `tower_<속성>`, 터질 때 `burst_<속성>` — 몸체의 속성 일곱(불 · 서리 · 번개 · 물 · 그늘 · 숲 · 해). 광선 무기는 켜는 순간에만 속성 소리가 나고 비추는 동안은 `laser_beam` 이 낮게 이어진다. 번개는 튈 때마다 제 소리 |
| 설치 · 실패 · 관문 예고 · 보스 · 승패 | `build` · `deny` · `warn` · `boss` (+ 보스 곡) · `win` / `lose` (+ 음악 멈춤) |
| 전투 장면으로 떠남 (`Router.transition_started`) | `sortie` + 음악 빼기 |
| 화면 버튼 · 보상 · 뽑기 | `click` · `deny` · `supply` · `gacha_*` (`Sfx.play("이름")`) |
| 로비의 모든 단추 (`ClickFx`) | 누르면 `click`. 다른 소리를 낼 단추는 `ClickFx.sounds(단추, "이름")`, 결과가 제 소리를 내면 `""`. 전투의 단추는 제 소리를 스스로 낸다 |
| 책 화면 (용사 · 무기 · 타워 도감) | 탭 이동 · 원화 보기 · 다음 원화 `page_turn` / 카드 `page_pick` / 용사가 바뀌며 번질 때 `ink_bloom` / 능력치 · 스킬 · 거르기 `pen_tick` / 정렬 · 펼치기 · 원화 닫기 `paper_open` / 출전 · 장착 `seal_stamp` / 타워: 기중기가 부품을 들 때 `part_lift`, 이음새에 맞물릴 때 `part_join` |
| 긴 밤의 전쟁터 (`war_shots.gd`) | 투석기의 돌: 박히기 0.68초 전에 날아오는 소리 `war_fly` (가장 큰 순간이 0.6초 뒤) → 화면 한가운데에서 12칸 안이면 흙이 튀는 `war_near`, 밖이면 먹먹한 `war_far` (`far_hz` 로 높은 소리를 깎는다). ElevenLabs, 2026-12-25. 거리만큼 작아지고 전투 소리를 줄이지 않는다 |
| 긴 밤의 배경 소리 (`game/audio/war_air.gd`) | 타는 불 `war_fire`(16초) · 바람과 군기 `war_wind`(25초)가 끝없이 돌고, 돌풍이 불 때마다 `war_gust_1~3` 이 왼쪽에서 오른쪽으로 한 번 지나간다 (가장 센 순간 1.85초 = 바람의 띠가 화면 한가운데를 지나는 때). ElevenLabs 로 만든 겹(불길 · 장작 · 밤바람 · 울짱 사이의 바람 · 군기 · 돌풍, `art/audio/ambience_prompts.json`)을 `gen_ambience.py process` 가 쌓고 이음매 없이 잇는다. 불소리는 화면 왼쪽 · 오른쪽의 불이 저마다 한 줄씩 맡아 가까울수록 커지고, 바람은 고리가 오를수록 거세진다. 크기는 balance `endless.war` 의 `fire_db` · `wind_db` · `sweep_db`(돌풍). 평소를 낮추고 돌풍에 자리를 주되, 가장 큰 순간도 2026-12-25 에 사용자가 줄여 달라고 한 뒤의 크기를 넘지 않는다 |

- **누가 먼저**: 동시에 틀 수 있는 소리는 `sfx.json` 의 `voices` 개. 자리가 모자라면 낮은 층부터 양보한다: 작은 소리(`foe_*` · 화살 · 레이저 · 얼음) < 타격 · 처치 < 용사(휘두름 · 목소리 · 시전음 · 치명타 · 수호석) < 스킬 < 알림(버튼 · 경고 · 보스 · 승패 · 뽑기 · 출전). 스킬 · 보스 · 경고 · 승패가 울리면 작은 소리 · 타격을 잠깐 3.8dB 줄인다.
- **용사 목소리**: 전투에 나온 용사(`Events.hero_spawned`)의 목소리. 목록에 없는 용사면 조용히.
- **크기 설정**: 전체(Master) 아래 배경음악(Music) · 효과음(Effects) · 용사 목소리(Voice) 네 갈래, 저마다 크기와 켜고 끄기. 버스 크기를 바꾸는 곳은 `game/audio/sound_mix.gd` 하나다 (뽑기 연출의 `soften` 도 고른 크기 위에 얹는다). `vo_*` = Voice, 나머지 = Effects. 일시정지 창에는 전체 크기와 음악 · 효과음 스위치만.

## 3. 만들고 고르기

키는 환경 변수 `ELEVENLABS_API_KEY`. 키에 켜야 하는 권한: 효과음 · Voice Generation(목소리) · 음악. 한 번에 하나씩 요청한다. 크레딧이 모자라면 ElevenLabs 가 쓰지 않고 거절한다 (`quota_exceeded`, 남은 양과 필요한 양을 알려 준다).

**효과음**

```bash
python tools/audio/gen_sfx_eleven.py plan                # 드는 크레딧 (1초 = 40), 지시문 길이 검사 (450자)
python tools/audio/gen_sfx_eleven.py generate [이름...]  # 후보 3개씩 → art/audio/raw/eleven/<이름>_<n>.wav (무손실 48kHz)
python tools/audio/gen_sfx_eleven.py process [이름...]   # 다듬기 → art/audio/sfx/ + 듣기 art/build/sfx_review/index.html
```

다듬기: 70Hz 자르기 → 앞 정적 자르기(`lead_ms`) → 음 높이를 재서 음계에 맞추기(`tonal`) → `phone_bass` → 크기(LUFS) → 리미터(`limit_db`) → 끝 처리 → 후보끼리 크기 맞춤 → `mix_lu` 로 `sfx.json` 의 `volume_db`.
고르기: 듣기 페이지에서 번호를 정해 `sfx_prompts.json` 에 `"pick": [2, 1]` → `process <이름>`. 새 소리: `sfx.json` + `sfx_prompts.json` + 코드의 `Sfx.play("이름")` (린트 `sfx` 가 맞춰 봄). 합성음 도구 `gen_sfx.py` 는 ElevenLabs 원본이 있는 소리를 건너뛴다.

**배경 소리 (전장)**

```bash
python tools/audio/gen_ambience.py plan | generate [이름...] | process
```

- **무손실은 이어지는 소리(loop)로 못 받는다** → 길게 받아 끝을 처음에 녹여 잇는다. 거르는 계산도 원처럼 이어서 해야 이음매가 안 생긴다.
- **귀 대신 재기**: 공개 소리 인식 모델(AudioSet, `MIT/ast-finetuned-audioset-10-10-0.4593`)에게 무슨 소리로 들리는지 물었다. 예전 합성 불은 "물방울", 합성 바람은 "화산 분출"이었다. 불길의 높은 소리를 얹으면 "비", 군기의 낮은 쿵 소리를 남기면 "문 · 천둥"이 된다. 넓은 바람은 늘 "파도"와 함께 나오니 그것만으로 버리지 않는다. 마지막 판단은 사용자의 귀.

**용사 목소리**

```bash
python tools/audio/gen_voice_eleven.py plan                 # 드는 크레딧 (대본 글자 수만큼 한 번에 목소리 3개)
python tools/audio/gen_voice_eleven.py generate [용사...]   # → art/audio/raw/voice/<용사>_<n>.wav (서로 다른 목소리 3개, --force 면 예전 것은 old/)
python tools/audio/gen_voice_eleven.py process [용사...]    # 줄 자르기 · 고르기 → art/audio/sfx/vo_*.wav + 듣기 art/build/voice_review/index.html
```

- **대본**: 한 줄에 소리 하나, 줄 안 쉼('...') · 웃음 · 이은 말('Ha-hah') 없이. 그래야 잘 잘린다 (첫 대본 6/12 → 한 소리 대본 3/6 → `guidance_scale` 7 로 1/3).
- **자르기**: 두 방법(정적만 보고 · 대본의 말 조각 수에 맞춰)이 같은 자리를 자른 목소리만 게임에 넣는다. 한 소리가 짧은 틈으로 쪼개지면("Tch!" = 혀 차는 소리 + 숨) 줄 사이 정적이 줄 안 쉼보다 2배 넘게 길 때 정적만 보고 자른 것을 믿는다. 믿을 만한 것이 없으면 그 용사의 목소리를 뺀다 (잘못 자른 소리보다 없는 게 낫다).
- **고르기**: 줄이 가장 또렷이 나뉜 목소리. 귀로 고르면 `voice_prompts.json` 의 그 용사에 `"pick": 2` → `process <용사>`.

**음악 · 출전 팡파르**

```bash
python tools/audio/gen_music_eleven.py plan                # 구간 · 길이 · 크레딧 (1분 ≈ 412)
python tools/audio/gen_music_eleven.py generate [곡...]    # 마디 단위 구간(composition plan) → art/audio/raw/music/<곡>_1.mp3 (--force 면 예전 것은 old/)
python tools/audio/gen_music_eleven.py process [곡...]     # 빠르기 재기 → 반복 구간 → art/audio/music/<곡>.ogg + 듣기 art/build/music_review/index.html
```

- **반복 구간**: `loop.from_bar` 부터 `loop.bars` 마디 (잰 빠르기의 딱 그 길이). 시작은 두 주제 A 의 소리 모양이 가장 닮은 곳, 반복 끝 뒤 한 마디를 첫 주제 A 로 바꿔 굽고 `.import` 에 `loop_offset` 을 쓴다. 듣기 페이지의 '이음매 듣기' 로 반복 지점을 두 번 지나며 확인한다.
- **짧은 연주** (`"kind": "stinger"`, 출전 팡파르): 지시문 + 길이로 만들고 효과음 파일로 다듬는다 (`"sfx": "sortie"`, `mix_lu`).
- **고르게 펴기** (`"level"`: 0~1): 구간마다 커졌다 작아졌다 하는 곡은 두 마디 폭으로 잰 크기를 곡 전체 크기 쪽으로 그만큼 당긴다 (북 한 번 한 번의 세기는 남는다). `boss_b` 는 반복 구간의 크기 차이 11.7 → 4.9dB, `raid_b` 9.4 → 3.8dB.
- **곡 바꾸기**: `music.json` 의 `scenes` (장면 → 곡) · `events.boss_spawned` (보스 곡) · `boss_modes` (레이드 · 무한 모드의 보스) · `events.battle_won` (승리). 린트 `music` 이 목록 · 파일 · 반복 설정을 맞춰 본다. 후보(`battle_b` · `battle_d` · `battle_e`)의 지시문과 원본은 남아 있다.

## 4. 검사

```bash
python tools/audio/sfx_audit.py                               # 파일마다: 형식 · 봉우리 · 잘림 · DC · 시작(타격 15ms) · 끝 · 폰 손실 · 후보끼리 크기 · 크기 층 (출전 팡파르는 일부러 차오르므로 시작 검사 제외)
<godot> --path . res://tools/verify/sound_mix.tscn           # 실제 전투 녹음 (Master 버스, 리미터 뒤) — '-- no-limiter' 로 비교
python tools/audio/mix_report.py evidence/sound_mix_<시각>/    # 봉우리 · 잘린 표본 · 단기 음량 · 폰 대역 + mix.png
```

린트 `sfx` (목록 ↔ 파일 ↔ 코드 ↔ 표의 id, `cast_magic.for` 의 스킬 id) · `music` (목록 ↔ ogg ↔ 반복 설정). 테스트: "효과음" · "용사 목소리" (12명 × 3줄이 다 있는지, 기합 · 피격 · 쓰러짐 규칙) · "배경음악" (장면 · 보스 · 출전 · 반복).

## 5. 사용자가 귀로 정한 것 (2026-12-16)

| 들은 것 | 말 | 바꾼 것 |
|---|---|---|
| 첫 효과음 묶음 | 타격감이 부족 | 앞 정적 자르기 · 리미터 2dB · 저음 배음 · 휘두름 · 처치를 무기 · 몬스터마다 |
| 수호석 맞는 소리 | 어색하고 이상함 | 금속 징 → 나무 "퍽" + 두 음 내려가는 반짝임, 0.35초 → 0.7초 간격 |
| 목소리 배역 | 최고의 퍼포먼스로 | 배역표 (규칙 11), 20대 성우가 연기하는 목소리 |
| 마법 스킬 | 마법 쓰는 소리가 있으면 | `cast_magic` |
| 첫 전투 곡 (밝은 F 장조) | 너무 밝다, 어울려? | 로비 곡으로 옮김 |
| 반복 이음매 | 자연스럽게 안 이어진다 | 주제 A ↔ 주제 A 이음매 (닮음 0.42 → 0.93) |
| 웅장한 전투 후보 | 보스도 아닌데 너무 웅장 | 보스 곡으로 옮김, 보통 전투는 가볍게 |
| 출전할 때 | 시작한다는 느낌이 없다 | 출전 신호음 + 로비 곡 빼기 + 전투 곡은 신호음 뒤 도입부부터 |
| 출전 신호음 | 트럼펫 0.9초: 너무 빨리 끝남 → 마법진: 트럼펫으로 더 디테일하게 → 5초: 너무 길어 | 트럼펫 팡파르 3.6초 |
| 전투 곡 (작은 악단) | "삐리리"와 금관이 거슬림 | 금관 · 높은 목관 없는 `battle_f` |
| 공명 필살기 (12/20) | 공명 효과음도 만들어줘 | `resonance` 후보 3개 중 2번 (G5, 셋 중 가장 따뜻한 유리종 화음), 스킬 소리 위에 겹친 채로 듣고 고름 |
| 기술 소리 (12/23) | 용사들의 기술도 퍼포먼스를 올려줘 | 쓰는 소리가 전부 0.02초에 끝나 결정타가 조용했다 → 닿는 소리 `land_*` 12개, 쓰는 소리 8개는 새로. 공허 폭발은 0.6초 동안 빨아들이다 터진다 |
| 수호령의 소리 (12/23) | 너가 보여줄 수 있는 최대 퍼포먼스야? | 함성은 사자의 포효, 피의 갈망은 늑대, 재기는 불사조, 먹물 날리기는 매, 일필휘지는 용. 앞머리를 자르면(`lead_ms`) 포효가 0.65초로 줄어 숨을 들이켜는 앞부분을 살렸다 |
| 조립 타워 소리 (12/23) | 소리도 만들기 | 전에는 무기마다 기본 타워 소리 넷을 돌려 써 속성이 안 들렸다. 몸체의 속성마다 쏘는 소리 · 터지는 소리 하나씩. 귀로 고른 것이 아니라 파형과 주파수로 골랐다 (듣기 페이지에서 번호를 주면 크레딧 없이 바뀐다): 그늘은 정점이 0.3초 늦어 `lead_ms` 로 앞을 잘랐고, 해는 음이 줄지 않아 0.34초로 자르고 음계에 맞췄다. 번개는 초당 5번까지 울려 간격을 0.3초로. 사용자가 소리 영상을 받고 "이대로 쓰기" |

## 6. 비용 · 계정 · 사용 조건

- **값**: 효과음 1초 = 40 크레딧 (길이를 정했을 때). 목소리 = 대본 글자 수만큼 한 번 (목소리 3개). 음악 = 1분 ≈ 412 (2026-12-16 한도 초과 메시지에서 잰 값).
- **쓴 양 (대략)**: 효과음 약 16,730 · 목소리 약 3,300 · 음악 · 팡파르 약 5,700 (2026-12-23 마물 소리 38개 약 3,900 + 기술 소리 31개 약 4,300 + 조립 타워 소리 14개 약 1,430 + 새 곡 넷 약 1,900 포함). 정확한 값은 ElevenLabs 계정 화면에서 본다 (키에 `user_read` 가 없어 API 로 못 읽는다). 2026-12-16 에 한도(10,000)에 닿아 사용자가 충전했다. · 소환의 긴장 6개 1,056 (2026-12-23, 떨림만 한 번 다시) · 긴 밤의 전장 소리 3,796 (2026-12-25) · 시공의 틈의 벼락과 유리 셋 512 (2026-12-28)
- **사용 조건**: 출시하는 게임에 쓰려면 상업 라이선스가 있는 요금제(Starter 이상). 음악 API 는 유료 요금제만, 인디 게임(누적 게임 매출 50만 달러 미만)은 상업 사용 가능 — 넘으면 60일 안에 Studio Game 이 되는 요금제로. **유료 요금제인 것을 사용자가 확인함 (2026-12-23).**

## 7. 남은 일

- **출시 전 필수**: 계정 요금제 · 사용 조건 확인 (§6).
- **피격 목소리 빈도**: 전투 녹음에서 11.5초에 4번 (간격 2.5초) → 5분이면 100번이 넘는다. 간격을 늘리거나 큰 피해일 때만 내는 것을 사용자와 정한다 (수치는 sfx.json · balance.json).
- **사용자가 아직 못 들은 것**: 보스 곡 `boss` (게임에서 보스까지 가야 나옴), 새 전투 곡 `battle_f` 의 반응, 효과음 · 목소리 전체 (듣기 페이지 3개에서 번호만 알려 주면 크레딧 없이 바뀐다).
- **있으면 좋은 것 (사용자 결정)**: 패배 음악(지금은 효과음 `lose` 만. 승리는 2026-12-23 `victory`), 목소리 더 쓰기(승리 환호 · 뽑기에서 얻을 때 · 캐릭터 고를 때).
