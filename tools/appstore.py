"""App Store Connect 의 칸을 채운다: python tools/appstore.py check | plan | apply [info|rating|price|iap|shots|review]

check = 넣을 글과 그림이 규격에 맞는지만 본다 (열쇠 없이). plan = 지금 값과 견주어 무엇이 바뀌는지만 보인다. apply = 넣는다 (심사에 내지는 않는다).
beta <판 번호> [apply] = 바깥 테스터에게 여는 판: 소개 · 시험할 것 · 묶음을 넣고 **베타 심사에 낸다** (apply 가 없으면 보이기만). 판은 ios_run.sh --open 으로 올린 것, 글은 store/appstore/beta.json.
열쇠: App Store Connect → 사용자 및 액세스 → 통합 → App Store Connect API (역할: 앱 관리자). 저장소 밖에 둔다:
  ~/.5min/appstore.json = { "issuer_id": "…", "key_id": "…" } · ~/.5min/AuthKey_<key_id>.p8
글의 원본: 이름 · 설명 = docs/STORE_LISTING_*.md, 나머지 선택 = store/appstore/app.json, 상품 = data/source/shop.csv + texts.csv, 그림 = store/appstore/shots/<언어>/*.png
개인정보 라벨은 Apple 이 API 를 열어 두지 않아 사람이 고른다 (docs/APPSTORE.md 5장).
"""
import base64, csv, hashlib, json, os, re, struct, subprocess, sys, time, urllib.error, urllib.request
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
ROOT = Path(__file__).resolve().parents[1]
HOME = Path(os.environ.get("FIVEMIN_HOME", Path.home() / ".5min"))
HOST = "https://api.appstoreconnect.apple.com"
APP = json.loads((ROOT / "store/appstore/app.json").read_text(encoding="utf-8"))
SHOTS = ROOT / "store/appstore/shots"
SHOT_KIND, SHOT_SIZES = "APP_IPHONE_67", {(1320, 2868), (1290, 2796), (1260, 2736)}
LISTING = {"ko": None, "en-US": "en-US", "ja": "ja-JP", "zh-Hans": "zh-CN", "zh-Hant": "zh-TW"}
TEXT_COLUMN = {"ko": 1, "en-US": 2, "ja": 3, "zh-Hans": 4}
PARTS = ("info", "rating", "price", "iap", "shots", "review")
LIMITS = {"name": 30, "subtitle": 30, "keywords": 100, "description": 4000, "promo": 170}


def plain(text):
    """App Store 는 설명에 그림 문자를 받지 않는다 (409 invalid characters): 줄 앞의 체크는 점, 줄 앞의 그림은 네모, 글 사이의 그림은 뺀다"""
    art = "[\U0001F000-\U0001FAFF\u2300-\u23FF\u2600-\u27BF]\ufe0f?"
    text = re.sub("(?m)^\u2714\ufe0f?", "•", text)
    text = re.sub(f"(?m)^{art}", "■", text)
    return re.sub(f" ?{art}|[\ufe0f\u200d]", "", text)


def listing(locale):
    """스토어 등록정보 문서에서 이름과 설명"""
    if locale == "ko":
        text, name, body = (ROOT / "docs/STORE_LISTING_KO.md").read_text(encoding="utf-8"), r"## 앱 이름[^\n]*\n+([^\n]+)", r"## 자세한 설명[^\n]*\n+(.*?)(?=\n## |\Z)"
    else:
        whole = (ROOT / "docs/STORE_LISTING_GLOBAL.md").read_text(encoding="utf-8")
        text = re.search(rf"(?ms)^## {LISTING[locale]}\n(.*?)(?=^## |\Z)", whole)[1]
        name, body = r"### 앱 이름\n+([^\n]+)", r"### 자세한 설명\n+(.*?)(?=\n### |\Z)"
    return {"name": re.search(name, text)[1].strip(), "description": plain(re.search(body, text, re.S)[1].strip()),
            "subtitle": APP["subtitle"][locale], "keywords": APP["keywords"][locale], "promo": APP["promo"][locale]}


