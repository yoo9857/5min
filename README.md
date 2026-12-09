# 5분만 버텨! (FIVE MINUTES : LITTLE HEROES)

2인 협동 액션 디펜스 로그라이크 — LITTLE HEROES 시리즈 1편. 기획서: [5min_g.txt](5min_g.txt)

- 엔진: Godot **4.7.2-stable** · 기술 스택: [docs/TECH_STACK.md](docs/TECH_STACK.md) · 구조: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- 현재 단계: **Phase 1 핵심 전투 프로토타입** (솔로, 검사·마법사, 300초, 웨이브, 마법진, 레벨업 카드)

## 실행
Godot 4.7.2 로 이 폴더를 열고 F5. 이동: WASD/방향키 또는 화면 드래그.

## 자주 쓰는 명령
```bash
# 기획 데이터(CSV) 수정 후 반드시 실행 → data/generated 갱신
godot --headless --path . --script res://tools/build_data.gd
# 검증만
godot --headless --path . --script res://tools/build_data.gd -- --check
# 테스트
godot --headless --path . res://tests/test_runner.tscn
```

## 밸런스 수정
- 직업·몬스터·웨이브·성장카드: `data/source/*.csv` (엑셀에서 열고 **CSV UTF-8** 로 저장) → 데이터 빌드
- 전투 시간·마법진 체력 등: `data/config/balance.json`
