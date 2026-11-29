import hashlib
import json
import urllib.request
import zipfile
import io
from pathlib import Path
import shutil
ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
CARS = ASSETS / "cars"
SKIES = ASSETS / "skies"
for folder in (CARS, SKIES):
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
def download(url):
    req = urllib.request.Request(url, headers={"User-Agent":"Carfixivo-Android-AssetBuilder/0.2 (github.com/mhmmad444410aa-ai/Carfixivo)"})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()
url = "https://toolbenchdev.com/downloads/lowpoly-vehicles-kit-1.0.zip"
archive = download(url)
provenance = [url + " SHA256=" + hashlib.sha256(archive).hexdigest()]
vehicles = []
with zipfile.ZipFile(io.BytesIO(archive)) as z:
    for entry in sorted(z.namelist()):
        p = Path(entry)
        if p.suffix.lower() != ".glb" or "__MACOSX" in p.parts:
            continue
        dest = CARS / p.name.lower()
        if dest.exists():
            raise RuntimeError("Duplicate vehicle filename " + p.name)
        data = z.read(entry)
        if data[:4] != b"glTF":
            raise RuntimeError("Invalid GLB " + entry)
        dest.write_bytes(data)
        vehicles.append("res://assets/cars/" + dest.name)
if len(vehicles) != 11:
    raise RuntimeError(f"Expected 11 distinct cars, got {len(vehicles)}")
skies = []
for asset in ["garage","workshop","university_workshop","industrial_workshop_foundry","sunset_jhbcentral"]:
    spec = json.loads(download("https://api.polyhaven.com/files/" + asset))["hdri"]["4k"]["hdr"]
    data = download(spec["url"])
    if spec.get("md5") and hashlib.md5(data).hexdigest() != spec["md5"]:
        raise RuntimeError("Panorama checksum mismatch: " + asset)
    if len(data) != spec["size"]:
        raise RuntimeError("Panorama file length mismatch: " + asset)
    (SKIES / (asset + ".hdr")).write_bytes(data)
    skies.append("res://assets/skies/" + asset + ".hdr")
    provenance.append(spec["url"] + " SHA256=" + hashlib.sha256(data).hexdigest())
(ASSETS / "content.json").write_text(json.dumps({"cars":vehicles,"skies":skies}), encoding="utf-8")
(ASSETS / "SOURCES.txt").write_text("CC0: Toolbench and Poly Haven\n" + "\n".join(provenance), encoding="utf-8")
print("Imported", len(vehicles), "cars and", len(skies), "4K panorama environments")
