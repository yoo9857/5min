# 전투 상태 차트

코드의 단일 출처: `game/battle/battle.gd` 의 `TRANSITIONS`. 테스트가 5×5 전 조합을 검사하고, 린트가 직접 대입을 막는다.

```mermaid
stateDiagram-v2
    [*] --> CLASS_SELECT: 씬 시작
    CLASS_SELECT --> RUNNING: 직업 선택
    CLASS_SELECT --> ENDED: 데이터 치명 오류
    RUNNING --> CHOOSING_UPGRADE: 보급 도착 (balance supply.at_sec 시각 · 보스 처치, 솔로는 일시정지)
    CHOOSING_UPGRADE --> RUNNING: 카드 선택 / 10초 자동 선택 (쌓인 보급이 더 있으면 이어서)
    RUNNING --> PAUSED: II 버튼 · 앱이 백그라운드로
    PAUSED --> ENDED: 보스전 포기 확인
    PAUSED --> RUNNING: 계속하기 (처음부터 → 씬 재시작)
    RUNNING --> ENDED: 300초 생존(승리) · 마법진 파괴 · 전원 전투불능
    CHOOSING_UPGRADE --> ENDED: 선택 중 패배 조건
    ENDED --> [*]: 한 판 더 → 씬 재시작
```

Phase 2 에서 추가될 상태: `DOWNED_WAITING_RESCUE`(구조 대기 15초), `RECONNECTING`. 추가 시 이 표·차트·테스트를 함께 바꾼다.

## 앱 화면 흐름 (Router)
```mermaid
stateDiagram-v2
    [*] --> Boot: 앱 시작
    Boot --> Boot: 필수 데이터 문제 → 오류 화면 · 다시 시도
    Boot --> Lobby: 검사 통과
    Lobby --> Battle: 출전! (class_id)
    Battle --> Battle: 다시 하기 (같은 class_id)
    Battle --> Lobby: 로비로 (결과·일시정지·전투 오류 화면)
    Lobby --> Lobby: 전환 실패 → 대체 화면
```

