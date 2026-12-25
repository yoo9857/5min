"""화면 글자 관리 (docs/TEXT_SYSTEM.md). 글자 표 = data/source/texts.csv (key · 언어 열 · note).

  python tools/texts.py status                 # 언어별 번역 진행률 (묶음별 빈 칸 수) + 안 쓰는 키
  python tools/texts.py check [--release]      # 구조 검사 (lint texts 와 같음). --release 는 빈 칸도 오류로 (출시 전 관문)
  python tools/texts.py sync                   # 데이터 표(chapters · stages)에 새로 생긴 항목의 키를 글자 표에 추가 (한국어는 표에서, 나머지는 빈 칸)
  python tools/texts.py export <언어> <파일.csv>  # 번역 맡길 파일: key · note · ko · en · <언어> (--missing 이면 빈 칸만)
  python tools/texts.py import <언어> <파일.csv>  # 번역 받은 파일을 글자 표에 합친다 (값 자리가 안 맞는 줄은 거절)

구조 검사 (오류 → lint 실패):
  key-format   키 이름은 소문자 · 숫자 · _ 를 점으로 이은 것 (묶음.이름)
  duplicate    같은 키가 두 번
  placeholder  %s · %d 의 개수 · 순서가 언어마다 다름 (실행 중 값이 엉뚱한 자리에 들어간다)
  undefined    코드가 T.t("키") 로 부르는데 표에 없음
  content      chapters · stages 의 항목인데 글자 표에 키가 없음 (→ sync) / 표에서 사라진 항목의 키가 남음
  language     balance.json locales 의 언어인데 열이 없음, 또는 lang.<언어> (언어 이름) 키가 없음
  glyph        그 언어 글꼴 묶음(balance.json fonts)에 없는 글자 — 화면에 네모로 나온다 (fontTools 가 있을 때만 검사, lang.* 는 그 언어 글꼴로 따로 그리므로 제외,
               balance.json fonts.system_ok 의 글자는 기기 글꼴에 맡기는 것으로 보고 통과)
빈 칸은 오류가 아니다: 게임이 영어 → 한국어 순으로 대신 보여 준다. status 로 세고, 출시 전에 check --release 로 막는다.
"""
import argparse, csv, io, json, re, sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / "data/source/texts.csv"
BALANCE = ROOT / "data/config/balance.json"
GAME = ROOT / "game"
KEY_RULE = re.compile(r"^[a-z0-9_]+(\.[a-z0-9_]+)+$")
SLOT = re.compile(r"%[sd]")
## 데이터 표의 글자를 언어별로 대신하는 키: 표 이름 → (키 묶음, 글자 칸들)
CONTENT = {"chapters": ("chapter", ["name", "title", "synopsis"]), "stages": ("stage", ["name", "synopsis"]),
           "monsters": ("monster", ["name"]),
           "tower_parts": ("part", ["name", "desc"]), "part_sets": ("set", ["name", "desc"]), "hero_towers": ("hero_tower", ["name"]),
           "wings": ("wing", ["name"])}
## 코드가 이름을 이어 붙여 부르는 묶음 (T.t("lang." + code)) — "안 쓰는 키" 로 세지 않는다
DYNAMIC_PREFIXES = ("lang.",)


def locales() -> list[str]:
    return [str(c) for c in json.loads(BALANCE.read_text(encoding="utf-8")).get("locales", ["ko"])]


def read_table() -> tuple[list[str], str, list[dict]]:
    """(열 이름들, 주석 줄들, 줄들)"""
    lines = TABLE.read_text(encoding="utf-8-sig").splitlines()
    comment = "\n".join(l for l in lines if l.startswith("#"))
    body = [l for l in lines if l.strip() and not l.startswith("#")]
    reader = csv.DictReader(body)
    return list(reader.fieldnames or []), comment, list(reader)


def write_table(columns: list[str], comment: str, rows: list[dict]) -> None:
    buf = io.StringIO()
    w = csv.writer(buf, lineterminator="\n")
    w.writerow(columns)
    head = buf.getvalue()
    buf = io.StringIO()
    w = csv.writer(buf, lineterminator="\n")
    for r in rows:
        w.writerow([r.get(c, "") or "" for c in columns])
    TABLE.write_text("﻿" + head + (comment + "\n" if comment else "") + buf.getvalue(), encoding="utf-8")


def data_rows(table: str) -> list[dict]:
    path = ROOT / "data/source" / f"{table}.csv"
    lines = [l for l in path.read_text(encoding="utf-8-sig").splitlines() if l.strip() and not l.startswith("#")]
    return list(csv.DictReader(lines))


def content_keys() -> dict[str, str]:
    """데이터 표에서 나와야 하는 키 → 한국어 원문"""
    out = {}
    for table, (group, fields) in CONTENT.items():
        for row in data_rows(table):
            for field in fields:
                if field in row:
                    out[f"{group}.{row['id']}.{field}"] = row[field]
    for path in sorted((ROOT / "data/config/maps").glob("*.json")):
        layout = json.loads(path.read_text(encoding="utf-8-sig"))
        for gate, data in layout.get("gates", {}).items():
            out[f"gate.{layout.get('gate_prefix', '')}{gate}.name"] = data.get("name", gate)
    return out


