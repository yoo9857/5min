#!/usr/bin/env python3
"""웹사이트 검사 — 배포 전에. python web/check.py [--release]
- 모든 페이지의 data-i18n / data-i18n-attr 키가 i18n/{en,ja,zh}.json 에 다 있는지, 안 쓰는 키는 없는지
- 페이지 안의 /경로 링크 · 그림이 실제 파일로 있는지
- 서버 보안 설정이 막을 것(HTML 안의 스크립트 · 스타일, 허용하지 않은 주소)과 첫 페이지 글꼴에 빠진 글자가 없는지
- 검색: 언어별 첫 페이지(tools/web_pages.py)가 최신인지, 구조화 데이터(JSON-LD)가 맞는 JSON 인지, 언어 짝(hreflang)이 서로 맞는지
- --release: 노란 TODO 표시(class="todo")가 남아 있으면 실패 (개인정보 처리방침 · 지원 메일 등)
"""
import json, re, subprocess, sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")  # Windows 콘솔(cp949)은 ✗ 를 못 찍어 멈춘다
ROOT = Path(__file__).resolve().parent / "landing"
LANGS = ["en", "ja", "zh"]
release = "--release" in sys.argv
problems, warnings = [], []

pages = sorted(ROOT.rglob("*.html"))
used = set()
for page in pages:
    html = page.read_text(encoding="utf-8")
    rel = page.relative_to(ROOT)
    used |= set(re.findall(r'data-i18n="([^"]+)"', html))
    for spec in re.findall(r'data-i18n-attr="([^"]+)"', html):
        used |= {p.split(":")[1].strip() for p in spec.split(";")}
    for ref in re.findall(r'(?:href|src)="(/[^"#?]*)"', html):
        target = ROOT / ref.lstrip("/")
        if ref.endswith("/"):
            target = target / "index.html"
        if not target.exists():
            problems.append(f"{rel}: 없는 경로 {ref}")
    # 언어마다 다른 그림(data-i18n-img): 적힌 언어마다 파일이 있고 크기가 맞는지
    for tag in re.findall(r"<img[^>]*data-i18n-img=[^>]*>", html):
        sizes = dict(p.split(":") for p in re.search(r'data-i18n-img="([^"]+)"', tag).group(1).split())
        now = re.search(r'src="[^"]*-(ko|en|ja|zh)-\d+\.', tag).group(1)  # 언어별 첫 페이지는 그 언어 그림이 박혀 있다
        for ref in re.findall(r'(/[^\s",]+-(?:ko|en|ja|zh)-\d+\.\w+)', tag):
            for lang in sizes:
                f = ROOT / re.sub(r"-(ko|en|ja|zh)-(\d+)\.", rf"-{lang}-\2.", ref).lstrip("/")
                if not f.exists():
                    problems.append(f"{rel}: {lang} 그림 없음 {f.relative_to(ROOT).as_posix()}")
        if sizes.get(now) != "x".join(re.search(r'width="(\d+)" height="(\d+)"', tag).groups()):
            problems.append(f"{rel}: data-i18n-img 의 {now} 크기가 width · height 와 다르다")
    todos = len(re.findall(r'class="todo"', html))
    if todos:
        (problems if release else warnings).append(f"{rel}: TODO {todos}개 남음")

# sitemap.xml: 실제 페이지(404 빼고)가 모두 있고, 없는 페이지는 없다
site = ROOT / "sitemap.xml"
listed = set(re.findall(r"<loc>https://5defense\.com(/[^<]*)</loc>", site.read_text(encoding="utf-8"))) if site.exists() else set()
actual = {"/" + p.relative_to(ROOT).parent.as_posix().strip(".") + ("/" if p.parent != ROOT else "") for p in pages if p.name == "index.html"}
actual = {a.replace("//", "/") for a in actual}
for path in sorted(actual - listed):
    problems.append(f"sitemap.xml: 페이지 {path} 가 빠졌다")
for path in sorted(listed - actual):
    problems.append(f"sitemap.xml: 없는 페이지 {path}")

for lang in LANGS:
    path = ROOT / "i18n" / f"{lang}.json"
    keys = set(json.loads(path.read_text(encoding="utf-8")))
    for k in sorted(used - keys):
        problems.append(f"i18n/{lang}.json: 키 없음 {k}")
    for k in sorted(keys - used):
        problems.append(f"i18n/{lang}.json: 안 쓰는 키 {k}")

