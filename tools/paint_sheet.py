from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageOps
p=Path("review_output/paint")
canvas=Image.new("RGB",(1640,2010),"#302b47")
d=ImageDraw.Draw(canvas)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",23)
title=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",31)
d.text((24,20),"CARFIXIVO | Actual 3D paint gameplay",font=title,fill="white")
for r,(slug,label) in enumerate([("01-original","Original colour"),("02-spray","Progressive spray"),("03-second-side","Second side"),("04-finished","Finished colour")]):
    for c,car in enumerate(["compact","coupe"]):
        x=24+c*808;y=75+r*475
        shot=Image.open(p/car/(slug+".png")).convert("RGB")
        canvas.paste(ImageOps.contain(shot,(784,441)),(x,y))
        d.text((x,y+443),car.upper()+" / "+label,font=font,fill="white")
canvas.save("review_output/paint-gameplay-review.jpg",quality=94)
