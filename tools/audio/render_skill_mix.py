"""Bake contact, motion and room into a single stream for each automatic skill.

Run after editing art/audio/sfx/skill_*.wav, then reimport the project.
Source takes stay untouched. Audio is generated only from local inputs.
"""
import json

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

from sfx_audit import RATE, ROOT, SPEC, OUT, check_file, lufs

DEST = ROOT / "art/audio/skill_mix"
# Contact in ms, resonant body (Hz), decay (ms), gain below source, detail.
# The four targeted strikes are immediate. Others swell into the expanding shape.
SCORES = {
    "whirl":       (50, 196, 64, -4, "spin"),
    "earth_slam":  (45,  98, 93, -7, "stone"),
    "fireball":    ( 3, 147, 74, -6, "fire"),
    "meteor":      ( 6, 110, 99, -4, "stone"),
    "ring_shot":   (46, 294, 45, -6, "spin"),
    "star_rain":   (56, 440, 92, -2, "stars"),
    "frost_nova":  (53, 294, 78, -4, "ice"),
    "chill_touch": (43, 392, 52, -3, "ice"),
    "second_wind": (65, 349,100, -6, "rise"),
    "prayer":      (76, 262,140, -5, "rise"),
    "battle_cry":  (49, 196, 77, -4, "drum"),
    "bloodlust":   (61, 147, 52, -4, "pulse"),
    "holy_light":  (64, 440,110, -5, "rise"),
    "lightning":   ( 1, 147, 49, -3, "arc"),
    "thorns":      (49, 262, 44, -3, "wood"),
    "shadow_step": ( 3, 196, 42, -4, "spin"),
    "void_burst":  (59, 110,100, -4, "reverse"),
}


def band(x, lo, hi):
    return sosfilt(butter(2, [lo, hi], btype="bandpass", fs=RATE, output="sos"), x, axis=0)


def render(source, score, seed):
    at, freq, decay, gain, kind = score
    rng = np.random.default_rng(seed)
    t = np.arange(len(source)) / RATE
    layer = np.zeros_like(source)

    def add(y, pan=0.0):
        layer[:] += y[:, None] * np.sqrt([1 - pan, 1 + pan])

    def ring(ms, hz, life, level, pan=0., bend=0.):
        u = np.maximum(0., t - ms / 1000)
        p = 2 * np.pi * hz * (u + bend * .022 * (1 - np.exp(-u / .022)))
        env = (1 - np.exp(-u / .0025)) * np.exp(-1000 * u / life)
        add(level * env * (np.sin(p) + .42*np.sin(2*p) + .28*np.sin(3*p) + .16*np.sin(5*p)), pan)

    def rustle(ms, life, lo, hi, level, pan):
        u = np.maximum(0., t - ms / 1000)
        y = band(rng.normal(size=len(t)), lo, hi)
        add(level * y * (1 - np.exp(-u/.0015)) * np.exp(-1000*u/life), pan)

    melodic = kind in ("ice", "stars", "rise")
    ring(at, freq, decay, .75, bend=0 if melodic else .92)
    if melodic:
        notes = {"ice": [1760, 1175, 784], "stars": [1760, 1047, 880, 587],
                 "rise": [523, 698, 880]}[kind]
        for i, hz in enumerate(notes):
            ring(at + i * (76 if kind == "rise" else 39), hz, decay*.89, .35/(1+i*.5), (-1)**i*.35)
    elif kind == "spin":
        for i in range(3):
            rustle(at + 61*i, 44, 640+120*i, 3100+300*i, .88/(1+i*.5), (i-1)*.52)
    elif kind in ("pulse", "drum"):
        ring(at + (142 if kind == "pulse" else 91), freq*1.5, decay*.8, .49, bend=1.1)
    elif kind == "reverse":
        add(band(rng.normal(size=len(t)), 210, 1500) * np.exp(-abs(t-.23)*22))
        ring(227, 220, 51, .42, bend=.65)
    else:
        lo, hi = {"stone": (290, 2250), "wood": (560, 3600), "arc": (1400, 6500), "fire": (340, 4000)}[kind]
        for i in range(8):
            start = at + i * rng.uniform(18, 38)
            pan = rng.uniform(-.52, .52)
            rustle(start, 24 if kind != "arc" else 9, lo, hi, .99/(1+i*.45), pan)
            if kind == "wood":
                ring(start, rng.uniform(420, 790), 17, .23, pan, .3)

    # Control the brittle upper octave before adding body to glass and ice.
    dry = source.copy()
    if kind in ("ice", "stars"):
        dry = .46*dry + .54*sosfilt(butter(2, 4800, fs=RATE, output="sos"), dry, axis=0)
    dry *= (1 - .37*np.exp(-t/.036))[:, None] if at > 20 else 1.
    mix = dry + layer * 10**((lufs(source)+gain-lufs(layer))/20)
    room = band(mix, 260, 5400)
    for delay, amount in [(17, .125), (32, .09), (51, .06), (73, .035)]:
        n = int(RATE * delay / 1000)
        mix[n:] += room[:-n, ::-1] * amount
    mix = sosfilt(butter(2, 70, btype="highpass", fs=RATE, output="sos"), mix, axis=0)
    mix *= np.minimum(1., (t[-1]-t)/.038)[:, None]**2
    mix *= 10**((lufs(source)-lufs(mix))/20)
    # Soft knee only at the highest peaks. Never flatten the initial transient.
    x = np.abs(mix)
    return np.sign(mix) * np.where(x < .72, x, .72+.16*np.tanh((x-.72)/.16))


def main():
    spec = json.loads(SPEC.read_text(encoding="utf8"))["sounds"]
    DEST.mkdir(exist_ok=True)
    for name, score in SCORES.items():
        key = "skill_"+name
        path = DEST / (key+".wav")
        source, rate = sf.read(OUT / path.name, always_2d=True)
        assert rate == RATE and source.shape[1] == 2
        mix = render(source, score, sum(map(ord, key)))
        sf.write(path, mix, rate, subtype="PCM_16")
        row = check_file(path, key, spec[key]["volume_db"])
        print(key, row["game_lu"], row["phone_loss"], row["problems"])
        if row["problems"] or abs(row["game_lu"] + 21) > 1.5:
            raise ValueError(path.name)


if __name__ == "__main__":
    main()
