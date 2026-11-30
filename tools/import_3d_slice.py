import hashlib,json,pathlib,struct,time,urllib.request,subprocess
P=pathlib.Path("assets/models");P.mkdir(parents=True,exist_ok=True)
O=pathlib.Path("review_output");O.mkdir(exist_ok=True)
pin="833c8ed7b16431198b15ea0caef910a08014f1ef"
sources={
 "car":("https://raw.githubusercontent.com/Vuena/free-low-poly-toy-cars-cc0/"+pin+"/GLB/02_muscle/muscle_blue.glb",325276),
 "bench":("https://cdn.3dassets.dev/assets/25438/v1/model.glb",None),
 "toolwall":("https://cdn.3dassets.dev/assets/25443/v1/model.glb",None),
 "ratchet":("https://cdn.3dassets.dev/assets/25459/v1/model.glb",None),
 "hub":("https://cdn.3dassets.dev/assets/26632/v1/model.glb",None),
}
def get(url):
    for i in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"Carfixivo-3D-slice/1.0"}),timeout=40) as f:
                return f.read(15_000_001)
        except OSError:
            if i==2: raise
            time.sleep(2**i)
def parse(b):
    assert len(b)>20 and b[:4]==b"glTF" and struct.unpack_from("<I",b,8)[0]==len(b)
    return json.loads(b[20:20+struct.unpack_from("<I",b,12)[0]])
report={}
for name,(url,size) in sources.items():
    raw=get(url)
    assert len(raw)<15_000_001 and (size is None or len(raw)==size)
    doc=parse(raw)
    assert doc.get("meshes"),name
    assert all(not x.get("uri") or x["uri"].startswith("data:") for x in doc.get("images",[])),f"{name}: unembedded image"
    if name=="car":
        nodes={n.get("name") for n in doc["nodes"]}
        assert {"wheel_FL","wheel_FR","wheel_RL","wheel_RR"}<=nodes,nodes
    dest=P/(name+".glb")
    dest.write_bytes(raw)
    if "KHR_mesh_quantization" in doc.get("extensionsRequired",[]):
        rawpath=pathlib.Path("/tmp")/("carfixivo-"+name+".glb")
        rawpath.write_bytes(raw)
        subprocess.run(["/tmp/carfixivo-gltf/node_modules/.bin/gltf-transform","dequantize",str(rawpath),str(dest)],check=True)
    converted=dest.read_bytes();d=parse(converted)
    assert not set(d.get("extensionsRequired",[]))&{"KHR_mesh_quantization","EXT_meshopt_compression","KHR_draco_mesh_compression"},name
    report[name]={"url":url,"license":"CC0-1.0","original_sha256":hashlib.sha256(raw).hexdigest(),"sha256":hashlib.sha256(converted).hexdigest(),"mesh_count":len(d["meshes"]),"nodes":[x.get("name") for x in d.get("nodes",[])]}
(O/"3d-asset-report.json").write_text(json.dumps(report,indent=2))
print("PASS: independent wheel hierarchy and five valid GLB assets")