def wave_labels() -> set[str]:
    return {row["label"] for row in data_rows("waves") if row.get("label")}


def code_keys() -> dict[str, tuple[Path, int]]:
    """코드가 T.t("키") · T.has("키") 로 직접 부르는 키 → (파일, 줄)"""
    found = {}
    for f in sorted(GAME.rglob("*.gd")):
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            code = raw.split("##")[0]
            for key in re.findall(r'T\.(?:t|has)\(\s*"([^"]+)"\s*[,)]', code):
                found.setdefault(key, (f, n))
            for a, b in re.findall(r'T\.t\(\s*"([^"]+)"\s+if\s+[^,)]*?\s+else\s+"([^"]+)"', code):
                found.setdefault(a, (f, n))
                found.setdefault(b, (f, n))
    return found


def quoted_in_code() -> set[str]:
    """코드에 따옴표로 적힌 모든 이름 (표에 담아 두었다가 T.t(변수) 로 부르는 키도 '쓰는 키' 로 세기 위해)"""
    found = set()
    for f in sorted(GAME.rglob("*.gd")):
        found |= set(re.findall(r'"([a-z0-9_.]+)"', f.read_text(encoding="utf-8")))
    return found


def font_chain(code: str) -> list[Path]:
    fonts = json.loads(BALANCE.read_text(encoding="utf-8")).get("fonts", {})
    extra = fonts.get("extra", {})
    paths = [fonts.get("base", "")] + list(extra.get(code, extra.get("default", [])))
    return [ROOT / p.replace("res://", "") for p in paths if p]


def glyph_holes(rows: list[dict], codes: list[str]) -> list[tuple[str, str, str]]:
    """(언어, 키, 없는 글자들) — fontTools 가 없으면 빈 목록 (검사하지 않음)"""
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        return []
    out = []
    system_ok = {ord(ch) for ch in json.loads(BALANCE.read_text(encoding="utf-8")).get("fonts", {}).get("system_ok", "")}
    for code in codes:
        have = set(system_ok)
        for path in font_chain(code):
            if path.exists():
                have |= set(TTFont(path, lazy=True).getBestCmap().keys())
        if have == system_ok:
            continue
        for r in rows:
            if r["key"].startswith(DYNAMIC_PREFIXES):
                continue  # 언어 이름은 그 언어의 글꼴로 따로 그린다 (설정 창)
            lost = sorted({ch for ch in (r.get(code) or "") if not ch.isspace() and ord(ch) not in have})
            if lost:
                out.append((code, r["key"], "".join(lost)))
    return out


def problems(release: bool = False) -> list[tuple[str, str]]:
    """구조 문제 [(규칙, 설명)]"""
    out = []
    columns, _, rows = read_table()
    codes = locales()
    for code in codes:
        if code not in columns:
            out.append(("language", f"언어 '{code}' 열이 글자 표에 없다 (texts.csv 와 schema.json 에 열을 추가)"))
    codes = [c for c in codes if c in columns]
    seen = set()
    for r in rows:
        key = r["key"]
        if not KEY_RULE.match(key):
            out.append(("key-format", f"'{key}' — 키는 소문자 · 숫자 · _ 를 점으로 이은 이름 (예: story.start)"))
        if key in seen:
            out.append(("duplicate", f"'{key}' 가 두 번 있다"))
        seen.add(key)
        base = SLOT.findall(r.get(codes[0]) or "")
        if not (r.get(codes[0]) or "").strip():
            out.append(("placeholder", f"'{key}' 의 기본 언어({codes[0]}) 칸이 비어 있다"))
        for code in codes[1:]:
            text = r.get(code) or ""
            if text and SLOT.findall(text) != base:
                out.append(("placeholder", f"'{key}' [{code}] 값 자리 {SLOT.findall(text)} ≠ 기본 {base}"))
            if release and not text.strip():
                out.append(("untranslated", f"'{key}' [{code}] 빈 칸"))
    for key, (f, n) in code_keys().items():
        if key not in seen:
            out.append(("undefined", f"{f.relative_to(ROOT).as_posix()}:{n} 가 부르는 '{key}' 가 글자 표에 없다"))
    for code in codes:
        if f"lang.{code}" not in seen:
            out.append(("language", f"언어 이름 키 'lang.{code}' 가 없다 (설정 창의 언어 단추)"))
    for label in wave_labels() - seen:
        out.append(("undefined", f"waves.csv 의 예고 '{label}' 가 글자 표에 없다"))
    want = content_keys()
    for key in want:
        if key not in seen:
            out.append(("content", f"'{key}' 가 글자 표에 없다 → python tools/texts.py sync"))
    groups = tuple(g + "." for g, _ in CONTENT.values())
    for key in seen:
        if key.startswith(groups) and key not in want:
            out.append(("content", f"'{key}' — 데이터 표에서 사라진 항목의 키가 남아 있다 (지운다)"))
    for code, key, lost in glyph_holes(rows, codes):
        out.append(("glyph", f"'{key}' [{code}] 글꼴에 없는 글자: {lost}"))
    return out


