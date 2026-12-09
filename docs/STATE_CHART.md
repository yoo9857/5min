# 전투 상태 차트

코드의 단일 출처: `game/battle/battle.gd` 의 `TRANSITIONS`. 테스트가 4×4 전 조합을 검사하고, 린트가 직접 대입을 막는다.

```mermaid
stateDiagram-v2
    [*] --> CLASS_SELECT: 씬 시작
    CLASS_SELECT --> RUNNING: 직업 선택
    CLASS_SELECT --> ENDED: 데이터 치명 오류
    RUNNING --> CHOOSING_UPGRADE: 레벨업 (카드 선택, 솔로는 일시정지)
    CHOOSING_UPGRADE --> RUNNING: 카드 선택 / 10초 자동 선택
    RUNNING --> ENDED: 300초 생존(승리) · 마법진 파괴 · 전원 전투불능
    CHOOSING_UPGRADE --> ENDED: 선택 중 패배 조건
    ENDED --> [*]: 한 판 더 → 씬 재시작
```

Phase 2 에서 추가될 상태: `DOWNED_WAITING_RESCUE`(구조 대기 15초), `RECONNECTING`. 추가 시 이 표·차트·테스트를 함께 바꾼다.
