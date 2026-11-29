import hashlib, json, urllib.request, struct
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "review_assets"
DEST.mkdir(exist_ok=True)
def get(url):
    req = urllib.request.Request(url, headers={"User-Agent":"Carfixivo-VisualReview/1.0"})
    with urllib.request.urlopen(req, timeout=90) as f:
        return f.read()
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
data = json.loads(get("https://grab3d.com/api/v1/models.json"))
models = data["models"]
cars = []
for title in ("Compact Car","Convertible","Rally Car"):
    candidates = [m for m in models if m.get("kit") and m["kit"].get("slug")=="cozy-cars" and m.get("name",{}).get("en")==title and m.get("license")=="CC0-1.0"]
    if len(candidates)!=1:
        raise RuntimeError("Expected one CC0 model for " + title)
    model=candidates[0]
    f=next(x for x in model["files"] if x["format"]=="glb" and x["variant"]=="full")
    dest=DEST/(model["slug"]+".glb")
    sources[title]=glb(f["url"],dest,f.get("bytes"))
    cars.append({"title":title,"path":"res://review_assets/"+dest.name})
(DEST/"manifest.json").write_text(json.dumps({"cars":cars,"sources":sources},indent=2),encoding="utf-8")
print("Imported visual proof: actual garage and",len(cars),"new cars")
