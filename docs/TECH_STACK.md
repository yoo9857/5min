# 기술 스택 — LITTLE HEROES 시리즈

| 영역 | 선택 | 이유 |
|---|---|---|
| 엔진 | **Godot 4.7.2-stable** (`.godot-version` 으로 고정) | 로열티·수수료 0, 가벼운 빌드, iOS/Android 내보내기 |
| 언어 | GDScript (정적 타입 필수) | 엔진 통합·빠른 반복. 성능 병목만 추후 C#/GDExtension(C++) |
| 렌더러 | Mobile (Vulkan / iOS는 Metal) | 모바일 발열·배터리 고려 |
| 데이터 | **CSV(원본) → 빌드 검증 → 압축 JSON(런타임)** | 기획자는 엑셀/구글시트, 게임은 검증 끝난 데이터만 읽음 |
| 설정 | JSON (`data/config/`) | 중첩 구조가 필요한 밸런스 설정 |
| 테스트 | 자체 헤드리스 러너 (`tests/`) | 외부 의존성 없이 CI에서 실행 |
| CI | GitHub Actions | 푸시마다 데이터 빌드 검증 + 테스트 + generated 최신 여부 확인 |
| 형상 관리 | Git + GitHub (`main` 보호, 기능 브랜치 → PR) | |
| 온라인 (Phase 2) | Godot High-level Multiplayer(ENet) + **Nakama**(오픈소스 게임 서버: 인증·친구·파티·매칭) | 서버 권위형, 자체 호스팅으로 비용 통제 |
| 배포 | iOS: Xcode + TestFlight (macOS 필요) | 기획서 Phase 5 |

## 버전 정책
- 엔진 버전은 `.godot-version` 한 곳에서 관리. 올릴 때는 CI 통과 + 실기기 확인 후 PR 로만.
- `core/` 는 시리즈 공용 라이브러리 → `core/VERSION` 을 SemVer 로 관리. 깨지는 변경은 메이저 버전 올림.
- 데이터 스키마는 `data/schema.json` 의 `version`. 컬럼 삭제·의미 변경 시 올림.
