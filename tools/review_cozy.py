import hashlib,json,pathlib,struct,urllib.request,time,subprocess
root=pathlib.Path("art-review")
out=pathlib.Path("cozy_output")
out.mkdir(exist_ok=True)
dest=root/"models";dest.mkdir(exist_ok=True)
assets={"car-workshop":2714632,"compact-car":1156756,"coupe":1118588}
def get(url):
    for attempt in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"Carfixivo-Cozy-Review/1.0"}),timeout=30) as response:
                return response.read(10_000_001)
        except OSError:
            if attempt==2:raise
            time.sleep(2**attempt)
def gltf(data):
    assert data[:4]==b"glTF" and struct.unpack_from("<I",data,8)[0]==len(data)
    return json.loads(data[20:20+struct.unpack_from("<I",data,12)[0]])
report={}
for slug,size in assets.items():
    url=f"https://grab3d.com/dl/{slug}/{slug}.glb"
    raw=get(url)
    assert len(raw)==size,(slug,len(raw),size)
    doc=gltf(raw)
    path=dest/(slug+".glb")
    path.write_bytes(raw)
    if set(doc.get("extensionsUsed",[]))&{"KHR_mesh_quantization","EXT_meshopt_compression","KHR_meshopt_compression","KHR_draco_mesh_compression"}:
        tmp=pathlib.Path("/tmp")/(slug+".glb")
        tmp.write_bytes(raw)
        subprocess.run(["/tmp/carfixivo-gltf/node_modules/.bin/gltf-transform","dequantize",str(tmp),str(path)],check=True)
    converted=path.read_bytes()
    d=gltf(converted)
    assert not set(d.get("extensionsRequired",[]))&{"KHR_mesh_quantization","EXT_meshopt_compression","KHR_meshopt_compression","KHR_draco_mesh_compression"}
    nodes=[{"name":n.get("name",""),"mesh":n.get("mesh"),"children":n.get("children",[]),"translation":n.get("translation")} for n in d.get("nodes",[])]
    report[slug]={"source":url,"license":"CC0-1.0","original_sha256":hashlib.sha256(raw).hexdigest(),"converted_sha256":hashlib.sha256(converted).hexdigest(),"mesh_count":len(d.get("meshes",[])),"nodes":nodes}
(out/"asset-report.json").write_text(json.dumps(report,indent=2))
print("PASS: three genuine publisher GLBs downloaded and inspected")
