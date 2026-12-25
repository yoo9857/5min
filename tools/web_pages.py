"""첫 페이지를 언어마다 진짜 페이지로 만든다 (검색 · AI 답변용). 한국어 원본을 고치면 다시 돌린다.

사용: python tools/web_pages.py          → web/landing/{en,ja,zh}/index.html · sitemap.xml · index.html 의 검색 정보 칸
      python tools/web_pages.py --check  → 만든 파일이 원본 · 번역과 어긋나면 실패 (web/check.py 가 부른다)

왜: 검색 로봇과 AI 답변 로봇(ChatGPT · Claude · Perplexity …)은 대부분 자바스크립트를 실행하지 않는다.
    화면에서 글자를 바꿔 끼우던 방식(js/i18n.js)으로는 외국어 내용이 그들에게 안 보인다 → 언어마다 글이 박힌 HTML 을 만든다.
원본: web/landing/index.html (한국어) + i18n/{en,ja,zh}.json. 만든 페이지는 손으로 고치지 않는다.
검색 정보 칸(<!-- seo --> … <!-- /seo -->): 주소 · 언어 짝(hreflang) · 공유 그림 · 구조화 데이터(JSON-LD: 사이트 · 회사 · 게임 · 자주 묻는 질문).
"""
import json
import re
import sys
from datetime import date
from html import unescape
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "web" / "landing"
SITE = "https://5defense.com"
LANGS = ["ko", "en", "ja", "zh"]
PATH = {"ko": "/", "en": "/en/", "ja": "/ja/", "zh": "/zh/"}
HREFLANG = {"ko": "ko", "en": "en", "ja": "ja", "zh": "zh-Hans"}
OG_LOCALE = {"ko": "ko_KR", "en": "en_US", "ja": "ja_JP", "zh": "zh_CN"}
OG_IMAGE = {"ko": "/img/og.jpg", "en": "/img/og-en.jpg", "ja": "/img/og-ja.jpg", "zh": "/img/og-zh.jpg"}
# 장르 이름은 그 나라 사람들이 실제로 찾는 말로 (2026-12 추천 글 · 스토어 순위의 표현: docs/WEB_LANDING.md 「검색」)
GENRE = {
    "ko": ["로그라이크 타워 디펜스", "타워 디펜스", "액션 디펜스"],
    "en": ["Roguelike tower defense", "Tower defense", "Action"],
    "ja": ["ローグライク タワーディフェンス", "タワーディフェンス", "アクション"],
    "zh": ["肉鸽塔防", "塔防", "动作"],
}
# 스토어 앱 이름 (docs/STORE_LISTING_*) — AI 가 스토어와 이 사이트를 같은 게임으로 잇게
STORE_NAME = {
    "ko": "5분만 버텨! : 로그라이크 타워 디펜스",
    "en": "Hold Out 5 Minutes! Defense",
    "ja": "5分だけ耐えろ！- ローグライクタワーディフェンス",
    "zh": "坚持5分钟！- 小勇者肉鸽塔防",
}
# 일본어 · 중국어 페이지는 그 글꼴을 처음부터 (한국어 · 영어 글꼴 미리 받기는 뺀다). js/i18n.js 의 FONTS 와 같다
FONT_CSS = {"ja": "M+PLUS+Rounded+1c:wght@500;800", "zh": "ZCOOL+KuaiLe"}
COMPANY = "사인포스트"  # 페이지 아래 사업자 정보와 같게
SUBPAGES = ["/support/", "/rates/", "/terms/", "/refund/", "/privacy/", "/ja/rates/", "/zh/rates/", "/zh-hant/rates/", "/ja/tokushoho/"]
# 외국어 첫 페이지의 바닥글: 고객 지원은 그 언어로 열고(?lang=), 약관 · 환불 · 개인정보는 그 언어 절(#), 확률은 그 언어 페이지로
FOOT = {
    lang: {"/support/": f"/support/?lang={lang}", "/terms/": f"/terms/#{lang}", "/refund/": f"/refund/#{lang}", "/privacy/": f"/privacy/#{lang}",
           "/rates/": "/rates/" if lang == "en" else f"/{lang}/rates/"}
    for lang in ("en", "ja", "zh")
}
TOKUSHOHO = '<a href="/ja/tokushoho/">特定商取引法に基づく表記</a>'
SEO_BLOCK = re.compile(r"<!-- seo -->.*?<!-- /seo -->\n", re.S)
# 공식 계정: store/social/profiles.json 의 주소가 채워진 것만 바닥글과 구조화 데이터(sameAs)에 (docs/COMMUNITY.md 「소셜 계정」)
SOCIAL_NAME = {"discord": "Discord", "x": "X", "instagram": "Instagram", "threads": "Threads", "facebook": "Facebook"}
SOCIAL = {k: v["url"] for k, v in json.loads((ROOT / "store/social/profiles.json").read_text(encoding="utf-8"))["accounts"].items() if v["url"]}
SOCIAL_BLOCK = re.compile(r"(<!-- social -->).*?(<!-- /social -->)", re.S)


