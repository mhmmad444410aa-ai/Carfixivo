from pathlib import Path
from PIL import Image
import hashlib,json
root=Path("assets/ui/kenney")
manifest=json.loads((root/"provenance.json").read_text())
for path,entry in manifest["files"].items():
    p=Path(path)
    raw=p.read_bytes()
    assert raw.startswith(b"\x89PNG\r\n\x1a\n"),path
    assert hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()==entry["git_blob_sha"],path
    with Image.open(p) as im:
        im.verify()
    with Image.open(p) as im:
        assert im.width>=40 and im.height>=20,path
assert "CC0" in (root/"LICENSE.txt").read_text()
Path("review_output").mkdir(exist_ok=True)
Path("review_output/ui-provenance.json").write_text(json.dumps(manifest,indent=2))
print("PASS: vendored Kenney depth PNGs match pinned source blobs")
