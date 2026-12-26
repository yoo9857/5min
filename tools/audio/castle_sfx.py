"""3장 성의 무리의 소리: 이미 있는 원본을 늦추고 겹쳐서 만든다 (ElevenLabs 크레딧 0). 나중에 새로 뽑으면 같은 이름으로 덮으면 된다.
사용: python tools/audio/castle_sfx.py → godot --headless --path . --import"""
import wave
from pathlib import Path

import numpy as np

SFX = Path(__file__).resolve().parents[2] / "art/audio/sfx"
# 이름: 겹치는 소리마다 (원본, 빠르기 = 높낮이, 크기, 늦게 시작하는 초)
MIX = {
    "foe_skeleton": [("foe_kobold", 1.16, 1.0, 0), ("atk_sword", 1.3, 0.35, 0.02)], "foe_skeleton_2": [("foe_kobold_2", 1.1, 1.0, 0), ("atk_sword_2", 1.24, 0.35, 0.02)],
    "kill_skeleton": [("kill_crab", 1.22, 1.0, 0), ("kill_turtle", 1.7, 0.4, 0.05)], "kill_skeleton_2": [("kill_crab_2", 1.3, 1.0, 0), ("kill_turtle", 1.9, 0.4, 0.07)],
    "foe_hound": [("foe_boar", 1.42, 1.0, 0), ("foe_bat", 0.8, 0.6, 0.02)], "foe_hound_2": [("foe_boar_2", 1.5, 1.0, 0), ("foe_bat_2", 0.76, 0.6, 0.02)],
    "kill_hound": [("kill_hare", 0.78, 1.0, 0), ("kill_crab", 1.45, 0.6, 0.05)], "kill_hound_2": [("kill_hare_2", 0.74, 1.0, 0), ("kill_crab_2", 1.5, 0.6, 0.05)],
    "foe_helm": [("foe_wisp", 0.84, 1.0, 0), ("foe_turtle", 1.5, 0.4, 0.03)], "foe_helm_2": [("foe_wisp_2", 0.8, 1.0, 0), ("foe_turtle_2", 1.6, 0.4, 0.03)],
    "kill_helm": [("kill_wisp", 0.88, 1.0, 0), ("kill_iron_pangolin", 1.8, 0.45, 0.02)], "kill_helm_2": [("kill_wisp_2", 0.84, 1.0, 0), ("kill_iron_pangolin", 1.95, 0.45, 0.03)],
    "foe_gargoyle": [("foe_owl", 0.76, 1.0, 0), ("foe_golem_boss", 2.0, 0.4, 0.03)], "foe_gargoyle_2": [("foe_owl_2", 0.72, 1.0, 0), ("foe_golem_boss_2", 2.1, 0.4, 0.03)],
    "kill_gargoyle": [("kill_golem_boss", 2.1, 1.0, 0), ("kill_crab", 0.9, 0.6, 0)], "kill_gargoyle_2": [("kill_golem_boss", 2.3, 1.0, 0), ("kill_crab_2", 0.86, 0.6, 0)],
    "foe_bulwark": [("foe_iron_pangolin", 0.86, 1.0, 0), ("atk_hammer", 0.8, 0.45, 0.01)], "foe_bulwark_2": [("foe_iron_pangolin_2", 0.82, 1.0, 0), ("atk_hammer_2", 0.76, 0.45, 0.01)],
    "kill_bulwark": [("kill_iron_pangolin", 0.8, 1.0, 0), ("kill_orc_elite", 0.92, 0.35, 0.04)],
    "foe_candle": [["foe_wisp", 1.12, 1.0, 0], ["atk_hammer", 1.5, 0.4, 0.02]], "foe_candle_2": [["foe_wisp_2", 1.064, 1.0, 0], ["atk_hammer_2", 1.425, 0.4, 0.02]],
    "kill_candle": [["kill_wisp", 1.15, 1.0, 0], ["kill_iron_pangolin", 2.2, 0.35, 0.04]], "kill_candle_2": [["kill_wisp_2", 1.092, 1.0, 0], ["kill_iron_pangolin", 2.09, 0.35, 0.04]],
    "foe_topiary": [["foe_thorn_snail", 0.9, 1.0, 0], ["atk_sword", 1.15, 0.5, 0.02]], "foe_topiary_2": [["foe_thorn_snail_2", 0.855, 1.0, 0], ["atk_sword_2", 1.092, 0.5, 0.02]],
    "kill_topiary": [["kill_thorn_snail", 0.88, 1.0, 0], ["kill_axe_mantis", 0.9, 0.5, 0.04]], "kill_topiary_2": [["kill_thorn_snail_2", 0.836, 1.0, 0], ["kill_axe_mantis_2", 0.855, 0.5, 0.04]],
    "foe_mimic": [["foe_turtle", 1.45, 1.0, 0], ["foe_goblin", 0.82, 0.5, 0.03]], "foe_mimic_2": [["foe_turtle_2", 1.377, 1.0, 0], ["foe_goblin_2", 0.779, 0.5, 0.03]],
    "kill_mimic": [["kill_turtle", 1.4, 1.0, 0], ["kill_crab", 1.1, 0.6, 0.05]], "kill_mimic_2": [["kill_turtle", 1.33, 1.0, 0], ["kill_crab_2", 1.045, 0.6, 0.05]],
    "foe_rogue": [["foe_kobold", 1.3, 1.0, 0], ["atk_dagger", 1.0, 0.6, 0.01]], "foe_rogue_2": [["foe_kobold_2", 1.235, 1.0, 0], ["atk_dagger_2", 0.95, 0.6, 0.01]],
    "kill_rogue": [["kill_crab", 1.35, 1.0, 0], ["kill_kobold", 1.2, 0.5, 0.03]], "kill_rogue_2": [["kill_crab_2", 1.282, 1.0, 0], ["kill_kobold_2", 1.14, 0.5, 0.03]],
    "foe_tome": [["foe_owl", 1.22, 1.0, 0], ["foe_bat", 0.9, 0.5, 0.02]], "foe_tome_2": [["foe_owl_2", 1.159, 1.0, 0], ["foe_bat_2", 0.855, 0.5, 0.02]],
    "kill_tome": [["kill_owl", 1.2, 1.0, 0], ["kill_bat", 0.82, 0.5, 0.03]], "kill_tome_2": [["kill_owl_2", 1.14, 1.0, 0], ["kill_bat_2", 0.779, 0.5, 0.03]],
    "foe_rider": [["foe_boar", 0.92, 1.0, 0], ["foe_kobold", 0.9, 0.45, 0.03], ["atk_sword", 0.8, 0.4, 0.03]], "foe_rider_2": [["foe_boar_2", 0.874, 1.0, 0], ["foe_kobold_2", 0.855, 0.45, 0.03], ["atk_sword_2", 0.76, 0.4, 0.03]],
    "kill_rider": [["kill_boar", 0.94, 1.0, 0], ["kill_crab", 0.8, 0.7, 0.06]], "kill_rider_2": [["kill_boar", 0.893, 1.0, 0], ["kill_crab_2", 0.76, 0.7, 0.06]],
    "foe_jailer": [["foe_orc_elite", 0.78, 1.0, 0], ["foe_iron_pangolin", 0.7, 0.6, 0.03]], "foe_jailer_2": [["foe_orc_elite_2", 0.741, 1.0, 0], ["foe_iron_pangolin_2", 0.665, 0.6, 0.03]],
    "kill_jailer": [["kill_orc_elite", 0.76, 1.0, 0], ["kill_iron_pangolin", 0.7, 0.6, 0.05]], "kill_jailer_2": [["kill_orc_elite", 0.722, 1.0, 0], ["kill_iron_pangolin", 0.665, 0.6, 0.05]],
    "foe_bishop": [["foe_belfry", 1.12, 1.0, 0], ["foe_golem_boss", 1.0, 0.6, 0.03]], "foe_bishop_2": [["foe_belfry_2", 1.064, 1.0, 0], ["foe_golem_boss_2", 0.95, 0.6, 0.03]],
    "kill_bishop": [["kill_belfry", 1.1, 1.0, 0], ["kill_crab", 0.6, 0.6, 0.1]], "kill_bishop_2": [["kill_belfry", 1.045, 1.0, 0], ["kill_crab_2", 0.57, 0.6, 0.1]],
    "rise_bishop": [["rise_belfry", 1.08, 1.0, 0]],
    "foe_captain": [("foe_golem_boss", 1.08, 1.0, 0), ("atk_hammer", 0.66, 0.5, 0.02)], "foe_captain_2": [("foe_golem_boss_2", 1.05, 1.0, 0), ("atk_hammer_3", 0.64, 0.5, 0.02)],
    "kill_captain": [("kill_golem_boss", 1.05, 1.0, 0), ("kill_iron_pangolin", 0.68, 0.7, 0.06)], "rise_captain": [("rise_golem_boss", 1.08, 1.0, 0)],
    "foe_knight": [("foe_belfry", 0.86, 0.7, 0.02), ("atk_axe", 0.62, 0.9, 0), ("foe_golem_boss", 0.94, 0.7, 0.03)], "foe_knight_2": [("foe_belfry_2", 0.83, 0.7, 0.02), ("atk_axe_2", 0.6, 0.9, 0), ("foe_golem_boss_2", 0.92, 0.7, 0.03)],
    "kill_knight": [("kill_belfry", 0.86, 1.0, 0), ("kill_iron_pangolin", 0.58, 0.8, 0.08)], "rise_knight": [("rise_belfry", 0.8, 1.0, 0), ("rise_golem_boss", 0.86, 0.6, 0)],
}


