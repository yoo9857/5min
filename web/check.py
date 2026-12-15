#!/usr/bin/env python3
"""웹사이트 검사 — 배포 전에. python web/check.py [--release]
- 모든 페이지의 data-i18n / data-i18n-attr 키가 i18n/{en,ja,zh}.json 에 다 있는지, 안 쓰는 키는 없는지
- 페이지 안의 /경로 링크 · 그림이 실제 파일로 있는지
- --release: 노란 TODO 표시(class="todo")가 남아 있으면 실패 (개인정보 처리방침 · 지원 메일 등)
"""
import json, re, sys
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

for w in warnings:
    print("경고:", w)
for p in problems:
    print("✗", p)
print(f"페이지 {len(pages)}개 · 번역 키 {len(used)}개 · " + ("통과" if not problems else f"문제 {len(problems)}건"))
sys.exit(1 if problems else 0)