def load(lang: str) -> dict:
    return {} if lang == "ko" else json.loads((WEB / "i18n" / f"{lang}.json").read_text(encoding="utf-8"))


def inner_end(html: str, tag: str, start: int) -> int:
    """start(여는 태그 바로 뒤)부터 같은 이름의 태그 짝을 세어 닫는 태그의 위치를 돌려준다."""
    depth, pos = 1, start
    pat = re.compile(rf"<(/?){tag}\b[^>]*>", re.I)
    while True:
        m = pat.search(html, pos)
        if not m:
            raise ValueError(f"<{tag}> 가 닫히지 않음 @{start}")
        if m.group(0).endswith("/>"):
            pos = m.end()
            continue
        depth += -1 if m.group(1) else 1
        if depth == 0:
            return m.start()
        pos = m.end()


def translate(html: str, d: dict, lang: str) -> str:
    """js/i18n.js 가 화면에서 하는 일을 미리: data-i18n 의 안쪽 글, data-i18n-attr 의 속성, data-i18n-img 의 그림."""
    out, pos = [], 0
    for m in re.finditer(r'<(\w+)\b[^>]*\sdata-i18n="([^"]+)"[^>]*>', html):
        if m.start() < pos:
            continue  # 바깥 요소를 이미 바꿨다
        end = inner_end(html, m.group(1), m.end())
        out.append(html[pos:m.end()])
        out.append(d.get(m.group(2), html[m.end():end]))
        pos = end
    html = "".join(out) + html[pos:]

    def attrs(m: re.Match) -> str:
        tag = m.group(0)
        for pair in re.search(r'data-i18n-attr="([^"]+)"', tag).group(1).split(";"):
            attr, key = (s.strip() for s in pair.split(":"))
            if key in d:
                val = d[key].replace("&", "&amp;").replace('"', "&quot;")
                tag = re.sub(rf'(\s{re.escape(attr)}=")[^"]*(")', lambda a: a.group(1) + val + a.group(2), tag, count=1)
        return tag

    html = re.sub(r'<[^>]*\sdata-i18n-attr="[^"]+"[^>]*>', attrs, html)

    def image(m: re.Match) -> str:
        tag = m.group(0)
        size = dict(p.split(":") for p in re.search(r'data-i18n-img="([^"]+)"', tag).group(1).split())
        if lang not in size:
            return tag
        w, h = size[lang].split("x")
        tag = re.sub(r"-(ko|en|ja|zh)-(\d+)\.", rf"-{lang}-\2.", tag)
        tag = re.sub(r'\swidth="\d+"', f' width="{w}"', tag, count=1)
        return re.sub(r'\sheight="\d+"', f' height="{h}"', tag, count=1)

    return re.sub(r'<img\b[^>]*\sdata-i18n-img="[^"]+"[^>]*>', image, html)


