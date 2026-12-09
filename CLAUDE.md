# 작업 규칙

- 엔진 Godot 4.7.2 (`.godot-version`). GDScript 는 정적 타입. Variant 에서 `:=` 추론 금지 → 명시 타입.
- 의존 방향 `game/ → core/` 만. `core/` 는 게임 내용·autoload(Events, GameDB)를 모른다 (GameLog 만 허용).
- 모듈 간 통신은 `Events` 신호. 조립·승패 규칙은 `game/battle/battle.gd` 에만.
- 수치는 코드에 쓰지 않는다: 표 데이터는 `data/source/*.csv` + `data/schema.json`, 설정은 `data/config/balance.json` (`GameDB.bal(path, 기본값)`).
- `data/generated/` 는 직접 수정 금지. CSV 수정 후 데이터 빌드 실행, 결과도 커밋.
- 예외 처리 원칙은 docs/ARCHITECTURE.md 3장. `print` 대신 `GameLog`.
- 변경 후 반드시: 데이터 빌드 → 테스트 통과 확인.
