"""iOS 게임 묶음(.pck)에서 아이폰이 쓰지 않는 셰이더를 뺀다 (약 64MB): python tools/ios_trim.py build/ios/5min.pck

엔진(4.7.2)은 3D 셰이더를 32비트 판과 16비트 판으로 둘 다 굽는데, 아이폰(A12 이상)은 16비트 판만 쓴다. 고르는 설정이 없어 내보낸 뒤에 뺀다.
어느 쪽이 16비트인지는 이름(해시)으로 알 수 없어 속을 풀어 16비트 명령의 수를 센다. 뚜렷이 갈리지 않으면 아무것도 빼지 않는다:
잘못 빼도 그림은 나오지만 폰이 그 자리에서 다시 컴파일해 멈칫한다.
"""
import hashlib, os, re, struct, sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
KIND = "/SceneForwardMobileShaderRD/"
ZSTD = b"\x28\xb5\x2f\xfd"
HEAD = 24
SAMPLES = 4
ALIGN = 32
CLEAR = 5


def entries(f):
    f.seek(0)
    head = f.read(HEAD)
    if head[:4] != b"GDPC" or struct.unpack_from("<I", head, 4)[0] not in (3, 4) or not struct.unpack_from("<I", head, 20)[0] & 2:
        sys.exit("모르는 모양의 묶음이다 (엔진이 바뀌었나) → 그대로 둔다")
    base, listing = struct.unpack("<QQ", f.read(16))
    f.seek(listing)
    out = []
    for _ in range(struct.unpack("<I", f.read(4))[0]):
        name = f.read(struct.unpack("<I", f.read(4))[0])
        at, size = struct.unpack("<QQ", f.read(16))
        out.append((name, at, size, f.read(16), f.read(4)))
    return base, out


def halves(blob: bytes) -> int:
    from compression import zstd
    count = 0
    for m in re.finditer(re.escape(ZSTD), blob):
        try:
            count += len(re.findall(rb"v[234]f16|\.f16", zstd.ZstdDecompressor().decompress(blob[m.start():])))
        except zstd.ZstdError:
            continue
    return count


def main() -> int:
    pack = Path(sys.argv[1])
    try:
        import compression.zstd  # noqa: F401
    except ImportError:
        print("셰이더를 덜어내지 못함: 파이썬 3.14 이상이 필요하다 (앱이 64MB 클 뿐 잘 돈다)")
        return 0
    with pack.open("rb") as f:
        base, files = entries(f)
        groups = {}
        for row in files:
            name = row[0].rstrip(b"\0").decode()
            if KIND in name:
                groups.setdefault(name.split(KIND)[1].split("/")[0], []).append(row)
        score = {}
        for key, rows in groups.items():
            score[key] = 0
            for _, at, size, _, _ in rows[:SAMPLES]:
                f.seek(base + at)
                score[key] += halves(f.read(size))
        order = sorted(score, key=score.get)
        if len(order) != 2 or score[order[1]] < CLEAR * max(1, score[order[0]]):
            print(f"셰이더를 덜어내지 않음: 16비트 판이 뚜렷하지 않다 {score}")
            return 0
        gone = {row[0] for row in groups[order[0]]}
        lighter = pack.with_suffix(".lighter")
        with lighter.open("wb") as out:
            f.seek(0)
            out.write(f.read(base))
            listing = []
            for name, at, size, md5, flags in files:
                if name in gone:
                    continue
                out.write(b"\0" * (-out.tell() % ALIGN))
                f.seek(base + at)
                blob = f.read(size)
                if hashlib.md5(blob).digest() != md5:
                    sys.exit(f"묶음의 {name.decode()} 가 제 지문과 다르다 → 그대로 둔다")
                listing.append((name, out.tell() - base, size, md5, flags))
                out.write(blob)
            out.write(b"\0" * (-out.tell() % ALIGN))
            where = out.tell()
            out.write(struct.pack("<I", len(listing)))
            for name, at, size, md5, flags in listing:
                out.write(struct.pack("<I", len(name)) + name + struct.pack("<QQ", at, size) + md5 + flags)
            out.seek(HEAD + 8)
            out.write(struct.pack("<Q", where))
    before = pack.stat().st_size
    os.replace(lighter, pack)
    print(f"셰이더 덜어냄: {len(gone)}개, {before / 1e6:.0f} → {pack.stat().st_size / 1e6:.0f}MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
