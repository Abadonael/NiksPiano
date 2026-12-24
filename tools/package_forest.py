"""Package the approved Forest Lab assets for the existing runtime surface renderer."""
import argparse
from compression import zstd
import json
from pathlib import Path
import shutil
from PIL import Image

parser = argparse.ArgumentParser()
parser.add_argument("lab", type=Path, help="Forest Animation Lab directory")
parser.add_argument("--output", type=Path, default=Path("dragon_adventure/forest/assets"))
args = parser.parse_args()
lab, out = args.lab, args.output


def copy(source, target, reduce=False):
    target.parent.mkdir(parents=True, exist_ok=True)
    if source.suffix == ".png":
        target = target.with_suffix(".ftex")
        if reduce:
            with Image.open(source) as image:
                image.resize((image.width//2, image.height//2), Image.Resampling.LANCZOS).save(target, format="PNG")
            return
    shutil.copyfile(source, target)


gate3 = lab / "gate_3"
for clip, count in (("C_Balanced", 68), ("Hover", 100)):
    target = out / "surfaces" / clip
    copy(gate3 / "surfaces" / clip / "head_transforms.json", target / "head_transforms.json")
    for index in range(count):
        name = f"{index:04d}"
        paths = [gate3 / "surfaces" / clip / f"{name}_{kind}.png" for kind in ("uv", "shade", "base")]
        paths.append(lab / "gate_4" / "underside" / clip / f"{name}.png")
        pixels = []
        for i, path in enumerate(paths):
            with Image.open(path) as image:
                # The packed UV bytes must not be interpolated. The other
                # atlases retain their antialiased artwork and facing masks.
                tile = 300
                size = (image.width // image.height * tile, tile)
                resampling = Image.Resampling.NEAREST if i == 0 else Image.Resampling.LANCZOS
                pixels.append(image.resize(size, resampling).convert("RGBA").tobytes())
        # Lossless storage of the same four RGBA atlases. A single native
        # decompression avoids decoding four PNGs on every animation sample.
        (target / f"{name}.frame").write_bytes(zstd.compress(b"".join(pixels), level=5))
    print(clip, count, "frames", flush=True)

for filename in ("reaction.json", "effect.json"):
    copy(gate3 / filename, out / filename)
for path in (gate3 / "registered_art").glob("*.png"):
    copy(path, out / "registered_art" / path.name)
v3 = lab / "art_v3"
copy(v3 / "ornament_anchors.json", out / "ornament_anchors.json")
for key in ("body", "seated", "resting", "rising", "lift_head", "push"):
    for suffix in ("", "_1", "_2", "_3"):
        path = v3 / "layers" / f"{key}{suffix}.png"
        if path.exists():
            copy(path, out / "layers" / path.name)
landing = lab / "gate_4_2"
copy(landing / "registration.json", out / "landing" / "registration.json")
for index, frame in enumerate(json.loads((landing / "registration.json").read_text())["frames"]):
    path = landing / "source" / frame["file"]
    copy(path, out / "landing" / "source" / path.name, reduce=index in (1, 2, 3))
lifecycle = lab / "gate_4_3"
for filename in ("registration.json", "overlay_anchors.json"):
    copy(lifecycle / filename, out / "lifecycle" / filename)
for path in (lifecycle / "overlays").glob("*.png"):
    copy(path, out / "lifecycle" / "overlays" / path.name, reduce=True)
print("Forest runtime assets ready")
