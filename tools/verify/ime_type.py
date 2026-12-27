"""진짜 한글 자판(입력기)으로 글칸을 쳐 본다: 시험 창을 띄우고 두벌식 글쇠를 보낸 뒤, 칸에 남은 글을 견준다 (윈도우 · 한글 자판에서만).

    python tools/verify/ime_type.py --godot <godot> [--gap 0.05] [--raw] [-- plain]

plain = 엔진의 칸 그대로 (엔진이 고쳐졌는지 볼 때), --raw = 받은 신호를 모두 적는다. 종료 코드 = 틀린 말의 수
글쇠는 시험 창이 맨 앞에 있을 때만 보낸다. 아니면 바로 그만둔다.
"""
import argparse
import ctypes
import re
import subprocess
import sys
import threading
import time
from ctypes import wintypes

user = ctypes.WinDLL("user32", use_last_error=True)
imm = ctypes.WinDLL("imm32", use_last_error=True)
imm.ImmGetDefaultIMEWnd.restype = wintypes.HWND
imm.ImmGetDefaultIMEWnd.argtypes = [wintypes.HWND]
user.SendMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
user.GetForegroundWindow.restype = wintypes.HWND
user.SetForegroundWindow.argtypes = [wintypes.HWND]
user.BringWindowToTop.argtypes = [wintypes.HWND]
user.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.c_void_p]
# 글쇠 → 남아야 하는 글. < = 지우기, _ = 빈칸
CASES = {"slrspdla": "닉네임", "rkqtdl_": "값이 ", "zzz": "ㅋㅋㅋ", "ekfrrkfql": "닭갈비", "Wkd<ffk": "짤라", "rkrrkr": "각각", "dkdl<k": "아아", "z<gk": "하", "RhcEkfrl_dhkd": "꽃딸기 왕"}
WM_IME_CONTROL, IMC_GETCONVERSIONMODE, IMC_SETCONVERSIONMODE, IMC_SETOPENSTATUS, ENTER = 0x283, 1, 2, 6, 0x0D


class Key(ctypes.Structure):
    _fields_ = [("vk", wintypes.WORD), ("scan", wintypes.WORD), ("flags", wintypes.DWORD), ("time", wintypes.DWORD), ("extra", ctypes.c_size_t)]


class Input(ctypes.Structure):
    class U(ctypes.Union):
        _fields_ = [("key", Key), ("pad", ctypes.c_byte * 32)]
    _anonymous_ = ("u",)
    _fields_ = [("type", wintypes.DWORD), ("u", U)]


def idle():
    class Last(ctypes.Structure):
        _fields_ = [("size", wintypes.UINT), ("time", wintypes.DWORD)]
    last = Last(ctypes.sizeof(Last), 0)
    user.GetLastInputInfo(ctypes.byref(last))
    return (ctypes.windll.kernel32.GetTickCount() - last.time) / 1000.0


def come_forward(hwnd):
    """윈도우는 남의 창이 앞으로 나오는 것을 막는다: 지금 앞에 있는 창의 입력에 잠깐 붙어서 나온다"""
    here = ctypes.windll.kernel32.GetCurrentThreadId()
    for _ in range(5):
        front = user.GetWindowThreadProcessId(user.GetForegroundWindow(), None)
        user.AttachThreadInput(here, front, True)
        user.BringWindowToTop(hwnd)
        user.SetForegroundWindow(hwnd)
        user.AttachThreadInput(here, front, False)
        time.sleep(0.4)
        if user.GetForegroundWindow() == hwnd:
            return


def press(hwnd, vk, shift=False):
    if user.GetForegroundWindow() != hwnd:
        raise SystemExit("시험 창이 맨 앞이 아니다 — 그만둔다")
    for code, flags in ([(16, 0)] if shift else []) + [(vk, 0), (vk, 2)] + ([(16, 2)] if shift else []):
        one = Input(type=1)
        one.key = Key(code, user.MapVirtualKeyW(code, 0), flags, 0, 0)
        user.SendInput(1, ctypes.byref(one), ctypes.sizeof(Input))
        time.sleep(0.012)


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--godot", required=True)
    ask.add_argument("--raw", action="store_true")
    ask.add_argument("--rounds", type=int, default=1)
    ask.add_argument("--gap", type=float, default=0.12)
    ask.add_argument("rest", nargs="*")
    opt = ask.parse_args()
    game = subprocess.Popen([opt.godot, "--path", ".", "res://tools/verify/ime_probe.tscn", "--", *opt.rest], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    lines = []

    def read():
        for raw in game.stdout:
            line = raw.decode("utf-8", "replace").rstrip()
            if line.startswith("IME") or "ERROR" in line and "BUG" not in line:
                lines.append(line)
    threading.Thread(target=read, daemon=True).start()
    try:
        hwnd = 0
        for _ in range(300):
            ready = [l for l in lines if l.startswith("IME ready")]
            if ready:
                hwnd = int(ready[0].split()[-1])
                break
            time.sleep(0.1)
        if not hwnd:
            raise SystemExit("시험 창이 뜨지 않았다")
        come_forward(hwnd)
        ime = imm.ImmGetDefaultIMEWnd(hwnd)
        user.SendMessageW(ime, WM_IME_CONTROL, IMC_SETOPENSTATUS, 1)
        user.SendMessageW(ime, WM_IME_CONTROL, IMC_SETCONVERSIONMODE, 1)
        print("한글 상태", user.SendMessageW(ime, WM_IME_CONTROL, IMC_GETCONVERSIONMODE, 0), "자판 0x%x" % (user.GetKeyboardLayout(user.GetWindowThreadProcessId(hwnd, None)) & 0xffffffff))
        for keys in list(CASES) * opt.rounds:
            for letter in keys:
                press(hwnd, {"<": 8, "_": 32}.get(letter, ord(letter.upper())), letter.isupper())
                time.sleep(opt.gap)
            press(hwnd, ENTER)
            time.sleep(0.15)
    finally:
        game.kill()
    if opt.raw:
        print("\n".join(lines))
    got = [line[len("IME done ["):-1] for line in lines if line.startswith("IME done")]
    bad = 0
    for i, want in enumerate(list(CASES.values()) * opt.rounds):
        here = got[i] if i < len(got) else "(없음)"
        bad += here != want
        print("%s '%s' → '%s'" % ("✓" if here == want else "✗", want, here))
    return bad


if __name__ == "__main__":
    if "--idle" in sys.argv:
        print("%.0f초 동안 손대지 않음" % idle())
    else:
        sys.exit(main())
