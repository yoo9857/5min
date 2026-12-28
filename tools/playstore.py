"""Google Play Console 의 칸을 채운다: python tools/playstore.py check | plan | apply [listing|images|iap] | upload <aab> [internal|alpha] [apply]

check = 넣을 글과 그림이 규격에 맞는지만 본다 (열쇠 없이). plan = 지금 값과 견주어 무엇이 바뀌는지만 보인다. apply = 넣는다 (심사에 내지 않는다: 바뀐 것은 Play Console 「게시 개요」 에서 사람이 보낸다).
upload = 만든 파일(tools/android_run.py --store)을 테스트 트랙에 **초안으로** 올린다. internal = 내부 테스트(바로 받는다), alpha = 비공개 테스트(12명 · 14일). 여는 것은 Play Console 에서 사람이 한다.
열쇠: Google Cloud 서비스 계정의 JSON → ~/.5min/play_service.json (저장소 밖). 만드는 법과 줄 권한은 docs/PLAYSTORE.md 4장.
글의 원본: 이름 · 설명 = docs/STORE_LISTING_*.md, 상품 = shop.csv + texts.csv + store/appstore/app.json 의 iap (App Store 와 같다), 언어 · 그림 · 나라 = store/play/app.json
앱 콘텐츠(데이터 보안 · 등급 · 타겟층 · 광고)와 내보낼 나라는 사람이 고른다 (docs/PLAYSTORE.md 5장).
"""
import base64, json, os, re, subprocess, sys, tempfile, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

import appstore
from appstore import HOME, ROOT, picture_size

APP = json.loads((ROOT / "store/play/app.json").read_text(encoding="utf-8"))
HOST = "https://androidpublisher.googleapis.com"
API = f"/androidpublisher/v3/applications/{APP['package']}"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"
LIMITS = {"title": 30, "shortDescription": 80, "fullDescription": 4000}
PARTS = ("listing", "images", "iap")
OPTION = "buy"
AI = "aiGeneratedStateAiGeneratedDeveloperAttested" if APP["ai_made"] else "aiGeneratedStateNotAiGenerated"


def page(source: str) -> dict[str, str]:
    """스토어 등록정보 문서에서 이름 · 짧은 설명 · 자세한 설명 (Play 는 그림 문자를 받는다)"""
    if source == "ko":
        text, level = (ROOT / "docs/STORE_LISTING_KO.md").read_text(encoding="utf-8"), "##"
    else:
        whole = (ROOT / "docs/STORE_LISTING_GLOBAL.md").read_text(encoding="utf-8")
        text, level = re.search(rf"(?ms)^## {source}\n(.*?)(?=^## |\Z)", whole)[1], "###"
    part = lambda name: re.search(rf"(?ms)^{level} {name}[^\n]*\n+(.*?)(?=^{level} |\Z)", text)[1].strip()
    return {"title": part("앱 이름"), "shortDescription": part("짧은 설명"), "fullDescription": part("자세한 설명")}


def pictures(one: dict[str, str]) -> dict[str, list[Path]]:
    return {"icon": [ROOT / APP["icon"]], "featureGraphic": [ROOT / "store/final" / one["feature"]], "phoneScreenshots": appstore.shots(one["shots"])}


def goods() -> list[dict]:
    """상품마다 Play 의 모양: 이름 55자 · 설명 200자, 한국은 표의 값 그대로"""
    out = []
    for one in appstore.products():
        words = [{"languageCode": to, "title": one["names"][of], "description": one["words"][of]} for to, of in APP["products"].items()]
        out.append({"id": one["id"], "won": one["won"], "listings": words})
    return out


def check() -> list[str]:
    wrong = []
    for language, one in APP["listings"].items():
        for key, value in page(one["text"]).items():
            if not value or len(value) > LIMITS[key]:
                wrong.append(f"{language} {key}: {len(value)}자 (1 ~ {LIMITS[key]})")
            if re.search(r"app store|iphone|앱스토어|아이폰", value, re.I):
                wrong.append(f"{language} {key}: 다른 장터의 이름이 들어 있다")
        art = pictures(one)
        if not 2 <= len(art["phoneScreenshots"]) <= 8:
            wrong.append(f"{language} 스크린샷 {len(art['phoneScreenshots'])}장 (2 ~ 8) → store/appstore/shots/{one['shots']}/ (없으면 기본 언어의 그림이 보인다)")
        for path in art["phoneScreenshots"]:
            low, high = sorted(picture_size(path))
            if low < 320 or high > 3840 or high > low * 2.3:
                wrong.append(f"{path.relative_to(ROOT)}: {picture_size(path)} 는 Play 규격(320 ~ 3840, 긴 쪽이 짧은 쪽의 2.3배까지)이 아니다")
        for kind, size in (("icon", (512, 512)), ("featureGraphic", (1024, 500))):
            path = art[kind][0]
            if not path.exists() or picture_size(path) != size:
                wrong.append(f"{language} {kind}: {path.relative_to(ROOT)} 가 {size} 가 아니다")
    for one in goods():
        for words in one["listings"]:
            if not 1 <= len(words["title"]) <= 55 or not 1 <= len(words["description"]) <= 200:
                wrong.append(f"{one['id']} {words['languageCode']}: 이름 {len(words['title'])}자 (1 ~ 55) · 설명 {len(words['description'])}자 (1 ~ 200)")
    return wrong


