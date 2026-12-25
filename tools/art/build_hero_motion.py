"""Bake full eight-way gait atlases and portrait layers for HeroRig.
Setup: npm install --no-save --prefix art/build/motion @napi-rs/canvas@0.1.80
Run: python tools/art/build_hero_motion.py [knight ...] then godot --headless --path . --import
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from rig_sources import ROOT, MOTION_HEROES, sources_md5, stride_md5

HEROES = ("swordsman", "mage", *MOTION_HEROES)


def build(heroes):
    tool = ROOT / "tools/art/hero_motion/bake.cjs"
    jobs = {hero: sources_md5(hero) if hero in MOTION_HEROES else stride_md5(hero) for hero in heroes}
    node = shutil.which("node")
    if not node and os.name == "nt":
        node = str(Path(os.environ["ProgramFiles"]) / "nodejs/node.exe")
    subprocess.run([node or "node", str(tool)], input=json.dumps(jobs).encode(), cwd=ROOT, check=True)
    folders = [ROOT / "art/sprites" / (f"portrait_motion/{h}" if h in MOTION_HEROES else f"{h}_body") for h in heroes]
    subprocess.run([sys.executable, str(ROOT / "tools/art/pack_sheets.py"), *map(str, folders)], cwd=ROOT, check=True)


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("heroes", nargs="*")
    heroes = args.parse_args().heroes or HEROES
    for name in heroes:
        if name not in HEROES:
            args.error(f"unknown hero {name!r}, choose from {', '.join(HEROES)}")
    build(heroes)