def products():
    rows = list(csv.reader(l for l in (ROOT / "data/source/shop.csv").read_text(encoding="utf-8").splitlines() if not l.startswith("#")))
    texts = {r[0]: r for r in csv.reader((ROOT / "data/source/texts.csv").read_text(encoding="utf-8").splitlines()) if len(r) > 4}
    prefix = json.loads((ROOT / "data/config/balance.json").read_text(encoding="utf-8"))["shop"]["apple"]["prefix"]
    for row in (dict(zip(rows[0], r)) for r in rows[1:] if r):
        if row["pay"] != "krw":
            continue
        names = {}
        for locale, column in TEXT_COLUMN.items():
            own = texts.get(f"shop.{row['id']}.name")
            names[locale] = own[column] if own else texts["shop.gems"][column].replace("%s", f"{int(row['gems']) + int(row['bonus']):,}")
        hant = APP["iap_hant"]
        names["zh-Hant"] = hant[row["id"]] if row["id"] in hant else hant["gems"].replace("%s", f"{int(row['gems']) + int(row['bonus']):,}")
        yield {"id": prefix + row["id"], "kind": "NON_CONSUMABLE" if row["once"] == "true" else "CONSUMABLE", "won": int(row["price"]), "names": names, "words": APP["iap"].get(row["id"], {})}


def picture_size(path):
    head = path.read_bytes()[:26]
    return struct.unpack(">II", head[16:24]) if head[:8] == b"\x89PNG\r\n\x1a\n" else (0, 0)


def shots(locale):
    return sorted((SHOTS / locale).glob("*.png"))


def check():
    wrong = []
    for locale in LISTING:
        for key, value in listing(locale).items():
            if not value or len(value) > LIMITS[key]:
                wrong.append(f"{locale} {key}: {len(value)}자 (1 ~ {LIMITS[key]})")
            if re.search(r"google play|android|안드로이드|구글 플레이", value, re.I):
                wrong.append(f"{locale} {key}: 다른 장터의 이름이 들어 있다 (지침 2.3.10)")
        found = shots(locale)
        # 다른 언어에 그림이 없으면 App Store 가 기본 언어(한국어)의 그림을 보여 준다
        if len(found) > 10 or (locale == "ko" and not found):
            wrong.append(f"{locale} 스크린샷 {len(found)}장 (1 ~ 10) → store/appstore/shots/{locale}/")
        wrong += [f"{path.relative_to(ROOT)}: {picture_size(path)} 는 6.9인치 규격이 아니다" for path in found if picture_size(path) not in SHOT_SIZES]
    for one in products():
        for locale, name in one["names"].items():
            words = one["words"].get(locale, "")
            if not 2 <= len(name) <= 30 or not 1 <= len(words) <= 45:
                wrong.append(f"{one['id']} {locale}: 이름 {len(name)}자 (2 ~ 30) · 설명 {len(words)}자 (1 ~ 45)")
    if not (SHOTS / "iap.png").exists():
        wrong.append("상품 심사용 그림이 없다 → store/appstore/shots/iap.png (상점 화면)")
    return wrong


