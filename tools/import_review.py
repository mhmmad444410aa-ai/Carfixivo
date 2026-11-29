import hashlib, json, urllib.request, struct, time
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "review_assets"
DEST.mkdir(exist_ok=True)
def get(url):
    req = urllib.request.Request(url, headers={"User-Agent":"Carfixivo-VisualReview/1.0"})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=40) as f:
                return f.read()
        except OSError as exc:
            print(f"Download attempt {attempt+1}: {url}: {exc}", flush=True)
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)
def glb(url, dest, expected=None):
    data = get(url)
    if len(data) < 20 or data[:4] != b"glTF" or struct.unpack_from("<I", data, 8)[0] != len(data):
        raise RuntimeError("Invalid GLB " + url)
    if expected and len(data) != expected:
        raise RuntimeError("Unexpected file size: " + url)
    dest.write_bytes(data)
    return {"url":url,"sha256":hashlib.sha256(data).hexdigest(),"bytes":len(data)}
garage_url = "https://cdn.3dassets.dev/assets/34046/v1/model.glb"
sources = {"garage":glb(garage_url,DEST/"garage.glb",2325076)}
# Use the same CDN which already delivered the workshop in the failed run.
# URLs resolved from the official CC0 Vehicle Collection HD pack download links.
cars = []
for title, asset_id, slug in [
    ("Grand touring coupe",18681,"touring-coupe"),
    ("Touring SUV",18686,"touring-suv"),
    ("Open roadster",18687,"open-roadster"),
]:
    url = f"https://cdn.3dassets.dev/assets/{asset_id}/v1/model.glb"
    dest = DEST / (slug + ".glb")
    sources[title] = glb(url,dest)
    cars.append({"title":title,"path":"res://review_assets/"+dest.name})
(DEST/"manifest.json").write_text(json.dumps({"cars":cars,"sources":sources},indent=2),encoding="utf-8")
print("Imported visual proof: actual garage and",len(cars),"new cars")
