"""링크를 보낼 때 뜨는 그림 (1200×630): 첫 화면 그림 + 그 언어의 금색 로고.  python store/web_kv/build_og.py
   → web/landing/img/og.jpg(한국어) · og-en.jpg · og-ja.jpg · og-zh.jpg (tools/web_pages.py 가 언어마다 연결)"""
from pathlib import Path
from PIL import Image
H = Path(__file__).resolve().parent; R = H.parents[1]
LOGO = {"ko": "art/app/logo_ko.png", "en": "art/app/raw/logo_en.png", "ja": "art/app/raw/logo_ja.png", "zh": "art/app/raw/logo_zh.png"}
base = Image.open(H / 'final/kv_wide.png').convert('RGB').resize((1209, 630), Image.LANCZOS).crop((9, 0, 1209, 630))
for lang, src in LOGO.items():
    og = base.copy(); logo = Image.open(R / src).convert('RGBA')
    w = 350 if lang != 'zh' else 305  # 중국어 로고는 더 네모나다 → 높이를 맞춘다
    logo = logo.resize((w, round(logo.height * w / logo.width)), Image.LANCZOS)
    og.paste(logo, (34 + (350 - w) // 2, 140), logo)
    out = R / 'web/landing/img' / ('og.jpg' if lang == 'ko' else f'og-{lang}.jpg')
    og.save(out, quality=90); print(out.name, logo.size)
