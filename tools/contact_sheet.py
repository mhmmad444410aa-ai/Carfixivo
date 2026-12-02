from PIL import Image, ImageDraw, ImageOps, ImageFont
from pathlib import Path
p=Path("review_output")
names=[("00-workshop-exterior","01  /  New workshop building"),("01-inspection","02  /  Inspection inside the workshop"),("02-loosen","03  /  Remove the bolts"),("03-exposed-hub","04  /  Remove the old wheel"),("04-refit","05  /  Fit the replacement"),("05-service-complete","06  /  Repair completed")]
canvas=Image.new("RGB",(1640,1515),"#152a39")
draw=ImageDraw.Draw(canvas)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",23)
big=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",32)
draw.text((24,20),"CARFIXIVO  /  Actual engine screenshots",fill="#f5f9fc",font=big)
for i,(name,label) in enumerate(names):
    x=24+(i%2)*808;y=80+(i//2)*470
    im=Image.open(p/(name+".png")).convert("RGB")
    assert im.width>600 and im.height>300
    im=ImageOps.contain(im,(784,441),Image.Resampling.LANCZOS)
    canvas.paste(im,(x,y))
    draw.text((x,y+443),label,fill="#e8f0f5",font=font)
canvas.save(p/"workshop-review.jpg",quality=94)
