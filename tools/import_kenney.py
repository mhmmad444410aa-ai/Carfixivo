"""Acquire approved CC0 art from the pinned racing starter. No upstream code."""
import json
import shutil
import subprocess
import tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
URL = "https://github.com/KenneyNL/Starter-Kit-Racing.git"
REV = "2f2e5f2646dda89cb21d4e8539bab60c6e955dc8"
DEST = ROOT / "assets" / "kenney_racing"
with tempfile.TemporaryDirectory() as folder:
    source = Path(folder)
    subprocess.run(["git", "init", "-q", folder], check=True)
    subprocess.run(["git", "-C", folder, "fetch", "--depth=1", URL, REV], check=True)
    subprocess.run(["git", "-C", folder, "checkout", "--detach", "FETCH_HEAD"], check=True)
    if subprocess.check_output(["git", "-C", folder, "rev-parse", "HEAD"], text=True).strip() != REV:
        raise RuntimeError("Upstream revision mismatch")
    readme = (source / "README.md").read_text(encoding="utf-8")
    if "CC0 licensed" not in readme:
        raise RuntimeError("Missing expected asset licence statement")
    models = source / "models"
    cars = sorted(p for p in models.rglob("*.glb") if p.stem.lower().startswith("vehicle-") and "motorcycle" not in p.stem.lower() and "wheel" not in p.stem.lower())
    if len(cars) < 2:
        raise RuntimeError(f"Expected multiple vehicle models; found {len(cars)}")
    if DEST.exists():
        shutil.rmtree(DEST)
    # Copy raw art only. Upstream .tscn/.tres depend on its original res://models tree.
    # The showroom and garage load raw GLB imports, never the upstream mesh library.
    allowed = {".glb", ".gltf", ".bin", ".png", ".jpg", ".jpeg", ".webp", ".ktx2", ".tga"}
    for asset in sorted(models.rglob("*")):
        if asset.is_file() and asset.suffix.lower() in allowed:
            target = DEST / "models" / asset.relative_to(models)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(asset, target)
    for car in cars:
        if not (DEST / "models" / car.relative_to(models)).is_file():
            raise RuntimeError(f"Missing copied car {car.name}")
    if any(p.suffix.lower() in {".tscn", ".tres", ".res", ".scn", ".gd"} for p in (DEST / "models").rglob("*") if p.is_file()):
        raise RuntimeError("Unexpected upstream Godot resource copied")
    paths = ["res://" + (DEST / "models" / p.relative_to(models)).relative_to(ROOT).as_posix() for p in cars]
    (DEST / "vehicles.json").write_text(json.dumps(paths, indent=2), encoding="utf-8")
    (DEST / "SOURCE.txt").write_text(f"Kenney Starter Kit Racing\n{URL}\nRevision: {REV}\n3D art: CC0 1.0 https://creativecommons.org/publicdomain/zero/1.0/\n", encoding="utf-8")
    (DEST / "UPSTREAM_README.txt").write_text(readme, encoding="utf-8")
    print(f"Prepared {len(paths)} external vehicle models")
