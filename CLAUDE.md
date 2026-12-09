# 작업 규칙

기계로 강제되는 규칙은 여기 적지 않는다 → `python tools/lint.py`, 엄격 컴파일, 테스트가 알려준다 (목록: docs/QUALITY.md).

- 변경 후 순서: 데이터 빌드 → `python tools/lint.py` → `bash tools/check_scripts.sh <godot>` → 테스트. 게임 동작이 바뀌면 `tools/verify` 로 증거를 남기고 스크린샷을 직접 본다.
- 같은 실수를 두 번 교정했다면 이 파일에 문장을 보태지 말고 lint 규칙이나 테스트로 만든다.
- 수치는 코드에 쓰지 않는다: 표는 `data/source/*.csv`(+schema.json), 설정은 `data/config/balance.json`. `data/generated/` 는 직접 수정 금지.
- 상태가 늘면 `TRANSITIONS`, docs/STATE_CHART.md, 테스트를 함께 바꾼다.