def read(name):
    with wave.open(str(SFX / f"{name}.wav")) as w:
        assert w.getsampwidth() == 2, name
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()) / 32768.0
        return x, w.getframerate()


def slowed(x, k):
    at = np.arange(0, len(x) - 1, k)
    return np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in range(x.shape[1])], 1)


def loud(x):
    return float(np.sqrt(np.mean(x[np.abs(x).max(1) > 0.02] ** 2))) if np.abs(x).max() > 0.02 else 1e-3


for name, layers in MIX.items():
    lead, rate = read(layers[0][0])
    parts = []
    for source, speed, gain, late in layers:
        x, r = read(source)
        x = slowed(x, speed * r / rate)
        x = x[:, :1] if lead.shape[1] == 1 else np.repeat(x, 2, 1)[:, :2] if x.shape[1] == 1 else x
        parts.append((x * gain * loud(lead) / loud(x), round(late * rate)))
    out = np.zeros((max(len(x) + s for x, s in parts), lead.shape[1]))
    for x, s in parts:
        out[s:s + len(x)] += x
    fade = min(len(out), round(0.03 * rate))
    out[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
    out *= min(loud(lead) / loud(out), 0.92 / np.abs(out).max())
    with wave.open(str(SFX / f"{name}.wav"), "wb") as w:
        w.setparams((lead.shape[1], 2, rate, 0, "NONE", ""))
        w.writeframes((out * 32767).round().astype("<i2").tobytes())
    print(f"{name}: {len(out) / rate:.2f}초, 가장 큰 값 {np.abs(out).max():.2f}")