class Play:
    def __init__(self, write: bool):
        self.write, self.token, self.until, self.changes, self.edit = write, "", 0.0, 0, ""
        path = HOME / "play_service.json"
        if not path.exists():
            sys.exit(f"열쇠가 없다: {path} (docs/PLAYSTORE.md 4장)")
        self.account = json.loads(path.read_text(encoding="utf-8"))

    def sign(self) -> str:
        if time.time() < self.until - 60:
            return self.token
        now = int(time.time())
        pack = lambda value: base64.urlsafe_b64encode(json.dumps(value).encode()).rstrip(b"=")
        text = pack({"alg": "RS256", "typ": "JWT", "kid": self.account["private_key_id"]}) + b"." + pack(
            {"iss": self.account["client_email"], "scope": SCOPE, "aud": "https://oauth2.googleapis.com/token", "iat": now, "exp": now + 3600})
        with tempfile.NamedTemporaryFile("w", suffix=".pem", delete=False) as key:
            key.write(self.account["private_key"])
        try:
            mark = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key.name], input=text, capture_output=True, check=True).stdout
        finally:
            os.unlink(key.name)
        form = urllib.parse.urlencode({"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": (text + b"." + base64.urlsafe_b64encode(mark).rstrip(b"=")).decode()})
        with urllib.request.urlopen("https://oauth2.googleapis.com/token", form.encode(), timeout=30) as got:
            answer = json.loads(got.read())
        self.token, self.until = answer["access_token"], now + answer["expires_in"]
        return self.token

    def call(self, method: str, path: str, body=None, kind: str = "application/json", wait: int = 60) -> dict:
        data = body if isinstance(body, bytes) or body is None else json.dumps(body).encode()
        ask = urllib.request.Request(HOST + path, method=method, data=data, headers={"Authorization": "Bearer " + self.sign(), "Content-Type": kind})
        try:
            with urllib.request.urlopen(ask, timeout=wait) as got:
                raw = got.read()
        except urllib.error.HTTPError as err:
            why = err.read().decode("utf-8", "replace")
            try:
                why = json.loads(why)["error"]["message"]
            except (ValueError, KeyError, TypeError):
                pass
            raise RuntimeError(f"{method} {path.split('?')[0]} → {err.code} {why}") from None
        return json.loads(raw) if raw else {}

    def change(self, what: str, method: str, path: str, body=None, kind: str = "application/json", wait: int = 60) -> dict:
        """쓰는 일은 모두 여기를 지난다: plan 이면 적기만 한다"""
        self.changes += 1
        print(("  ✎ " if self.write else "  · ") + what)
        return self.call(method, path, body, kind, wait) if self.write else {}

    def __enter__(self) -> "Play":
        """등록정보 · 그림 · 파일은 한 묶음(edit)으로 고치고 마지막에 한 번 확정한다. 확정하지 않으면 아무것도 바뀌지 않는다"""
        self.edit = f"{API}/edits/{self.call('POST', f'{API}/edits', {})['id']}"
        return self

    def __exit__(self, kind, error, trace) -> None:
        if error is None and self.write and self.changes:
            self.call("POST", f"{self.edit}:commit?changesNotSentForReview=true")
        else:
            self.call("DELETE", self.edit)


def listing(play: Play) -> None:
    now = {one["language"]: one for one in play.call("GET", f"{play.edit}/listings").get("listings", [])}
    for language, one in APP["listings"].items():
        want = page(one["text"])
        differ = [key for key, value in want.items() if now.get(language, {}).get(key, "").strip() != value]
        if differ:
            play.change(f"{language}: {', '.join(differ)}", "PUT", f"{play.edit}/listings/{language}", {"language": language, **want})


def images(play: Play) -> None:
    import hashlib
    for language, one in APP["listings"].items():
        for kind, paths in pictures(one).items():
            there = [row["sha256"] for row in play.call("GET", f"{play.edit}/listings/{language}/{kind}").get("images", [])]
            if not paths or there == [hashlib.sha256(path.read_bytes()).hexdigest() for path in paths]:
                continue
            if there:
                play.change(f"{language} {kind}: 있던 {len(there)}장을 빼고", "DELETE", f"{play.edit}/listings/{language}/{kind}")
            for path in paths:
                play.change(f"{language} {kind}: {path.name}", "POST", f"/upload{play.edit}/listings/{language}/{kind}?uploadType=media&aiGeneratedState={AI}", path.read_bytes(), "image/png", 180)


