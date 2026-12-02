from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageOps
p=Path("review_output/wash")
canvas=Image.new("RGB",(1640,2935),"#183749")
d=ImageDraw.Draw(canvas)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",23)
title=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",31)
d.text((24,20),"CARFIXIVO | Actual 3D wash gameplay",font=title,fill="white")
for r,(slug,label) in enumerate([("01-dirty","Dirty car"),("02-spray","Water spray"),("02b-runoff","Surface water runoff"),("03-foam","Foam applied"),("04-second-side","Second side"),("05-clean","Finished wash")]):
    for c,car in enumerate(["compact","coupe"]):
        x=24+c*808;y=75+r*475
        shot=Image.open(p/car/(slug+".png")).convert("RGB")
        canvas.paste(ImageOps.contain(shot,(784,441)),(x,y))
        d.text((x,y+443),car.upper()+" / "+label,font=font,fill="white")
canvas.save("review_output/wash-gameplay-review.jpg",quality=94)