def text_of(html: str, key: str) -> str:
    m = re.search(rf'<(\w+)\b[^>]*\sdata-i18n="{re.escape(key)}"[^>]*>', html)
    raw = html[m.end():inner_end(html, m.group(1), m.end())]
    return re.sub(r"\s+", " ", unescape(re.sub(r"<[^>]+>", "", raw))).strip()


def meta_content(html: str, name: str) -> str:
    return unescape(re.search(rf'<meta name="{name}"[^>]*\scontent="([^"]*)"', html).group(1))


def seo_block(html: str, lang: str) -> str:
    """페이지(이미 그 언어로 바뀐 HTML)에서 이름 · 설명 · 질문을 읽어 검색 정보 칸을 만든다."""
    url = SITE + PATH[lang]
    names = {l: (text_of(SRC, "game.name") if l == "ko" else load(l)["game.name"]) for l in LANGS}
    name, desc = names[lang], meta_content(html, "description")
    faq = []
    for q in re.findall(r'<summary data-i18n="(faq\.q\d+)"', html):
        faq.append({"@type": "Question", "name": text_of(html, q),
                    "acceptedAnswer": {"@type": "Answer", "text": text_of(html, q.replace(".q", ".a"))}})
    graph = [
        {"@type": "WebSite", "@id": SITE + "/#website", "url": url, "name": name, "inLanguage": HREFLANG[lang],
         "alternateName": [n for l, n in names.items() if l != lang] + ["5defense"], "publisher": {"@id": SITE + "/#org"}},
        {"@type": "Organization", "@id": SITE + "/#org", "name": COMPANY, "url": SITE + "/", "logo": SITE + "/img/icon-512.png",
         "sameAs": list(SOCIAL.values())},
        {"@type": "VideoGame", "@id": SITE + "/#game", "name": name, "alternateName": [n for l, n in names.items() if l != lang] + list(STORE_NAME.values()),
         "url": url, "description": desc, "image": SITE + OG_IMAGE[lang], "genre": GENRE[lang],
         "gamePlatform": ["iOS", "Android"], "operatingSystem": "iOS, Android", "applicationCategory": "Game",
         "playMode": "SinglePlayer", "isAccessibleForFree": True, "inLanguage": [HREFLANG[l] for l in LANGS], "sameAs": list(SOCIAL.values()),
         "author": {"@id": SITE + "/#org"}, "publisher": {"@id": SITE + "/#org"}},
        {"@type": "FAQPage", "@id": url + "#faq", "inLanguage": HREFLANG[lang], "mainEntity": faq},
    ]
    ld = json.dumps({"@context": "https://schema.org", "@graph": graph}, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    lines = [f'<link rel="canonical" href="{url}">']
    lines += [f'<link rel="alternate" hreflang="{HREFLANG[l]}" href="{SITE}{PATH[l]}">' for l in LANGS]
    lines += [f'<link rel="alternate" hreflang="x-default" href="{SITE}{PATH["en"]}">',
              f'<meta property="og:url" content="{url}">',
              f'<meta property="og:locale" content="{OG_LOCALE[lang]}">']
    lines += [f'<meta property="og:locale:alternate" content="{OG_LOCALE[l]}">' for l in LANGS if l != lang]
    lines += [f'<meta property="og:image" content="{SITE}{OG_IMAGE[lang]}">',
              '<meta property="og:image:width" content="1200">', '<meta property="og:image:height" content="630">',
              f'<meta property="og:image:alt" content="{name}">',
              f'<meta name="twitter:image" content="{SITE}{OG_IMAGE[lang]}">',
              *([f'<meta name="twitter:site" content="@{SOCIAL["x"].rsplit("/", 1)[1]}">'] if "x" in SOCIAL else []),
              f'<script type="application/ld+json">{ld}</script>']
    return "<!-- seo -->\n" + "\n".join(lines) + "\n<!-- /seo -->\n"


def page(lang: str) -> str:
    html = SRC if lang == "ko" else translate(SRC, load(lang), lang)
    html = re.sub(r'<html lang="[^"]*"[^>]*>', f'<html lang="{HREFLANG[lang]}" data-home="{lang}">', html, count=1)
    # 머리말 언어 고르기: 지금 언어에 표시
    html = re.sub(r'(<a href="[^"]*" hreflang="[^"]*" lang="[^"]*" data-lang="(\w+)")( aria-current="true")?',
                  lambda m: m.group(1) + (' aria-current="true"' if m.group(2) == lang else ""), html)
    html = SEO_BLOCK.sub(lambda _: seo_block(html, lang), html, count=1)
    html = SOCIAL_BLOCK.sub(lambda m: m.group(1) + "".join(f'<a href="{SOCIAL[k]}" rel="me noopener">{SOCIAL_NAME[k]}</a>' for k in SOCIAL_NAME if k in SOCIAL) + m.group(2), html, count=1)
    if lang in FOOT:
        for old, new in FOOT[lang].items():
            html = re.sub(rf'(<a href="){re.escape(old)}(" data-i18n="nav\.\w+">)', lambda m: m.group(1) + new + m.group(2), html, count=1)
        if lang == "ja":
            html = re.sub(r'(<a href="/ja/rates/" data-i18n="nav\.rates">[^<]*</a>\n)(\t*)', lambda m: m.group(1) + m.group(2) + TOKUSHOHO + "\n" + m.group(2), html, count=1)
    if lang in FONT_CSS:
        html = re.sub(r'<link rel="preload" as="font"[^>]*>\n', "", html)
        font = (f'<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>\n'
                f'<link rel="stylesheet" data-font="{lang}" href="https://fonts.googleapis.com/css2?family={FONT_CSS[lang]}&amp;display=swap">\n')
        html = html.replace('<link rel="stylesheet" href="/css/site.css">\n', font + '<link rel="stylesheet" href="/css/site.css">\n', 1)
    if lang != "ko":
        html = re.sub(r"[ \t]*<!-- (?!/?seo -->).*?-->\n?", "", html, flags=re.S)  # 개발용 한국어 주석은 원본에만
        html = html.replace("<!doctype html>\n", "<!doctype html>\n<!-- 만든 파일: tools/web_pages.py (원본 index.html + i18n). 고치지 말 것 -->\n", 1)
    return html


def sitemap() -> str:
    today = date.today().isoformat()
    alt = "".join(f'\n\t\t<xhtml:link rel="alternate" hreflang="{HREFLANG[l]}" href="{SITE}{PATH[l]}"/>' for l in LANGS)
    alt += f'\n\t\t<xhtml:link rel="alternate" hreflang="x-default" href="{SITE}{PATH["en"]}"/>'
    rows = [f"\t<url><loc>{SITE}{PATH[l]}</loc><lastmod>{today}</lastmod>{alt}\n\t</url>" for l in LANGS]
    rows += [f"\t<url><loc>{SITE}{p}</loc></url>" for p in SUBPAGES]
    return ('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" '
            'xmlns:xhtml="http://www.w3.org/1999/xhtml">\n' + "\n".join(rows) + "\n</urlset>\n")


SRC = (WEB / "index.html").read_text(encoding="utf-8")


def main() -> int:
    check = "--check" in sys.argv
    files = {WEB / "index.html": page("ko")}
    files.update({WEB / l / "index.html": page(l) for l in LANGS[1:]})
    files[WEB / "sitemap.xml"] = sitemap()
    bad = []
    for f, text in files.items():
        old = f.read_text(encoding="utf-8") if f.exists() else ""
        if f.name == "sitemap.xml":  # 날짜만 다른 것은 같다고 본다
            old, cmp = re.sub(r"<lastmod>[^<]*</lastmod>", "", old), re.sub(r"<lastmod>[^<]*</lastmod>", "", text)
        else:
            cmp = text
        if old == cmp:
            continue
        rel = f.relative_to(ROOT).as_posix()
        if check:
            bad.append(rel)
        else:
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_text(text, encoding="utf-8", newline="\n")
            print("만듦", rel)
    if bad:
        print("오래됨 → python tools/web_pages.py:", ", ".join(bad))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
