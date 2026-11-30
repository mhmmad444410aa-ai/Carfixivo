from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageOps
p=Path("cozy_output")
im=Image.new("RGB",(1640,1510),"#152b40")
d=ImageDraw.Draw(im)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",23)
title=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",31)
d.text((24,18),"CARFIXIVO | Actual Godot asset review - not gameplay",font=title,fill="white")
for r,slug in enumerate(["car-workshop","compact-car","coupe"]):
    for c,view in enumerate(["front","rear"]):
        x=24+c*808;y=76+r*470
        shot=Image.open(p/(slug+"-"+view+".png")).convert("RGB")
        im.paste(ImageOps.contain(shot,(784,441)),(x,y))
        d.text((x,y+443),slug+" / "+view,font=font,fill="white")
im.save(p/"cozy-review.jpg",quality=94)
