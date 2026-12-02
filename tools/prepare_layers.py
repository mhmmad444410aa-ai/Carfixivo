from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageOps
import random, colorsys
P=Path("assets"); O=P/"layered"; O.mkdir(exist_ok=True)
G=Image.open(P/"garage.png").convert("RGB")
W=Image.open(P/"wheel.png").convert("RGB")
assert G.size==(1231,377) and W.size==(534,332)
def cut(src, pts, box, dest):
    scale=3
    a=Image.new("L",(src.width*scale,src.height*scale))
    ImageDraw.Draw(a).polygon([(x*scale,y*scale) for x,y in pts],fill=255)
    a=a.resize(src.size,Image.Resampling.LANCZOS)
    out=src.convert("RGBA"); out.putalpha(a); out=out.crop(box);out.save(O/dest)
    return out
# Trace the approved illustrated vehicle's silhouette, not a rectangular crop.
car=cut(G,[(358,245),(357,220),(363,196),(371,180),(387,160),(402,149),(405,126),(413,102),(426,77),(445,54),(470,40),(498,30),(531,26),(571,27),(611,33),(647,44),(671,59),(690,83),(704,114),(711,117),(725,116),(737,122),(743,135),(744,150),(769,165),(786,184),(794,211),(794,241),(802,259),(803,280),(797,300),(784,315),(769,322),(740,323),(713,312),(702,297),(573,298),(563,318),(546,333),(521,339),(496,337),(476,325),(463,305),(456,291),(440,288),(431,302),(417,313),(398,315),(380,305),(369,290),(362,271)],(354,23,807,342),"car.png")
# Preserve original highlights while tinting only red paint, never glass, chrome or tyres.
for k,hue in enumerate([0.0,.12,.31,.55,.75,.91]):
    out=car.copy(); px=out.load()
    for y in range(out.height):
        for x in range(out.width):
            r,g,b,a=px[x,y]
            h,s,v=colorsys.rgb_to_hsv(r/255,g/255,b/255)
            if a and s>.37 and (h<.065 or h>.94) and r>g*1.35 and r>b*1.15:
                rr,gg,bb=colorsys.hsv_to_rgb(hue,s,v)
                px[x,y]=(int(rr*255),int(gg*255),int(bb*255),a)
    out.save(O/f"car_{k}.png")
wheel=cut(W,[(299,207),(309,185),(331,169),(359,157),(393,148),(425,146),(455,150),(482,161),(502,179),(515,201),(519,230),(520,267),(511,291),(488,310),(457,321),(421,327),(379,325),(346,315),(324,298),(309,275),(300,251)],(296,144,522,329),"tyre.png")
cut(W,[(132,150),(141,122),(159,102),(182,92),(208,89),(229,100),(245,119),(253,143),(252,164),(242,186),(222,204),(200,210),(179,204),(159,192),(145,173)],(128,87,256,212),"hub.png")
# Independent bay scenery: illustrated props remain on the edges, central work area is clear.
# Make four distinct palettes and perspective floor plans. Never retain the baked-in car.
for name,wall,light,floor in [
 ("garage",(45,88,115),(119,183,207),(51,68,81)),
 ("wash",(24,99,134),(104,211,230),(54,107,121)),
 ("paint",(75,67,117),(176,165,224),(62,65,99)),
 ("wheel",(92,65,56),(211,157,102),(87,76,73))]:
    bg=Image.new("RGB",(1280,720)); d=ImageDraw.Draw(bg)
    for y in range(720):
        t=min(y/455,1); c=tuple(int(wall[i]*(1-t)+light[i]*t) for i in range(3))
        if y>=455:
            u=(y-455)/265;c=tuple(int(floor[i]*(1-u)+int(floor[i]*.6)*u) for i in range(3))
        d.line((0,y,1280,y),fill=c)
    d.rounded_rectangle((265,60,1015,455),radius=28,fill=tuple(max(0,c-20) for c in wall),outline=(31,48,65),width=8)
    d.rounded_rectangle((287,81,993,428),radius=22,fill=light,outline=(221,238,243),width=4)
    for x in range(300,1000,86):
        d.line((x,85,x,424),fill=wall,width=4)
    for y in (142,230,318,406):d.line((291,y,989,y),fill=wall,width=3)
    d.rectangle((0,450,1280,466),fill=(28,43,55))
    for x in range(-1280,2600,240):d.line((640,457,x,720),fill=(90,115,128),width=3)
    for y in (488,528,590,675):d.line((0,y,1280,y),fill=(105,127,140),width=3)
    d.polygon([(300,520),(980,520),(1100,635),(180,635)],fill=(26,41,54))
    d.line([(300,520),(980,520),(1100,635),(180,635),(300,520)],fill=(235,175,46),width=12)
    # Reuse only scenery details from the original illustration, never its whole scene.
    left=G.crop((0,0,215,377)).resize((250,470),Image.Resampling.LANCZOS)
    right=G.crop((1010,0,1231,377)).resize((250,470),Image.Resampling.LANCZOS)
    if name!="garage":
        tint=Image.new("RGB",left.size,wall);left=Image.blend(left,tint,.20);right=Image.blend(right,tint,.20)
    bg.paste(left,(0,58));bg.paste(right,(1030,58))
    for x in (400,880):
        d.rounded_rectangle((x-85,20,x+85,49),radius=13,fill=(244,247,231),outline=(45,61,73),width=4)
    if name=="wash":
        for x in (325,950):d.rectangle((x,165,x+15,435),fill=(35,74,95))
    elif name=="paint":
        for x in (325,955):
            d.rounded_rectangle((x,115,x+27,410),radius=12,fill=(238,240,255),outline=(123,127,186),width=5)
    elif name=="wheel":
        for x in (270,985):d.rounded_rectangle((x,105,x+36,520),radius=10,fill=(33,109,164),outline=(17,49,77),width=6)
    bg.save(O/f"bay_{name}.jpg",quality=94)
