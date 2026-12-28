"""스크립트 함수마다 쓴 시간을 잰다: 게임을 띄우고 엔진의 원격 디버거로 GDScript 프로파일러를 켠다 (편집기 없이).

  python tools/verify/script_profile.py --godot <godot>                       # perf_stress 를 돌리며 구간(crowd · storm …)마다 표
  python tools/verify/script_profile.py --godot <godot> --phase storm --top 40
  python tools/verify/script_profile.py --godot <godot> --scene res://tools/verify/story_shots.tscn   # 다른 장면 (구간 = all)
  python tools/verify/script_profile.py --godot <godot> --worst --scene res://tools/verify/stall_watch.tscn   # 로딩 단계마다 가장 길었던 한 프레임의 속 (엔진 함수까지)

구간은 게임이 EngineDebugger.send_message("perf:phase", [이름]) 으로 알린다. 값은 물리 프레임이 아니라 화면 프레임 하나당 ms.
super() 로 부른 부모 함수의 시간은 "자기 것" 에서 빠지지 않는다 → 물려받은 tick · _draw 가 맨 위에 오면 부모 함수의 줄을 따로 본다 (엔진이 그렇게 센다).
프로파일러를 켜면 전체가 느려진다 → 절대값이 아니라 함수끼리의 비율로 읽고, 고친 뒤 값은 perf_stress 로 확인한다.
"""
import argparse
import collections
import json
import pathlib
import socket
import struct
import subprocess
import sys
import threading

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

STRING, STRING_NAME, NODE_PATH, OBJECT, DICTIONARY, ARRAY = 4, 21, 22, 24, 27, 28
FLOATS = {5: 2, 7: 4, 9: 3, 11: 6, 12: 4, 14: 4, 15: 4, 16: 6, 17: 9, 18: 12, 19: 16}
INTS = {6: 2, 8: 4, 10: 3, 13: 4}
PACKED = {29: "B", 30: "i", 31: "q", 32: "f", 33: "d"}
PACKED_STRING = 34
FUNCTION_FIELDS = 5


class Reader:
    """엔진이 보내는 값(marshalls.cpp encode_variant)을 파이썬 값으로"""

    def __init__(self, raw: bytes):
        self.raw, self.at = raw, 0

    def take(self, form: str):
        value = struct.unpack_from("<" + form, self.raw, self.at)
        self.at += struct.calcsize("<" + form)
        return value if len(value) > 1 else value[0]

    def text(self) -> str:
        size = self.take("I")
        value = self.raw[self.at:self.at + size].decode("utf-8", "replace")
        self.at += (size + 3) & ~3
        return value

    def value(self):
        header = self.take("I")
        kind, wide = header & 0xFF, bool(header & 0x10000)
        if kind == 0:
            return None
        if kind == 1:
            return bool(self.take("I"))
        if kind == 2:
            return self.take("q" if wide else "i")
        if kind == 3:
            return self.take("d" if wide else "f")
        if kind in (STRING, STRING_NAME):
            return self.text()
        if kind == 20:
            return self.take("4f")
        if kind in FLOATS:
            return self.take(f"{FLOATS[kind]}{'d' if wide else 'f'}")
        if kind in INTS:
            return self.take(f"{INTS[kind]}i")
        if kind == 23:
            return self.take("Q")
        if kind == ARRAY:
            if header >> 16 & 3:
                self.skip_type(header >> 16 & 3)
            return [self.value() for _ in range(self.take("I") & 0x7FFFFFFF)]
        if kind == DICTIONARY:
            for shift in (16, 18):
                if header >> shift & 3:
                    self.skip_type(header >> shift & 3)
            return {str(self.value()): self.value() for _ in range(self.take("I") & 0x7FFFFFFF)}
        if kind in PACKED:
            size = self.take("I")
            values = struct.unpack_from(f"<{size}{PACKED[kind]}", self.raw, self.at)
            self.at += (struct.calcsize(f"<{size}{PACKED[kind]}") + 3) & ~3
            return list(values)
        if kind == PACKED_STRING:
            return [self.text().rstrip("\0") for _ in range(self.take("I"))]
        raise ValueError(f"모르는 값 종류 {kind}")

    def skip_type(self, how: int):
        self.take("I") if how == 1 else self.text()


def encode(value) -> bytes:
    if isinstance(value, bool):
        return struct.pack("<II", 1, value)
    if isinstance(value, int):
        return struct.pack("<Ii", 2, value)
    if isinstance(value, str):
        raw = value.encode()
        return struct.pack("<II", STRING, len(raw)) + raw + b"\0" * (-len(raw) % 4)
    return struct.pack("<II", ARRAY, len(value)) + b"".join(encode(v) for v in value)