class Connect:
    def __init__(self, write):
        self.write, self.token, self.until, self.changes = write, "", 0, 0
        keys = json.loads((HOME / "appstore.json").read_text(encoding="utf-8"))
        self.issuer, self.key = keys["issuer_id"], keys["key_id"]

    def sign(self):
        if time.time() < self.until - 60:
            return self.token
        self.until = int(time.time()) + 1100
        pack = lambda value: base64.urlsafe_b64encode(json.dumps(value).encode()).rstrip(b"=")
        text = pack({"alg": "ES256", "kid": self.key, "typ": "JWT"}) + b"." + pack({"iss": self.issuer, "iat": int(time.time()), "exp": self.until, "aud": "appstoreconnect-v1"})
        der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(HOME / f"AuthKey_{self.key}.p8")], input=text, capture_output=True, check=True).stdout
        at, halves = 2, []
        for _ in range(2):
            size = der[at + 1]
            halves.append(der[at + 2:at + 2 + size].lstrip(b"\0").rjust(32, b"\0"))
            at += 2 + size
        self.token = (text + b"." + base64.urlsafe_b64encode(b"".join(halves)).rstrip(b"=")).decode()
        return self.token

    def call(self, method, path, body=None):
        ask = urllib.request.Request(path if path.startswith("http") else HOST + path, method=method, data=None if body is None else json.dumps(body).encode(),
                                     headers={"Authorization": "Bearer " + self.sign(), "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(ask, timeout=60) as got:
                raw = got.read()
        except urllib.error.HTTPError as err:
            why = err.read().decode("utf-8", "replace")
            try:
                why = " / ".join(f"{e.get('title')}: {e.get('detail')}" for e in json.loads(why)["errors"])
            except (ValueError, KeyError):
                pass
            raise RuntimeError(f"{method} {path.split('?')[0]} → {err.code} {why}") from None
        return json.loads(raw) if raw else {}

    def get(self, path):
        return self.call("GET", path).get("data")

    def every(self, path):
        while path:
            page = self.call("GET", path)
            yield from page["data"]
            path = page.get("links", {}).get("next")

    def priced(self, path, kind):
        """값이 정해졌는가. 정하기 전에도 빈 가격표가 오므로 안에 든 값까지 본다"""
        try:
            table = self.get(path)
            return bool(table and self.get(f"/v1/{kind}/{table['id']}/manualPrices?limit=1"))
        except RuntimeError as why:
            if "→ 404" in str(why):
                return False
            raise

    def change(self, what, method, path, body=None):
        """쓰는 일은 모두 여기를 지난다: plan 이면 적기만 한다"""
        self.changes += 1
        print(("  ✎ " if self.write else "  · ") + what)
        return self.call(method, path, body) if self.write else {}

    def fill(self, what, kind, row, attributes, links=None, home=""):
        """없으면 만들고, 다른 칸만 고친다. 돌려주는 것 = 번호 (plan 에서 새로 만들 것은 "")"""
        links = {name: {"data": {"type": t, "id": i}} for name, (t, i) in (links or {}).items()}
        path = home or f"/v1/{kind}"
        if row is None:
            made = self.change(f"{what}: 새로", "POST", path, {"data": {"type": kind, "attributes": attributes, "relationships": links}})
            return made.get("data", {}).get("id", "")
        now = row.get("attributes") or {}
        differ = {k: v for k, v in attributes.items() if now.get(k) != v}
        if differ:
            self.change(f"{what}: {', '.join(differ)}", "PATCH", f"{path}/{row['id']}", {"data": {"type": kind, "id": row["id"], "attributes": differ}})
        return row["id"]


def app_of(c):
    found = c.get(f"/v1/apps?filter[bundleId]={APP['bundle']}")
    if not found:
        sys.exit(f"{APP['bundle']} 앱이 없다 → App Store Connect 에서 먼저 만든다")
    return found[0]


def draft_of(c, app):
    """고칠 수 있는 버전 (없으면 만든다)"""
    for one in c.get(f"/v1/apps/{app}/appStoreVersions?filter[platform]=IOS&limit=20"):
        if one["attributes"].get("appVersionState", one["attributes"].get("appStoreState")) in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"):
            return one
    return None


def by_locale(rows):
    return {row["attributes"]["locale"]: row for row in rows}


def put_info(c, app):
    c.fill("앱: 콘텐츠 권리 · 환불 알림 주소", "apps", app, {"contentRightsDeclaration": APP["content_rights"], "subscriptionStatusUrl": APP["urls"]["notify"], "subscriptionStatusUrlVersion": "V2",
                                                 "subscriptionStatusUrlForSandbox": APP["urls"]["notify"], "subscriptionStatusUrlVersionForSandbox": "V2"})
    info = info_of(c, app)
    names = by_locale(c.every(f"/v1/appInfos/{info['id']}/appInfoLocalizations"))
    for locale in LISTING:
        text = listing(locale)
        c.fill(f"{locale} 이름 · 부제", "appInfoLocalizations", names.get(locale), {**({} if locale in names else {"locale": locale}), "name": text["name"], "subtitle": text["subtitle"], "privacyPolicyUrl": APP["urls"]["privacy"]}, {"appInfo": ("appInfos", info["id"])})
    want = {"primaryCategory": APP["category"]["primary"], "primarySubcategoryOne": APP["category"]["one"], "primarySubcategoryTwo": APP["category"]["two"]}
    now = c.call("GET", f"/v1/appInfos/{info['id']}?include={','.join(want)}")["data"].get("relationships", {})
    if any(((now.get(k) or {}).get("data") or {}).get("id") != v for k, v in want.items()):
        c.change(f"카테고리: {' · '.join(want.values())}", "PATCH", f"/v1/appInfos/{info['id']}", {"data": {"type": "appInfos", "id": info["id"], "relationships": {k: {"data": {"type": "appCategories", "id": v}} for k, v in want.items()}}})
    draft = draft_of(c, app["id"])
    version = c.fill(f"버전 {APP['version']}", "appStoreVersions", draft, {**({} if draft else {"platform": "IOS"}), "versionString": APP["version"], "copyright": APP["copyright"], "releaseType": APP["release"]}, {"app": ("apps", app["id"])})
    texts = by_locale(c.every(f"/v1/appStoreVersions/{version}/appStoreVersionLocalizations")) if version else {}
    for locale in LISTING:
        text = listing(locale)
        c.fill(f"{locale} 설명 · 키워드", "appStoreVersionLocalizations", texts.get(locale), {**({} if locale in texts else {"locale": locale}), "description": text["description"], "keywords": text["keywords"], "promotionalText": text["promo"], "supportUrl": APP["urls"]["support"], "marketingUrl": APP["urls"]["marketing"]},
               {"appStoreVersion": ("appStoreVersions", version)})


def info_of(c, app):
    rows = c.get(f"/v1/apps/{app['id']}/appInfos")
    return next((r for r in rows if r["attributes"].get("state", r["attributes"].get("appStoreState")) != "READY_FOR_DISTRIBUTION"), rows[0])


def put_rating(c, app):
    row = c.get(f"/v1/appInfos/{info_of(c, app)['id']}/ageRatingDeclaration")
    c.fill("연령 설문", "ageRatingDeclarations", row, APP["rating"])


def put_price(c, app):
    if not c.priced(f"/v1/apps/{app['id']}/appPriceSchedule", "appPriceSchedules"):
        free = next((p for p in c.every(f"/v1/apps/{app['id']}/appPricePoints?filter[territory]=KOR&limit=200") if float(p["attributes"]["customerPrice"]) == 0), None)
        if free is None:
            raise RuntimeError("0원 가격을 찾지 못함")
        c.change("값: 무료", "POST", "/v1/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {"app": {"data": {"type": "apps", "id": app["id"]}}, "baseTerritory": {"data": {"type": "territories", "id": "KOR"}},
                 "manualPrices": {"data": [{"type": "appPrices", "id": "${free}"}]}}}, "included": [{"type": "appPrices", "id": "${free}", "attributes": {"startDate": None}, "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]})
    try:
        sold = c.get(f"/v1/apps/{app['id']}/appAvailabilityV2")
    except RuntimeError:
        sold = None
    if sold:
        for place in c.every(f"/v2/appAvailabilities/{sold['id']}/territoryAvailabilities?include=territory&limit=200"):
            code = place["relationships"]["territory"]["data"]["id"]
            want = code not in APP["not_sold_in"]
            if place["attributes"]["available"] != want:
                c.change(f"판매 지역 {code}: {'넣음' if want else '뺌'}", "PATCH", f"/v1/territoryAvailabilities/{place['id']}", {"data": {"type": "territoryAvailabilities", "id": place["id"], "attributes": {"available": want}}})
        return
    codes = [t["id"] for t in c.every("/v1/territories?limit=200")]
    c.change(f"판매 지역: {len(codes)}곳 가운데 {', '.join(APP['not_sold_in'])} 빼고", "POST", "/v2/appAvailabilities", {"data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True}, "relationships": {"app": {"data": {"type": "apps", "id": app["id"]}},
             "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": "${%s}" % t} for t in codes]}}}, "included": [{"type": "territoryAvailabilities", "id": "${%s}" % t, "attributes": {"available": t not in APP["not_sold_in"]}, "relationships": {"territory": {"data": {"type": "territories", "id": t}}}} for t in codes]})


