"""출시를 막는 것 한 번에 보기: python tools/release_check.py [android|ios|steam]  (안 적으면 셋 다)

lint · 테스트는 "지금 코드가 맞는가"를 보고, 이 도구는 "이대로 내보내도 되는가"를 본다 — 개발하려고 켜 둔 설정, 빈 값, 아직 없는 기능.
✗ = 막는 것 (종료 코드 = ✗ 수), △ = 사람이 정하거나 확인할 것. 새로 알게 된 것은 문서에 적어 두지 말고 여기 CHECKS 에 한 줄로 넣는다.
"""
import json
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PHONE, ALL = ("android", "ios"), ("android", "ios", "steam")


def text(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


BALANCE = json.loads(text("data/config/balance.json"))


def bal(path: str):
    value = BALANCE
    for key in path.split("."):
        value = value.get(key) if isinstance(value, dict) else None
    return value


def versions() -> set[str]:
    """project.godot 과 Android 프리셋들이 말하는 게임 버전"""
    game = re.search(r'(?m)^config/version="([^" ]+)', text("project.godot"))
    return {game[1] if game else ""} | set(re.findall(r'(?m)^version/name="([^"]*)"', text("export_presets.cfg")))


def upload_key() -> bool:
    """업로드 키는 저장소 밖에 둔다 (tools/android_run.py 가 읽는다). 있는지만 본다"""
    return all((Path.home() / ".5min" / name).exists() for name in ("play_upload.json", "play_upload.keystore"))


def live_server() -> list[str]:
    """운영 서버에 아직 없는 요청: 지금 코드에 있는 길을 로그인 없이 하나씩 물어 본다 (있으면 401, 없으면 404 — 아무것도 바꾸지 않는다)"""
    url = str(bal("backend.server_url")).rstrip("/")
    missing = []
    for method, path in (("POST", "/v1/coupon/redeem"), ("POST", "/v1/battle/ad_bonus"), ("GET", "/v1/ranking"), ("PUT", "/v1/consent"), ("GET", "/v1/admin/gate"), ("GET", "/v1/live")):
        ask = urllib.request.Request(url + path, method=method, data=None if method == "GET" else b"{}", headers={"content-type": "application/json"})
        try:
            urllib.request.urlopen(ask, timeout=8)
        except urllib.error.HTTPError as err:
            if err.code == 404:
                missing.append(path)
        except OSError as err:
            return [f"(서버에 닿지 못함: {err})"]
    return missing


def in_code(pattern: str, *folders: str) -> bool:
    return any(re.search(pattern, f.read_text(encoding="utf-8", errors="ignore"))
               for folder in folders for f in (ROOT / folder).rglob("*") if f.suffix in (".gd", ".ts", ".java", ".swift", ".mm"))


def web_todos() -> int:
    return sum(f.read_text(encoding="utf-8").count('class="todo"') for f in (ROOT / "web/landing").rglob("*.html"))


## (대상, 막는가, 괜찮은가, 무엇이 문제인가 → 어떻게)
CHECKS = [
    (PHONE, True, lambda: not bal("gacha.own_everything"), "모든 용사 · 무기 · 부품을 가진 채 시작한다 → balance gacha.own_everything = false (서버도 같은 파일을 읽으니 함께 배포)"),
    (PHONE, True, lambda: not bal("shop.test_purchase") and bal("backend.store") != "test", "결제 없이 상품이 지급된다 → shop.test_purchase = false · backend.store = \"store\" (서버와 함께 배포, LAUNCH 5-2)"),
    (("android",), True, lambda: "productsv2" in text("server/src/google_play.ts") and in_code(r"billingclient", "native"), "Google Play 결제가 없다 → server/src/google_play.ts · native/android/sign_in 의 FiveStore"),
    (("android",), False, lambda: False, "서버 .env 에 GOOGLE_PLAY_KEY 를 넣고 배포했는가 (없으면 산 사람에게 지급되지 않고 사흘 뒤 환불된다) → PLAYSTORE 4장"),
    (("android",), False, lambda: False, "사람이 할 일: 업로드 키 복사본 · 조직 계정으로 바꾸기 · 결제 프로필 · 서비스 계정 · 앱 콘텐츠 양식 → PLAYSTORE 7장"),
    (("android",), False, lambda: False, "라이선스 테스터로 폰에서 사 보기 (사기 · 취소 · 느린 카드 · 낸 뒤 비행기 모드 · 복원 · 환불) → PLAYSTORE 6장"),
    (("ios",), True, lambda: "readTransaction" in text("server/src/stores.ts"), "서버가 Apple 영수증을 확인하지 못한다 → server/src/stores.ts"),
    (PHONE, True, lambda: in_code(r"restore_purchases|restorePurchases", "game", "native"), "산 것 복원이 없다 (iOS 심사 필수, 안드로이드도 다시 깔면 필요) → 상점에 [구매 복원]"),
    (PHONE, True, lambda: web_todos() == 0, "약관 · 개인정보 · 환불에 시행일이 비어 있다 → python web/check.py --release"),
    (("android",), True, lambda: upload_key(), "이 컴퓨터에 업로드 키가 없다: Play 에 올릴 AAB 는 디버그 키로 서명할 수 없다 → ~/.5min/play_upload.json · play_upload.keystore (PLAYSTORE 2장)"),
    (("ios",), True, lambda: bool(bal("account.apple_audiences")), "Apple 로그인이 없다 (Google 로그인을 넣은 앱은 필수) → LAUNCH 5-1"),
    (("ios",), True, lambda: "five_apple" in text("addons/five_sign_in/ios/native.cpp.txt"), "Apple 로그인 창이 없다 → addons/five_sign_in/ios/native.cpp.txt"),
    (("ios",), True, lambda: "ASWebAuthenticationSession" in text("addons/five_sign_in/ios/native.cpp.txt"), "Google 로그인이 사파리로 나갔다 온다 (심사에서 지침 4.0 으로 거절된 사례가 많다) → native/ios 에서 게임 안 창(ASWebAuthenticationSession)으로"),
    (("ios",), False, lambda: False, "샌드박스 계정으로 폰에서 사 보기: ios_run.sh --pay → 사기 · 취소 · 낸 뒤 비행기 모드 · 지우고 다시 깔아 복원 (상품을 등록하고 서버를 배포한 뒤)"),
    (("ios",), False, lambda: False, "App Store Connect 에서 사람이 할 일: 유료 앱 계약 · 은행 · 세금, 앱 등록, 개인정보 라벨, 유럽 거래자 신고, 새로 디자인한 스크린샷 (나머지는 tools/appstore.py 가 넣었다)"),
    (("ios",), True, lambda: {"CHN", "BRA", "BEL", "VNM"} <= set(json.loads(text("store/appstore/app.json"))["not_sold_in"]), "유료 뽑기 · 게임 허가 때문에 팔 수 없는 나라가 판매 지역에 있다 → docs/APPSTORE.md 5장"),
    (("ios",), False, lambda: False, "계정을 지울 때 Apple 로그인을 끊는 키(.p8)를 서버 .env 에 넣었는가 → APPSTORE 2-4 · SERVER 「Apple 로그인 끊기」"),
    (("ios",), True, lambda: "declared-age-range" in text("export_presets.cfg") and "AgeRangeService" in text("addons/five_sign_in/ios/store.swift"), "미국 텍사스 · 캘리포니아의 나이대 확인이 빠졌다 → APPSTORE 5장"),
    (PHONE, False, lambda: in_code(r"PROVIDER_ADMOB|RewardedAd", "game"), "보상형 광고 SDK 가 없다 (출시 빌드에서는 단추가 숨는다) → docs/ADS.md 5장"),
    (("ios",), True, lambda: bool(bal("app.update_url")["iOS"]), "옛 버전을 막았을 때 [업데이트하러 가기]가 홈페이지로 간다 → 앱 번호를 받으면 balance app.update_url.iOS"),
    (ALL, True, lambda: len(versions()) == 1, "버전이 서로 다르다 (서버의 최소 버전 검사는 project.godot 의 것을 본다) → project.godot config/version 과 Android 프리셋 둘의 version/name 을 같게"),
    (ALL, False, lambda: not any(v.startswith("0.") for v in versions()), "버전이 아직 0.x 다 → project.godot config/version · 프리셋 version/name (올릴 때마다 version/code 도 +1)"),
    (ALL, False, lambda: bool(bal("community.discord")), "디스코드 초대 주소가 비어 있어 게임에 [디스코드 참여하기] 단추가 없다 → python tools/discord_setup.py open (docs/COMMUNITY.md)"),
    (("steam",), True, lambda: bool(bal("steam.store_url")), "체험판의 [정식 버전에서 계속!] 이 잠겨 있다 → 앱 번호를 받으면 balance steam.store_url"),
    (("steam",), False, lambda: in_code(r"Steam\.|GodotSteam", "game"), "도전 과제 · 클라우드 저장이 없다"),
]


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    wanted = [a for a in sys.argv[1:] if not a.startswith("-")] or list(ALL)
    if any(w not in ALL for w in wanted):
        sys.exit("고를 수 있는 것: " + " · ".join(ALL))
    blocked = 0
    for target in wanted:
        left = [(stops, why) for targets, stops, fine, why in CHECKS if target in targets and not fine()]
        stops = [why for hard, why in left if hard]
        blocked += len(stops)
        print(f"\n== {target}: 막는 것 {len(stops)} · 정할 것 {len(left) - len(stops)}")
        for hard, why in sorted(left, key=lambda row: not row[0]):
            print(("✗ " if hard else "△ ") + why)
    missing = live_server() if set(wanted) & set(PHONE) else []
    if missing:
        blocked += 1
        print("\n✗ 운영 서버가 지금 코드보다 옛것이다 — 없는 요청: " + " · ".join(missing) + " → 커밋 · push 뒤 bash tools/server.sh deploy <브랜치>")
    dirty = subprocess.run(["git", "status", "--porcelain"], cwd=ROOT, capture_output=True, text=True, encoding="utf-8").stdout.count("\n")
    if dirty:
        print(f"\n△ 커밋하지 않은 파일 {dirty}개 — 서버 배포는 커밋한 것만 올라간다")
    return min(blocked, 125)


if __name__ == "__main__":
    sys.exit(main())
