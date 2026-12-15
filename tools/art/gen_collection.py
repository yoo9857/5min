## Regenerate missing collection illustrations through this project's Gemini (agy) entry point.
## Run sequentially as the image generator saves its output asynchronously.
import json
import sys
from pathlib import Path

import gen_image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "art" / "collection"


def main():
    roster = json.loads((ART / "prompts.json").read_text(encoding="utf-8"))
    logs = ROOT / "art" / "build" / "logs"
    logs.mkdir(parents=True, exist_ok=True)
    for spec in roster["illustrations"]:
        hero = spec["id"]
        if len(sys.argv) > 1 and hero not in sys.argv[1:]:
            continue
        dest = ART / (hero + ".png")
        if dest.exists():
            continue
        refs = [ROOT / spec["reference"]]
        if "style_reference" in spec:
            refs.append(ROOT / spec["style_reference"])
        if not all(ref.is_file() for ref in refs):
            raise SystemExit(f"Missing references for {hero}")
        print("Rendering", hero, flush=True)
        with (logs / f"collection_{hero}.txt").open("w", encoding="utf-8") as log:
            gen_image.run_agy(spec["prompt"], refs, dest, 240, log)
        if not dest.is_file():
            raise SystemExit(f"No image for {hero}. Check art/build/logs/collection_{hero}.txt")
        print("Saved", dest, flush=True)


if __name__ == "__main__":
    main()