def put_iap(c, app):
    known = {row["attributes"]["productId"]: row for row in c.every(f"/v1/apps/{app['id']}/inAppPurchasesV2?limit=200")}
    codes = None
    for one in products():
        row = known.get(one["id"])
        if row and row["attributes"]["inAppPurchaseType"] != one["kind"]:
            raise RuntimeError(f"{one['id']} 의 종류가 {row['attributes']['inAppPurchaseType']} 로 등록돼 있다. 종류는 바꿀 수 없다")
        number = c.fill(one["id"], "inAppPurchases", row, {"name": one["names"]["en-US"], **({} if row else {"productId": one["id"], "inAppPurchaseType": one["kind"]})}, {"app": ("apps", app["id"])}, "/v2/inAppPurchases")
        texts = by_locale(c.every(f"/v2/inAppPurchases/{number}/inAppPurchaseLocalizations")) if row else {}
        for locale, name in one["names"].items():
            c.fill(f"  {locale} {name}", "inAppPurchaseLocalizations", texts.get(locale), {**({} if locale in texts else {"locale": locale}), "name": name, "description": one["words"][locale]}, {"inAppPurchaseV2": ("inAppPurchases", number)})
        if not number:
            print(f"  · {one['id']}: 값 {one['won']:,}원 · 판매 지역 · 심사용 그림")
            continue
        if not c.priced(f"/v2/inAppPurchases/{number}/iapPriceSchedule", "inAppPurchasePriceSchedules"):
            points = list(c.every(f"/v2/inAppPurchases/{number}/pricePoints?filter[territory]=KOR&limit=8000"))
            near = min(points, key=lambda p: abs(float(p["attributes"]["customerPrice"]) - one["won"]))
            cost = float(near["attributes"]["customerPrice"])
            c.change(f"{one['id']}: 값 {cost:,.0f}원" + ("" if cost == one["won"] else f" (표는 {one['won']:,}원, 가장 가까운 값)"), "POST", "/v1/inAppPurchasePriceSchedules", {"data": {"type": "inAppPurchasePriceSchedules", "relationships": {"inAppPurchase": {"data": {"type": "inAppPurchases", "id": number}},
                     "baseTerritory": {"data": {"type": "territories", "id": "KOR"}}, "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${one}"}]}}}, "included": [{"type": "inAppPurchasePrices", "id": "${one}", "attributes": {"startDate": None}, "relationships": {
                     "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": number}}, "inAppPurchasePricePoint": {"data": {"type": "inAppPurchasePricePoints", "id": near["id"]}}}}]})
        try:
            sold = c.get(f"/v2/inAppPurchases/{number}/inAppPurchaseAvailability")
        except RuntimeError:
            sold = None
        if not sold:
            codes = codes or [t["id"] for t in c.every("/v1/territories?limit=200") if t["id"] not in APP["not_sold_in"]]
            c.change(f"{one['id']}: 판매 지역 {len(codes)}곳", "POST", "/v1/inAppPurchaseAvailabilities", {"data": {"type": "inAppPurchaseAvailabilities", "attributes": {"availableInNewTerritories": True}, "relationships": {"inAppPurchase": {"data": {"type": "inAppPurchases", "id": number}},
                     "availableTerritories": {"data": [{"type": "territories", "id": t} for t in codes]}}}})
        try:
            seen = c.get(f"/v2/inAppPurchases/{number}/appStoreReviewScreenshot")
        except RuntimeError:
            seen = None
        if not seen:
            upload(c, f"{one['id']}: 심사용 그림", "inAppPurchaseAppStoreReviewScreenshots", SHOTS / "iap.png", {"inAppPurchaseV2": ("inAppPurchases", number)})