def iap(play: Play) -> None:
    """상품: 없으면 만들고 팔 수 있게 켠다. 한국은 표의 값, 다른 나라는 구글이 바꿔 준 값 (세금을 넣고 그 나라답게 다듬은 것)"""
    now = {one["productId"]: one for one in play.call("GET", f"{API}/oneTimeProducts?pageSize=1000").get("oneTimeProducts", [])}
    for one in goods():
        had = now.get(one["id"], {})
        option = next((o for o in had.get("purchaseOptions", []) if o["purchaseOptionId"] == OPTION), {})
        won = next((r["price"].get("units") for r in option.get("regionalPricingAndAvailabilityConfigs", []) if r["regionCode"] == "KR"), None)
        if won != str(one["won"]) or sorted(had.get("listings", []), key=str) != sorted(one["listings"], key=str):
            net = one["won"] * 10**9 * 10 // 11
            rates = play.call("POST", f"{API}/pricing:convertRegionPrices", {"price": {"currencyCode": "KRW", "units": str(net // 10**9), "nanos": net % 10**9}})
            prices = {code: row["price"] for code, row in rates["convertedRegionPrices"].items() if code not in APP["not_sold_in"]}
            prices["KR"] = {"currencyCode": "KRW", "units": str(one["won"])}
            body = {"packageName": APP["package"], "productId": one["id"], "listings": one["listings"], "purchaseOptions": [{
                "purchaseOptionId": OPTION, "buyOption": {"legacyCompatible": True, "multiQuantityEnabled": False},
                "regionalPricingAndAvailabilityConfigs": [{"regionCode": code, "price": price, "availability": "AVAILABLE"} for code, price in sorted(prices.items())]}]}
            version = rates["regionVersion"]["version"]
            shown = " · ".join(f"{code} {prices[code].get('units', '0')}.{prices[code].get('nanos', 0) // 10**7:02d}" for code in ("US", "JP", "TW") if code in prices)
            play.change(f"{one['id']}: {one['won']:,}원 ({shown})", "PATCH",
                        f"{API}/onetimeproducts/{one['id']}?allowMissing=true&updateMask=listings,purchaseOptions&regionsVersion.version={urllib.parse.quote(version, safe='')}", body)
        if option.get("state") != "ACTIVE":
            play.change(f"{one['id']}: 팔기 시작", "POST", f"{API}/oneTimeProducts/{one['id']}/purchaseOptions:batchUpdateStates",
                        {"requests": [{"activatePurchaseOptionRequest": {"packageName": APP["package"], "productId": one["id"], "purchaseOptionId": OPTION}}]})
    for extra in sorted(set(now) - {one["id"] for one in goods()}):
        print(f"  ? {extra}: Play 에만 있다 (표에서 뺀 상품이면 Play Console 에서 끈다)")


def upload(play: Play, path: Path, track: str) -> None:
    made = play.change(f"{path.name} ({path.stat().st_size / 1e6:.0f}MB) 올리기", "POST", f"/upload{play.edit}/bundles?uploadType=media", path.read_bytes(), "application/octet-stream", 1800)
    play.change(f"{track} 트랙에 초안으로 (버전 번호 {made.get('versionCode', '?')})", "PUT", f"{play.edit}/tracks/{track}",
                {"track": track, "releases": [{"versionCodes": [str(made.get("versionCode", ""))], "status": "draft"}]})


def main() -> int:
    args = sys.argv[1:]
    if not args or args[0] not in ("check", "plan", "apply", "upload"):
        sys.exit(__doc__)
    if args[0] == "upload":
        tracks = [a for a in args[2:] if a in ("internal", "alpha")]
        play = Play("apply" in args[2:])
        with play:
            upload(play, Path(args[1]), tracks[0] if tracks else "internal")
    else:
        wrong = check()
        for line in wrong:
            print("✗ " + line)
        if args[0] == "check":
            print("규격에 맞다" if not wrong else f"고칠 것 {len(wrong)}개")
            return min(len(wrong), 125)
        parts = [a for a in args[1:] if a in PARTS] or list(PARTS)
        play = Play(args[0] == "apply")
        with play:
            for part in parts:
                print(f"== {part}")
                {"listing": listing, "images": images, "iap": iap}[part](play)
    print(f"{'고친' if play.write else '바뀔'} 것 {play.changes}개" + ("" if play.write else " (넣으려면 apply)"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
