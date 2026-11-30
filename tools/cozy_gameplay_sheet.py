from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageOps
p=Path("review_output")
canvas=Image.new("RGB",(1640,2010),"#183749")
d=ImageDraw.Draw(canvas)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",23)
title=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",32)
d.text((24,20),"CARFIXIVO | Cozy workshop - actual integrated game",font=title,fill="white")
for r,(slug,label) in enumerate([("00-workshop-exterior","Expanded workshop"),("01-inspection","Inspect"),("03-exposed-hub","Remove and replace"),("05-service-complete","Completed repair")]):
    for c,car in enumerate(["compact","coupe"]):
        x=24+c*808;y=85+r*475
        shot=Image.open(p/car/(slug+".png")).convert("RGB")
        canvas.paste(ImageOps.contain(shot,(784,441)),(x,y))
        d.text((x,y+443),car.upper()+" / "+label,font=font,fill="white")
canvas.save(p/"cozy-gameplay-review.jpg",quality=94)