def upload(c, what, kind, path, links):
    """자리를 잡고 → 조각으로 올리고 → 지문을 알린다"""
    raw = path.read_bytes()
    made = c.change(what, "POST", f"/v1/{kind}", {"data": {"type": kind, "attributes": {"fileName": path.name, "fileSize": len(raw)}, "relationships": {n: {"data": {"type": t, "id": i}} for n, (t, i) in links.items()}}})
    if not c.write:
        return
    for part in made["data"]["attributes"]["uploadOperations"]:
        ask = urllib.request.Request(part["url"], method=part["method"], data=raw[part["offset"]:part["offset"] + part["length"]], headers={h["name"]: h["value"] for h in part["requestHeaders"]})
        urllib.request.urlopen(ask, timeout=120).read()
    c.call("PATCH", f"/v1/{kind}/{made['data']['id']}", {"data": {"type": kind, "id": made["data"]["id"], "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(raw).hexdigest()}}})


def put_shots(c, app):
    draft = draft_of(c, app["id"])
    if draft is None:
        print("  · 스크린샷: 버전을 먼저 만든다 (apply info)")
        return
    texts = by_locale(c.every(f"/v1/appStoreVersions/{draft['id']}/appStoreVersionLocalizations"))
    for locale in LISTING:
        if locale not in texts:
            print(f"  · {locale} 스크린샷: 글을 먼저 넣는다 (apply info)")
            continue
        page = c.call("GET", f"/v1/appStoreVersionLocalizations/{texts[locale]['id']}/appScreenshotSets?include=appScreenshots&limit=50")
        group = next((s for s in page["data"] if s["attributes"]["screenshotDisplayType"] == SHOT_KIND), None)
        marks = {p["id"]: p["attributes"].get("sourceFileChecksum") for p in page.get("included", []) if p["type"] == "appScreenshots"}
        have = [marks.get(p["id"]) for p in ((group or {}).get("relationships", {}).get("appScreenshots", {}).get("data") or [])]
        want = [hashlib.md5(p.read_bytes()).hexdigest() for p in shots(locale)]
        if have == want or not want:
            continue
        if group:
            c.change(f"{locale} 스크린샷: 옛 {len(have)}장 지움", "DELETE", f"/v1/appScreenshotSets/{group['id']}")
        made = c.change(f"{locale} 스크린샷: 새 묶음", "POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": SHOT_KIND}, "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": texts[locale]["id"]}}}}})
        for path in shots(locale):
            upload(c, f"{locale} {path.name}", "appScreenshots", path, {"appScreenshotSet": ("appScreenshotSets", made.get("data", {}).get("id", ""))})