def status() -> None:
    columns, _, rows = read_table()
    codes = [c for c in locales() if c in columns]
    groups = sorted({r["key"].split(".")[0] for r in rows})
    print(f"글자 표: 키 {len(rows)}개 · 언어 {' '.join(codes)}")
    print("묶음".ljust(12) + "키".rjust(5) + "".join(c.rjust(8) for c in codes) + "   (빈 칸 수)")
    for g in groups:
        own = [r for r in rows if r["key"].split(".")[0] == g]
        print(g.ljust(12) + str(len(own)).rjust(5) + "".join(str(sum(1 for r in own if not (r.get(c) or "").strip())).rjust(8) for c in codes))
    for c in codes:
        done = sum(1 for r in rows if (r.get(c) or "").strip())
        print(f"  {c}: {done}/{len(rows)} ({100.0 * done / max(1, len(rows)):.0f}%)")
    used = set(code_keys()) | set(content_keys()) | quoted_in_code() | wave_labels()
    idle = [r["key"] for r in rows if r["key"] not in used and not r["key"].startswith(DYNAMIC_PREFIXES)]
    if idle:
        print(f"코드에서 직접 부르지 않는 키 {len(idle)}개 (이어 붙여 부르는 것일 수 있다 — 아니면 지운다): " + " ".join(idle[:12]) + (" …" if len(idle) > 12 else ""))


def sync() -> None:
    columns, comment, rows = read_table()
    have = {r["key"] for r in rows}
    base = locales()[0]
    added = 0
    for key, text in content_keys().items():
        if key not in have:
            rows.append({"key": key, base: text, "note": "데이터 표에서 자동 추가 — 번역 필요"})
            added += 1
    if added:
        write_table(columns, comment, rows)
    print(f"추가 {added}개" + (" → 데이터 빌드를 다시 돌린다" if added else " (이미 맞다)"))


def export(code: str, out: Path, missing_only: bool) -> None:
    columns, _, rows = read_table()
    if code not in columns:
        sys.exit(f"언어 '{code}' 열이 없다")
    refs = [c for c in ("ko", "en") if c in columns and c != code]
    picked = [r for r in rows if not missing_only or not (r.get(code) or "").strip()]
    with open(out, "w", encoding="utf-8-sig", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["key", "note"] + refs + [code])
        for r in picked:
            w.writerow([r["key"], r.get("note", "")] + [r.get(c, "") for c in refs] + [r.get(code, "")])
    print(f"{len(picked)}줄 → {out}  (번역하는 사람은 마지막 열 '{code}' 만 채운다. %s · %d 는 그대로 둔다)")


def import_(code: str, src: Path) -> None:
    columns, comment, rows = read_table()
    if code not in columns:
        sys.exit(f"언어 '{code}' 열이 없다")
    by_key = {r["key"]: r for r in rows}
    base = locales()[0]
    taken, refused = 0, []
    with open(src, encoding="utf-8-sig", newline="") as fh:
        for r in csv.DictReader(fh):
            key, text = r.get("key", ""), r.get(code) or ""  # 앞뒤 빈칸도 글자의 일부다 (꼬리표 " 第%d章 ")
            if not text.strip() or key not in by_key:
                if key and key not in by_key:
                    refused.append(f"{key}: 글자 표에 없는 키")
                continue
            if SLOT.findall(text) != SLOT.findall(by_key[key].get(base) or ""):
                refused.append(f"{key}: 값 자리가 원문과 다름 ({text})")
                continue
            if by_key[key].get(code) != text:
                by_key[key][code] = text
                taken += 1
    if taken:
        write_table(columns, comment, rows)
    print(f"반영 {taken}줄" + (f" · 거절 {len(refused)}줄" if refused else "") + (" → 데이터 빌드 · lint" if taken else ""))
    for line in refused:
        print("  !! " + line)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["status", "check", "sync", "export", "import"])
    ap.add_argument("args", nargs="*")
    ap.add_argument("--release", action="store_true")
    ap.add_argument("--missing", action="store_true")
    a = ap.parse_args()
    if a.cmd == "status":
        status()
    elif a.cmd == "check":
        found = problems(a.release)
        for rule, msg in found:
            print(f"✗ [{rule}] {msg}")
        print(f"글자 표 검사: 문제 {len(found)}건" if found else "글자 표 검사 통과")
        sys.exit(1 if found else 0)
    elif a.cmd == "sync":
        sync()
    elif len(a.args) != 2:
        sys.exit(f"python tools/texts.py {a.cmd} <언어> <파일.csv>")
    elif a.cmd == "export":
        export(a.args[0], Path(a.args[1]), a.missing)
    else:
        import_(a.args[0], Path(a.args[1]))


if __name__ == "__main__":
    main()