# 서버 보안 설정(server/deploy/Caddyfile 의 Content-Security-Policy)은 HTML 안의 스크립트 · 스타일과 허용하지 않은 주소를 막는다 — 내 컴퓨터에서는 보이고 실제 사이트에서만 빠진다
for page in pages:
    html, rel = page.read_text(encoding="utf-8"), page.relative_to(ROOT)
    if re.search(r'<script(?![^>]*\b(?:src=|type="application/ld\+json"))[^>]*>', html):
        problems.append(f"{rel}: HTML 안의 <script> 는 서버가 막는다 → js 파일로")
    if re.search(r"<[^>]+\sstyle=", html) or "<style" in html:
        problems.append(f"{rel}: HTML 안의 style 은 서버가 막는다 → css 파일로")
    for url in re.findall(r'<(?:link[^>]*rel="stylesheet"[^>]*href|script[^>]*src)="https://([^/"]+)', html):
        if url != "fonts.googleapis.com":
            problems.append(f"{rel}: {url} 은 서버가 막는다")

# 첫 페이지 글꼴(fonts/*.woff2)은 쓰는 글자만 담았다 — 글을 고치면 빠진 글자가 생긴다
try:
    from fontTools.ttLib import TTFont
    sys.path.insert(0, str(ROOT.parents[1] / "tools"))
    from web_fonts import used as font_chars
    for font in sorted((ROOT / "fonts").glob("*.woff2")):
        missing = [c for c in font_chars() if ("가" <= c <= "힣" or c.isalnum() and c < "\u0250") and ord(c) not in TTFont(font).getBestCmap()]
        if missing:
            problems.append(f"fonts/{font.name}: 없는 글자 {''.join(missing)[:40]} → python tools/web_fonts.py")
except ImportError:
    warnings.append("fontTools 가 없어 글꼴의 빠진 글자는 보지 못했다 (pip install fonttools brotli)")

# 검색 · AI 답변: 언어별 첫 페이지 · 구조화 데이터 · 언어 짝
r = subprocess.run([sys.executable, "-X", "utf8", str(ROOT.parents[1] / "tools" / "web_pages.py"), "--check"], capture_output=True, text=True, encoding="utf-8")
if r.returncode:
    problems.append("언어별 첫 페이지가 오래됨 → python tools/web_pages.py " + r.stdout.strip())
r = subprocess.run([sys.executable, "-X", "utf8", str(ROOT.parents[1] / "tools" / "web_hant.py"), "--check"], capture_output=True, text=True, encoding="utf-8")
if r.returncode:
    problems.append("번체 확률 페이지: " + r.stdout.strip())
homes = {}
for page in pages:
    html, rel = page.read_text(encoding="utf-8"), page.relative_to(ROOT)
    for block in re.findall(r'<script type="application/ld\+json">(.*?)</script>', html, re.S):
        try:
            json.loads(block)
        except ValueError as e:
            problems.append(f"{rel}: 구조화 데이터(JSON-LD)가 깨짐 — {e}")
    if 'data-home="' in html:
        canon = re.search(r'<link rel="canonical" href="([^"]+)"', html)
        alts = dict(re.findall(r'<link rel="alternate" hreflang="([^"]+)" href="([^"]+)"', html))
        if not canon or canon.group(1) not in alts.values():
            problems.append(f"{rel}: 주소(canonical)가 언어 짝(hreflang) 목록에 없다")
        homes[rel.as_posix()] = (canon.group(1) if canon else "", alts)
        for need in ("<title", 'name="description"', 'property="og:image"', 'property="og:locale"'):
            if need not in html:
                problems.append(f"{rel}: {need} 없음")
if len({json.dumps(a, sort_keys=True) for _, a in homes.values()}) > 1:
    problems.append("언어별 첫 페이지의 언어 짝(hreflang) 목록이 서로 다르다")

for w in warnings:
    print("경고:", w)
for p in problems:
    print("✗", p)
print(f"페이지 {len(pages)}개 · 번역 키 {len(used)}개 · " + ("통과" if not problems else f"문제 {len(problems)}건"))
sys.exit(1 if problems else 0)
