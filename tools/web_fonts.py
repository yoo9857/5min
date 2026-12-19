"""웹사이트 첫 페이지 글꼴: 페이지에 실제로 쓰는 글자만 담은 woff2 를 만든다 (web/landing/fonts). 글을 고치면 다시 돌린다.

사용: python tools/web_fonts.py      (빠진 글자는 python web/check.py 가 알려 준다)

Pretendard 원본(OFL)은 저장소에 없다 → art/fonts/web/ 에 두 굵기를 둔다. Jua 는 게임 글꼴 그대로.
일본어 · 중국어 글꼴은 여기 없다 — 그 언어를 골랐을 때만 js/i18n.js 가 Google Fonts 를 부른다.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "web" / "landing"
FONTS = [("art/fonts/Jua-Regular.ttf", "jua.woff2"),
         ("art/fonts/web/Pretendard-Medium.ttf", "pretendard-500.woff2"),
         ("art/fonts/web/Pretendard-ExtraBold.otf", "pretendard-800.woff2")]


def used() -> str:
    """첫 페이지와 스크립트, 영어 번역에 나오는 글자 + 기본 영문 · 숫자 · 문장부호"""
    text = "".join((WEB / p).read_text(encoding="utf-8") for p in ("index.html", "js/home.js", "i18n/en.json"))
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
    text = re.sub(r"(^|\s)//[^\n]*", "", text)  # 설명문은 화면에 나오지 않는다
    return "".join(sorted({c for c in text if c >= " "} | {chr(c) for c in range(32, 127)} | set("·—–…“”‘’«»×✕▸©₩")))


def main() -> int:
    out = WEB / "fonts"
    out.mkdir(exist_ok=True)
    chars = used()
    for src, name in FONTS:
        subprocess.run([sys.executable, "-m", "fontTools.subset", str(ROOT / src), f"--text={chars}", f"--output-file={out / name}",
                        "--flavor=woff2", "--layout-features=kern,liga,palt", "--no-hinting", "--desubroutinize"], check=True)
        print(f"{name}: {(out / name).stat().st_size / 1024:.0f}KB")
    print(f"글자 {len(chars)}개")
    return 0


if __name__ == "__main__":
    sys.exit(main())
