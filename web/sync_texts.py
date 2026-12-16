#!/usr/bin/env python3
"""웹 번역 맞추기: python web/sync_texts.py
- 페이지가 쓰는 키 중 게임에 이미 있는 말(data/source/texts.csv 의 키 — 용사 이름 · 소개, 챕터, 룬, 타워 부위 등)은 게임 번역을 그대로 i18n/{en,ja,zh}.json 에 넣는다.
  게임과 웹이 다르게 부르지 않게 (web/README.md "글 고치기"). 게임 글을 고치면 이것을 다시 돌린다.
- 어느 페이지도 쓰지 않는 키는 지운다.
- 게임에 없는 웹 전용 키는 손으로 쓴 번역을 그대로 둔다 (빠졌으면 web/check.py 가 알려 준다).
"""
import csv, json, re, sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
WEB = Path(__file__).resolve().parent / "landing"
TEXTS = Path(__file__).resolve().parent.parent / "data" / "source" / "texts.csv"
LANGS = {"en": 2, "ja": 3, "zh": 4}

used = set()
for page in WEB.rglob("*.html"):
    html = page.read_text(encoding="utf-8")
    used |= set(re.findall(r'data-i18n="([^"]+)"', html))
    for spec in re.findall(r'data-i18n-attr="([^"]+)"', html):
        used |= {p.split(":")[1].strip() for p in spec.split(";")}

game = {}
with TEXTS.open(encoding="utf-8-sig") as f:
    for row in csv.reader(f):
        if row and not row[0].startswith("#") and row[0] != "key":
            game[row[0]] = row

for lang, col in LANGS.items():
    path = WEB / "i18n" / f"{lang}.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    out = {}
    for key in sorted(used):
        if key in game and len(game[key]) > col and game[key][col]:
            out[key] = game[key][col]
        elif key in data:
            out[key] = data[key]
    dropped = sorted(set(data) - set(out))
    path.write_text(json.dumps(out, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8", newline="\n")
    from_game = sum(1 for k in out if k in game)
    print(f"{lang}: 키 {len(out)}개 (게임에서 {from_game}) · 지움 {len(dropped)}")