# Genuine transparent dirt and foam textures, independent of the vehicle.
rng=random.Random(31)
for i in range(6):
    a=Image.new("RGBA",(128,128));d=ImageDraw.Draw(a)
    for j in range(24):
        x=rng.randint(25,103);y=rng.randint(25,103);r=rng.randint(5,21)
        d.ellipse((x-r,y-r,x+r,y+r),fill=rng.choice([(104,61,32,235),(141,88,42,235),(176,124,70,230),(91,53,30,240)]))
    a.save(O/f"dirt_{i}.png")
a=Image.new("RGBA",(128,128));d=ImageDraw.Draw(a)
for j in range(22):
    x=rng.randint(21,107);y=rng.randint(21,107);r=rng.randint(8,21)
    d.ellipse((x-r,y-r,x+r,y+r),fill=(236,250,255,235),outline=(151,218,238,250),width=2)
    d.ellipse((x-r/2,y-r/2,x-r/5,y-r/5),fill=(255,255,255,255))
a.save(O/"foam.png")
assert car.getpixel((0,0))[3]==0 and car.getpixel((200,160))[3]>0
assert wheel.getpixel((0,0))[3]==0
print("Prepared independent illustrated car, paint variants, tyre, hub, four empty bays, dirt and foam.")


# Produce the actual Android launcher icon every build, after extracting the old art archive.
# Supersampled original composition with the game's own isolated car, no text or Godot logo.
import math
N=1024
icon=Image.new("RGBA",(N,N))
pix=icon.load()
for y in range(N):
    for x in range(N):
        u=(x-490)/720; v=(y-355)/690
        glow=max(0.0,1.0-math.sqrt(u*u+v*v))
        pix[x,y]=(int(11+22*glow),int(23+90*glow),int(44+126*glow),255)
d=ImageDraw.Draw(icon)
d.rounded_rectangle((32,32,992,992),radius=226,outline=(72,154,191,255),width=10)
d.rounded_rectangle((49,49,975,975),radius=205,outline=(22,51,80,255),width=4)
# Illuminated circular workshop bay, behind the vehicle.
d.ellipse((115,110,909,904),fill=(15,47,76,255),outline=(56,130,165,255),width=10)
d.arc((122,117,902,897),195,347,fill=(93,208,233,255),width=14)
d.arc((137,132,887,882),18,145,fill=(246,179,71,255),width=13)
d.polygon([(120,690),(904,690),(957,835),(67,835)],fill=(12,28,47,255))
d.line((140,778,884,778),fill=(66,131,155,255),width=8)
shadow=Image.new("RGBA",(N,N)); sd=ImageDraw.Draw(shadow)
sd.ellipse((120,620,904,811),fill=(0,0,0,175))
icon.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(26)))
hero=car.copy()
factor=min(840/hero.width,635/hero.height)
hero=hero.resize((round(hero.width*factor),round(hero.height*factor)),Image.Resampling.LANCZOS)
# Center the original vehicle, preserving its aspect ratio and transparency.
icon.alpha_composite(hero,((N-hero.width)//2,170+(635-hero.height)//2))
# Clean metallic wrench emblem in a compact circular badge, with no lettering.
badge=Image.new("RGBA",(260,260)); bd=ImageDraw.Draw(badge)
bd.ellipse((8,8,252,252),fill=(15,30,49,255),outline=(242,182,67,255),width=13)
bd.line((78,182,163,97),fill=(8,18,31,255),width=51)
bd.line((78,182,163,97),fill=(185,211,226,255),width=37)
bd.ellipse((49,153,107,211),fill=(185,211,226,255),outline=(82,109,129,255),width=5)
bd.ellipse((67,171,89,193),fill=(15,30,49,255))
bd.polygon([(136,104),(143,62),(169,43),(190,46),(170,79),(192,97),(221,73),(222,98),(205,126),(175,139),(152,129)],fill=(215,230,239,255))
bd.line((91,168,152,107),fill=(245,253,255,255),width=7)
icon.alpha_composite(badge,(735,735))
icon.resize((512,512),Image.Resampling.LANCZOS).convert("RGB").save(P/"icon.png",optimize=True)
assert Image.open(P/"icon.png").size==(512,512)
print("New Carfixivo 512x512 launcher icon generated.")
