"""화면 구조 기록(<이름>.tree.json, tools/verify/ui_tree.gd) 두 묶음을 비교한다. 리팩토링이 겉모습을 바꾸지 않았는지 줄 단위로 본다.

  python tools/verify/ui_tree_diff.py <전 폴더> <후 폴더> [--noise <같은 코드로 한 번 더 찍은 폴더>]...  (--noise 는 여러 번 줄 수 있다)

--noise: 같은 코드를 두 번 찍어 저절로 달라지는 값(시간 따라 깜빡이는 투명도 · 용사 머리 위 막대 위치 등)을 알아내 비교에서 뺀다.
움직이는 값(자리 · 크기 · 배율 · 색)은 작은 차이(TOLERANCE)를 같다고 본다. 글자 · 종류 · 순서 · 테두리 그림은 정확히 같아야 한다.
종료 코드 = 달라진 사진 수.
"""
import json, sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")


def load(folder: Path) -> dict:
    return {p.name: json.loads(p.read_text(encoding="utf-8")) for p in sorted(folder.glob("*.tree.json"))}


def by_path(nodes: list) -> dict:
    return {n["path"]: n for n in nodes}


## 애니메이션 중간에 찍혀 조금씩 흔들리는 값의 허용 차이
TOLERANCE = {"rect": 0.5, "pos": 0.5, "scale": 0.02, "rot": 0.01, "modulate": 0.03, "self_modulate": 0.03}


def same(key: str, x, y) -> bool:
    tol = TOLERANCE.get(key)
    if tol is None or not isinstance(x, list) or not isinstance(y, list) or len(x) != len(y):
        return x == y
    return all(abs(float(i) - float(j)) <= tol for i, j in zip(x, y))


def changed(a: dict, b: dict) -> set:
    out = set()
    for path in set(a) | set(b):
        na, nb = a.get(path), b.get(path)
        if na is None or nb is None:
            out.add((path, "*"))
            continue
        for key in set(na) | set(nb):
            if not same(key, na.get(key), nb.get(key)):
                out.add((path, key))
    return out


def main() -> int:
    args = sys.argv[1:]
    noise_dirs = []
    while "--noise" in args:
        i = args.index("--noise")
        noise_dirs.append(Path(args[i + 1]))
        del args[i:i + 2]
    before, after = load(Path(args[0])), load(Path(args[1]))
    noises = [load(d) for d in noise_dirs]
    bad = 0
    for name in sorted(set(before) | set(after)):
        if name not in before or name not in after:
            print(f"✗ {name}: 한쪽에만 있음")
            bad += 1
            continue
        a, b = by_path(before[name]), by_path(after[name])
        ignore = set()
        for noise in noises:
            if name in noise:
                ignore |= changed(a, by_path(noise[name]))
        diffs = sorted(d for d in changed(a, b) if d not in ignore)
        if not diffs:
            print(f"✓ {name}: 노드 {len(a)}개 같음" + (f" (저절로 바뀌는 값 {len(ignore)}개 제외)" if ignore else ""))
            continue
        bad += 1
        print(f"✗ {name}: {len(diffs)}곳 다름")
        for path, key in diffs[:25]:
            na, nb = a.get(path, {}), b.get(path, {})
            label = (na or nb).get("class", "?") + ":" + str((na or nb).get("text", ""))[:20]
            print(f"    {path} [{label}] {key}: {na.get(key) if key != '*' else bool(na)} → {nb.get(key) if key != '*' else bool(nb)}")
    print(f"\n다른 사진 {bad}장" if bad else "\n모두 같음")
    return bad


if __name__ == "__main__":
    sys.exit(main())
