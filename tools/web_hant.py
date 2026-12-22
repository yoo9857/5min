"""번체 중국어(대만 · 홍콩) 확률 정보 페이지: 간체 페이지(web/landing/zh/rates, tools/web_rates.gd 가 만든다)를 글자 · 낱말 단위로 바꾼다.

사용: python tools/web_hant.py          → web/landing/zh-hant/rates/index.html
      python tools/web_hant.py --check  → 간체 페이지와 어긋나면 실패 (web/check.py 가 부른다)

왜: 대만 · 홍콩도 확률형 아이템의 확률 공개가 필요하고, 그곳은 번체를 쓴다. 게임 안 글은 아직 간체뿐이라 번역 표가 없다 →
    이 페이지에 실제로 나오는 글자만 표(CHARS)로 바꾼다. 확률 페이지에 새 글자가 나오면 --check 가 「표에 없는 간체 글자」로 알려 준다.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "web/landing/zh/rates/index.html"
OUT = ROOT / "web/landing/zh-hant/rates/index.html"

# 낱말 먼저 (대만에서 쓰는 말)
PHRASES = {"概率": "機率", "四舍五入": "四捨五入", "棱镜": "稜鏡", "游戏": "遊戲", "钟": "鐘", "内": "內", "隐私政策": "隱私權政策"}
# 게임 화면에 실제로 보이는 이름은 간체 그대로 (게임 안 글은 간체)
KEEP = ["【查看概率】"]
CHARS = dict(zip(
    "与两个丰为仪会传体兽农凤击则剑务单卫双发圣坚墙宝实审币师开录戏战摆数无时晓术机权条枪树梦测涡灯炉炽狮盘种简红线练结绯荆莲萤虚虫蜡观规训记诗该说质费赛车轨轮远连迟针铁铃锁锚锤锻镜长间阳际随隐页顶风飞骑髅鲁鲸齿龙云笔",
    "與兩個豐為儀會傳體獸農鳳擊則劍務單衛雙發聖堅牆寶實審幣師開錄戲戰擺數無時曉術機權條槍樹夢測渦燈爐熾獅盤種簡紅線練結緋荊蓮螢虛蟲蠟觀規訓記詩該說質費賽車軌輪遠連遲針鐵鈴鎖錨錘鍛鏡長間陽際隨隱頁頂風飛騎髏魯鯨齒龍雲筆",
))
# 간체에만 있는 글자 (표에 없으면 --check 가 알린다)
SIMPLIFIED_ONLY = set("与两个丰为仪会传体兽农凤击则剑务单卫双发圣坚墙宝实审币师开录戏战摆数无时晓术机权条枪树梦测涡灯炉炽狮盘种简红线练结绯荆莲萤虚虫蜡观规训记诗该说质费赛车轨轮远连迟针铁铃锁锚锤锻镜长间阳际随隐页顶风飞骑髅鲁鲸齿龙钟内云笔"
                      "这们来对时说过还样问应关头经现业产么让进动东车门马鸟鱼见贝页风")


def hant(text: str) -> str:
    keep = {f"\x00{i}\x00": k for i, k in enumerate(KEEP)}
    for token, word in keep.items():
        text = text.replace(word, token)
    for a, b in PHRASES.items():
        text = text.replace(a, b)
    text = "".join(CHARS.get(c, c) for c in text)
    for token, word in keep.items():
        text = text.replace(token, word)
    return text


def build() -> str:
    src = SRC.read_text(encoding="utf-8")
    # 사업자 정보(한국어 원문)와 주소는 바꾸지 않는다
    parts = re.split(r'(<p class="biz">.*?</p>|href="[^"]*"|<link [^>]*>)', src, flags=re.S)
    out = "".join(p if i % 2 else hant(p) for i, p in enumerate(parts))
    out = out.replace('<html lang="zh-Hans">', '<html lang="zh-Hant">', 1)
    out = out.replace('<link rel="canonical" href="https://5defense.com/zh/rates/">', '<link rel="canonical" href="https://5defense.com/zh-hant/rates/">', 1)
    out = out.replace('<meta property="og:url" content="https://5defense.com/zh/rates/">', '<meta property="og:url" content="https://5defense.com/zh-hant/rates/">', 1)
    out = out.replace('<a href="/zh/rates/" lang="zh-Hans" aria-current="true">', '<a href="/zh/rates/" lang="zh-Hans">', 1)
    out = out.replace('<a href="/zh-hant/rates/" lang="zh-Hant">', '<a href="/zh-hant/rates/" lang="zh-Hant" aria-current="true">', 1)
    out = out.replace('<a href="/terms/#zh">', '<a href="/terms/#zh-hant">', 1)
    out = out.replace('<a href="/zh/rates/">機率公示</a>', '<a href="/zh-hant/rates/">機率公示</a>', 1)
    out = re.sub(r'(<h1>[^<]*</h1>\n\t\t\t<p class="meta">[^<]*)</p>', r'\1（遊戲內文字目前為簡體中文。）</p>', out, count=1)
    out = out.replace("tools/web_rates.gd 가 게임의 뽑기 규칙과 글자표(texts.csv)로 만든다.", "tools/web_hant.py 가 간체 페이지(/zh/rates/)를 번체로 바꾼다.", 1)
    return out


def main() -> int:
    text = build()
    body = re.sub(r'<p class="biz">.*?</p>|href="[^"]*"|<link [^>]*>|<!--.*?-->', "", text, flags=re.S)
    left = sorted({c for c in body if c in SIMPLIFIED_ONLY} - set("".join(KEEP)))
    if left:
        print("표에 없는 간체 글자 → tools/web_hant.py CHARS 에 더한다:", "".join(left))
        return 1
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            print("번체 확률 페이지가 오래됨 → python tools/web_hant.py")
            return 1
        return 0
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print("만듦", OUT.relative_to(ROOT).as_posix())
    return 0


if __name__ == "__main__":
    sys.exit(main())
