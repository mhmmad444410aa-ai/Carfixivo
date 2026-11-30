import concurrent.futures, hashlib, io, json, pathlib, time, urllib.request, zipfile
from PIL import Image, ImageDraw, ImageOps
out=pathlib.Path("review_output");out.mkdir(exist_ok=True)
sources=[
 ("devils-workshop","https://opengameart.org/sites/default/files/2D_Car_Pack_DevilsWorkShop_V01.zip","https://opengameart.org/content/2d-car-pack-0"),
 ("unluck-studio","https://opengameart.org/sites/default/files/Side%20view%20Cars_Game%20assets.zip","https://opengameart.org/content/side-view-cars-game-assets"),
 ("cozy-cars","https://grab3d.com/dl/2d/cozy-cars/cozy-cars-sprites.zip","https://grab3d.com/sprites/cozy-cars/"),
]
def inspect(source):
    name,url,page=source
    result={"source":name,"url":url,"license":"CC0-1.0","license_page":page}
    try:
        for attempt in range(2):
            try:
                req=urllib.request.Request(url,headers={"User-Agent":"Carfixivo-Asset-Audit/1.0"})
                with urllib.request.urlopen(req,timeout=35) as f:
                    raw=f.read(90_000_001)
                if len(raw)>90_000_000: raise ValueError("archive too large")
                break
            except OSError:
                if attempt: raise
                time.sleep(2)
        z=zipfile.ZipFile(io.BytesIO(raw))
        result["sha256"]=hashlib.sha256(raw).hexdigest()
        result["archive_bytes"]=len(raw)
        images=[]
        for item in z.infolist():
            if item.is_dir() or not item.filename.lower().endswith(".png") or item.file_size>25_000_000: continue
            try:
                with Image.open(io.BytesIO(z.read(item))) as im:
                    if im.width<64 or im.height<40 or im.width>8192 or im.height>8192:continue
                    rgba=im.convert("RGBA")
                    bbox=rgba.getbbox()
                    if not bbox:continue
                    images.append((item.filename,rgba.size,bbox,rgba.getchannel("A").getextrema()[0]<255))
            except Exception: continue
        if not images:raise ValueError("no qualifying PNG artwork")
        result["images"]=[{"path":n,"size":s,"bbox":b,"transparent":a} for n,s,b,a in images]
        # Prefer single vehicle frames and transparent original artwork, not thumbnails of store ads.
        candidates=[x for x in images if x[3] and not any(t in x[0].lower() for t in ("preview","vorschau","atlas","sheet","1x/","__macosx"))]
        if name=="cozy-cars":
            preferred=[x for x in candidates if "/2x/iso/" in x[0] and "_se" in x[0].lower()]
            if preferred:candidates=preferred
        if not candidates:candidates=images
        candidates=sorted(candidates,key=lambda x:x[0])
        if len(candidates)>24:candidates=[candidates[i*(len(candidates)-1)//23] for i in range(24)]
        canvas=Image.new("RGB",(1200,120+((len(candidates)+3)//4)*235),"#e9eff7")
        d=ImageDraw.Draw(canvas)
        d.text((24,20),name+" | original PNG files | CC0",fill="#1a3553")
        d.text((24,45),f"{len(images)} qualifying images | actual downloaded archive",fill="#1a3553")
        for i,(n,s,b,a) in enumerate(candidates):
            x=20+(i%4)*295;y=95+(i//4)*235
            d.rounded_rectangle((x,y,x+280,y+220),radius=14,fill="#ffffff",outline="#becbda",width=2)
            rgba=Image.open(io.BytesIO(z.read(n))).convert("RGBA")
            rgba=rgba.crop(rgba.getbbox())
            rgba.thumbnail((260,170),Image.Resampling.LANCZOS)
            canvas.paste(rgba,(x+(280-rgba.width)//2,y+8+(170-rgba.height)//2),rgba)
            d.text((x+10,y+180),pathlib.PurePosixPath(n).name[:39],fill="#172b43")
            d.text((x+10,y+197),f"{s[0]} x {s[1]}  alpha: {a}",fill="#52657a")
        canvas.save(out/(name+".jpg"),quality=95)
        result["status"]="downloaded_and_inspected"
    except Exception as e:
        result["status"]="failed";result["error"]=repr(e)
    return result
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as ex:
    results=list(ex.map(inspect,sources))
(out/"asset-report.json").write_text(json.dumps(results,indent=2))
for r in results:print(r["source"],r["status"],len(r.get("images",[])),r.get("error",""))
if not any(r["status"]=="downloaded_and_inspected" for r in results):raise SystemExit("No external assets validated")
