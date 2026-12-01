from pathlib import Path
from urllib.request import urlopen, Request
from zipfile import ZipFile
from io import BytesIO
from PIL import Image
import hashlib,json
URL="https://kenney.nl/media/pages/assets/ui-pack/f651646eab-1718203990/kenney_ui-pack.zip"
with urlopen(Request(URL,headers={"User-Agent":"Carfixivo/0.5"}),timeout=60) as f:
    raw=f.read(5_000_001)
assert len(raw)<5_000_001
z=ZipFile(BytesIO(raw))
license_paths=[n for n in z.namelist() if n.lower().endswith("license.txt")]
assert license_paths,"License missing"
license=z.read(license_paths[0]).decode("utf-8",errors="replace")
assert "cc0" in license.lower(),"CC0 text missing"
out=Path("assets/ui/kenney");out.mkdir(parents=True,exist_ok=True)
report={"source":URL,"license":"CC0-1.0","archive_sha256":hashlib.sha256(raw).hexdigest(),"files":{}}
for color in ["blue","green","red","yellow"]:
    candidates=[n for n in z.namelist() if "/"+color+"/" in ("/"+n.lower()) and n.lower().endswith("/button_rectangle_depth_flat.png") and "/double/" in n.lower()]
    if not candidates:
        candidates=[n for n in z.namelist() if "/"+color+"/" in ("/"+n.lower()) and n.lower().endswith("/button_rectangle_depth_flat.png")]
    assert candidates, f"Missing actual Kenney depth button: {color}"
    src=sorted(candidates)[0]
    data=z.read(src)
    im=Image.open(BytesIO(data)).convert("RGBA")
    assert im.width>=40 and im.height>=20
    im.save(out/(color+".png"))
    report["files"][color]={"source":src,"size":list(im.size),"sha256":hashlib.sha256(data).hexdigest()}
(out/"LICENSE.txt").write_text(license)
Path("review_output/ui-provenance.json").write_text(json.dumps(report,indent=2))
print("PASS: actual licensed Kenney depth button textures imported",report)