class Profile:
    def __init__(self):
        self.names, self.phase = {}, "all"
        self.frames = collections.Counter()
        self.rows = collections.defaultdict(lambda: collections.defaultdict(lambda: [0, 0.0, 0.0]))
        self.worst = {}
        self.errors = []

    def hear(self, message: str, data: list):
        if message == "perf:phase":
            self.phase = str(data[0])
        elif message == "servers:function_signature":
            self.names[data[1]] = data[0]
        elif message == "servers:profile_frame":
            self.frame(data)
        elif message == "error":
            self.errors.append(" ".join(str(v) for v in data[4:10]))

    def frame(self, data: list):
        at = 7
        for _ in range(data[6]):
            at += 2 + data[at + 1]
        count = data[at]
        at += 1
        self.frames[self.phase] += 1
        if data[1] > self.worst.get(self.phase, (0, []))[0]:
            self.worst[self.phase] = (data[1], [tuple(data[i:i + 4]) for i in range(at, at + count, FUNCTION_FIELDS)])
        for i in range(at, at + count, FUNCTION_FIELDS):
            row = self.rows[self.phase][data[i]]
            row[0] += data[i + 1]
            row[1] += data[i + 2]
            row[2] += data[i + 3]

    def table(self, phase: str, top: int) -> list:
        frames = max(1, self.frames[phase])
        rows = [{"function": self.names.get(sig, str(sig)), "calls": round(n / frames, 1), "self_ms": round(own * 1000 / frames, 3),
                 "total_ms": round(total * 1000 / frames, 3)} for sig, (n, own, total) in self.rows[phase].items()]
        return sorted(rows, key=lambda r: -r["self_ms"])[:top]


def receive(link: socket.socket, size: int) -> bytes:
    parts = b""
    while len(parts) < size:
        part = link.recv(size - len(parts))
        if not part:
            raise ConnectionError
        parts += part
    return parts


def listen(server: socket.socket, profile: Profile, native: bool = False):
    link, _ = server.accept()

    def send(message: str, data: list):
        body = encode([message, 1, data])
        link.sendall(struct.pack("<I", len(body)) + body)

    send("profiler:servers", [True, [400 if native else 160, native]])
    try:
        while True:
            body = receive(link, struct.unpack("<I", receive(link, 4))[0])
            try:
                message = Reader(body).value()
            except (ValueError, struct.error):
                continue
            if message[0] == "debug_enter":
                send("continue", [])
            profile.hear(message[0], message[-1])
    except (ConnectionError, OSError):
        return


def main() -> int:
    from dev_run import find_godot
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default="")
    parser.add_argument("--scene", default="res://tools/verify/perf_stress.tscn")
    parser.add_argument("--phase", default="", help="이 구간만 (기본: 모두)")
    parser.add_argument("--top", type=int, default=25)
    parser.add_argument("--worst", action="store_true", help="구간마다 가장 길었던 한 프레임만, 부른 것까지의 시간이 긴 것부터")
    parser.add_argument("--limit", type=float, default=110.0, help="이 초를 넘으면 멈춘다")
    args, game_args = parser.parse_known_args()
    godot = find_godot(args.godot or None)
    server = socket.create_server(("127.0.0.1", 0))
    profile = Profile()
    threading.Thread(target=listen, args=(server, profile, args.worst), daemon=True).start()
    game = subprocess.Popen([str(godot), "--path", str(ROOT), "--remote-debug", f"tcp://127.0.0.1:{server.getsockname()[1]}", args.scene, "--", *game_args],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        game.wait(args.limit)
    except subprocess.TimeoutExpired:
        game.kill()
        print(f"{args.limit:.0f}초를 넘어 멈춤 — 그때까지 잰 것만")
    if not profile.frames:
        print("잰 프레임이 없다", *profile.errors[:5], sep="\n")
        return 1
    report = {phase: {"frames": n, "functions": profile.table(phase, 200)} for phase, n in profile.frames.items()}
    out = ROOT / "evidence" / "script_profile.json"
    out.parent.mkdir(exist_ok=True)
    out.write_bytes(json.dumps(report, ensure_ascii=False, indent=1).encode())
    if args.worst:
        for phase, (sec, rows) in profile.worst.items():
            if args.phase in phase:
                print(f"\n== {phase} · 가장 긴 프레임 {sec * 1000:.0f} ms (자기 것 / 부른 것까지)")
                for sig, calls, own, total in sorted(rows, key=lambda r: -r[3])[:args.top]:
                    print(f"{own * 1000:8.1f} {total * 1000:8.1f} {calls:6d}번  {profile.names.get(sig, sig)}")
        return 0
    for phase in [args.phase] if args.phase else profile.frames:
        rows = profile.table(phase, args.top)
        print(f"\n== {phase} · 프레임 {profile.frames[phase]}개 · 프레임당 ms (자기 것 / 부른 것까지)")
        for r in rows:
            print(f"{r['self_ms']:8.3f} {r['total_ms']:8.3f} {r['calls']:8.1f}번  {r['function']}")
    print(f"\n{out}")
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