def put_review(c, app):
    draft = draft_of(c, app["id"])
    if draft is None:
        print("  · 심사 메모: 버전을 먼저 만든다 (apply info)")
        return
    try:
        row = c.get(f"/v1/appStoreVersions/{draft['id']}/appStoreReviewDetail")
    except RuntimeError:
        row = None
    c.fill("심사 연락처 · 메모", "appStoreReviewDetails", row, APP["review"], {"appStoreVersion": ("appStoreVersions", draft["id"])})


def put_beta(c, app, number):
    """바깥 테스터 묶음에 그 판을 넣고 베타 심사에 낸다. 판 번호를 꼭 적는다: 다른 판이 나가지 않게"""
    beta = json.loads((ROOT / "store/appstore/beta.json").read_text(encoding="utf-8"))
    builds = c.get(f"/v1/builds?filter[app]={app['id']}&filter[version]={number}&limit=1")
    if not builds:
        raise RuntimeError(f"판 {number} 이 아직 없다 (올린 뒤 Apple 이 처리하는 데 몇 분 ~ 한 시간)")
    build, about = builds[0], builds[0]["attributes"]
    if about["processingState"] != "VALID" or about["buildAudienceType"] != "APP_STORE_ELIGIBLE":
        raise RuntimeError(f"판 {number}: {about['processingState']} · {about['buildAudienceType']} (안쪽 전용으로 올린 판은 열 수 없다 → ios_run.sh --open)")
    rows = by_locale(c.every(f"/v1/apps/{app['id']}/betaAppLocalizations"))
    for locale, words in beta["description"].items():
        c.fill(f"베타 소개 {locale}", "betaAppLocalizations", rows.get(locale), {"description": words, "feedbackEmail": beta["feedback"], "marketingUrl": APP["urls"]["marketing"], "privacyPolicyUrl": APP["urls"]["privacy"],
               **({} if rows.get(locale) else {"locale": locale})}, {} if rows.get(locale) else {"app": ("apps", app["id"])})
    rows = by_locale(c.every(f"/v1/builds/{build['id']}/betaBuildLocalizations"))
    for locale, words in beta["whats_new"].items():
        c.fill(f"시험할 것 {locale}", "betaBuildLocalizations", rows.get(locale), {"whatsNew": words, **({} if rows.get(locale) else {"locale": locale})}, {} if rows.get(locale) else {"build": ("builds", build["id"])})
    c.fill("베타 심사 연락처 · 메모", "betaAppReviewDetails", c.get(f"/v1/apps/{app['id']}/betaAppReviewDetail"), {**APP["review"], "notes": APP["review"]["notes"] + "\n\n" + beta["notes_more"]})
    groups = [g for g in c.every(f"/v1/apps/{app['id']}/betaGroups") if g["attributes"]["name"] == beta["group"] and not g["attributes"]["isInternalGroup"]]
    group = c.fill(f"바깥 묶음 「{beta['group']}」", "betaGroups", groups[0] if groups else None, {"name": beta["group"]}, {} if groups else {"app": ("apps", app["id"])})
    if not group or number not in [b["attributes"]["version"] for b in c.every(f"/v1/betaGroups/{group}/builds")]:
        c.change(f"묶음에 판 {number}", "POST", f"/v1/betaGroups/{group}/relationships/builds", {"data": [{"type": "builds", "id": build["id"]}]})
    sent = c.get(f"/v1/betaAppReviewSubmissions?filter[build]={build['id']}")
    if not sent:
        c.change(f"판 {number} 을 베타 심사에 낸다", "POST", "/v1/betaAppReviewSubmissions", {"data": {"type": "betaAppReviewSubmissions", "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}}})
        sent = c.get(f"/v1/betaAppReviewSubmissions?filter[build]={build['id']}")
    for one in sent or []:
        print(f"  베타 심사: {one['attributes']['betaReviewState']} · 낸 때 {one['attributes'].get('submittedDate')}")


def main() -> int:
    if sys.argv[1:2] == ["beta"]:
        if len(sys.argv) < 3 or not sys.argv[2].isdigit():
            sys.exit("쓰는 법: appstore.py beta <판 번호> [apply]")
        c = Connect(sys.argv[3:] == ["apply"])
        try:
            put_beta(c, app_of(c), sys.argv[2])
        except RuntimeError as why:
            print(f"✗ 멈춤 (넣은 것은 남아 있다): {why}")
            return 1
        return 0
    do, picks = (sys.argv[1] if len(sys.argv) > 1 else "check"), sys.argv[2:] or list(PARTS)
    if do not in ("check", "plan", "apply") or any(p not in PARTS for p in picks):
        sys.exit(__doc__)
    wrong = check()
    for line in wrong:
        print("✗ " + line)
    if do == "check":
        print("규격에 맞는다" if not wrong else f"고칠 것 {len(wrong)}")
        return len(wrong)
    if wrong and do == "apply" and set(picks) & {"info", "iap", "shots"}:
        sys.exit("규격에 맞지 않는 것이 있어 넣지 않는다")
    c = Connect(do == "apply")
    app = app_of(c)
    print(f"앱 {app['attributes']['name']} · https://apps.apple.com/app/id{app['id']}")
    for part in picks:
        print(part)
        try:
            globals()["put_" + part](c, app)
        except RuntimeError as why:
            print(f"✗ {part} 에서 멈춤 (넣은 것은 남아 있다. 고치고 다시 돌리면 이어서 한다): {why}")
            return 1
    print(f"{'넣은 것' if c.write else '바뀔 것'} {c.changes}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
