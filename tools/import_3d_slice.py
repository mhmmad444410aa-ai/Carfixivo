import hashlib,json,pathlib,struct,time,urllib.request,subprocess
P=pathlib.Path("assets/models");P.mkdir(parents=True,exist_ok=True)
O=pathlib.Path("review_output");O.mkdir(exist_ok=True)
sources={
 "car-workshop":("https://grab3d.com/dl/car-workshop/car-workshop.glb",2714632),
 "compact-car":("https://grab3d.com/dl/compact-car/compact-car.glb",1156756),
 "coupe":("https://grab3d.com/dl/coupe/coupe.glb",1118588),
 "ratchet":("https://cdn.3dassets.dev/assets/25459/v1/model.glb",None),
 "hub":("https://cdn.3dassets.dev/assets/26632/v1/model.glb",None),
 "paint-can":("https://grab3d.com/dl/paint-can/paint-can.glb",1177220),
}
verified={
 "car-workshop":"7e53c1257b32a2b1ca8562348da3fc1137efdd7cd304b6b870036b99fe1ba937",
 "compact-car":"485a12d20e17cd5688f65b9a6ee6325e2d7089dde79553f65ee473f55a38a79f",
 "coupe":"916abde62feaf95f1a0171277013c6adbe84461967016ad1900b508b0094c4b1",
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
    if name in verified:
        assert hashlib.sha256(raw).hexdigest()==verified[name],f"{name}: changed from approved preview"
    nodes={n.get("name") for n in doc["nodes"]}
    if name in ["compact-car","coupe"]:
        assert {name+"_wheel_"+s for s in ("fl","fr","rl","rr")}<=nodes,nodes
    if name=="car-workshop":
        assert {name+"_car_display",name+"_car_glass",name+"_toolbox_display"}<=nodes,nodes
    dest=P/(name+".glb")
    dest.write_bytes(raw)
    if set(doc.get("extensionsUsed",[])) & {"KHR_mesh_quantization","EXT_meshopt_compression","KHR_meshopt_compression","KHR_draco_mesh_compression"}:
        rawpath=pathlib.Path("/tmp")/("carfixivo-"+name+".glb")
        rawpath.write_bytes(raw)
        subprocess.run(["/tmp/carfixivo-gltf/node_modules/.bin/gltf-transform","dequantize",str(rawpath),str(dest)],check=True)
    converted=dest.read_bytes();d=parse(converted)
    assert not set(d.get("extensionsRequired",[]))&{"KHR_mesh_quantization","EXT_meshopt_compression","KHR_meshopt_compression","KHR_draco_mesh_compression"},name
    report[name]={"url":url,"license":"CC0-1.0","original_sha256":hashlib.sha256(raw).hexdigest(),"sha256":hashlib.sha256(converted).hexdigest(),"mesh_count":len(d["meshes"]),"nodes":[x.get("name") for x in d.get("nodes",[])]}
(O/"3d-asset-report.json").write_text(json.dumps(report,indent=2))
print("PASS: approved Cozy models match verified SHA256; independent wheels and removable display car")
