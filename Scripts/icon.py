"""Regenerate the bundled icon with Pillow. No external images or network requests."""
from PIL import Image, ImageDraw, ImageFilter
from pathlib import Path
from io import BytesIO
from struct import pack

root = Path(__file__).resolve().parents[1]
S = 2
N = 1024*S

def shape(rect, radius):
    m = Image.new('L',(N,N)); ImageDraw.Draw(m).rounded_rectangle(tuple(v*S for v in rect),radius*S,fill=255)
    return m

def gradient(a,b):
    im = Image.new('RGB',(1,N))
    for i in range(N):
        x = min(1,max(0,(i/N-.08)/.84)); im.putpixel((0,i),tuple(round(c+(d-c)*x) for c,d in zip(a,b)))
    return im.resize((N,N))

def shadow(im,m,delta,blur,opacity):
    mask = Image.new('L',m.size);mask.paste(m,(0,S*delta));mask=mask.filter(ImageFilter.GaussianBlur(blur*S))
    im.paste((0,35,34,opacity),mask=mask.point(lambda p:p*opacity//255))

def tile(rect,r,top,bottom,deg=0):
    m=shape(rect,r)
    if deg: m=m.rotate(deg, resample=Image.Resampling.BICUBIC)
    layer=gradient(top,bottom).convert('RGBA');layer.putalpha(m)
    return layer,m

out=Image.new('RGBA',(N,N))
base,m=tile((100,100,924,924),189,(39,189,159),(0,92,85))
shadow(out,m,16,19,88);out.alpha_composite(base)
d=ImageDraw.Draw(out,'RGBA')
back,mb=tile((270,253,696,759),75,(142,255,213),(43,205,172),11)
shadow(out,mb,10,16,48);out.alpha_composite(back)
front,mf=tile((337,275,747,777),72,(255,255,250),(229,252,242))
shadow(out,mf,16,21,76);out.alpha_composite(front)
d=ImageDraw.Draw(out,'RGBA')
def rr(rect,r,fill): d.rounded_rectangle(tuple(x*S for x in rect),r*S,fill=fill)
rr((429,230,655,338),50,'#004D48');rr((449,240,635,308),35,'#C1F9D7')
rr((412,425,670,462),18,'#068779');rr((412,511,601,548),18,'#0C9B87');rr((412,597,534,634),18,'#1DAF95')
# A small lifted page corner.
d.polygon([(x*S,y*S) for x,y in [(588,777),(650,761),(717,718),(747,637),(747,716),(710,771)]],fill='#BAEDDF')
rr((600,632,747,777),60,'#ADE8D7')
rr((590,619,757,787),67,'#067168')
d.line([(x*S,y*S) for x,y in [(630,702),(662,733),(718,670)]],fill='#DAFFEB',width=19*S,joint='curve')
for x,y in [(630,702),(718,670)]: d.ellipse(((x-9)*S,(y-9)*S,(x+9)*S,(y+9)*S),fill='#DAFFEB')

blocks=[]
for typ,size in [(b'icp4',16),(b'icp5',32),(b'icp6',64),(b'ic07',128),(b'ic08',256),(b'ic09',512),(b'ic10',1024),(b'ic11',32),(b'ic12',64),(b'ic13',256),(b'ic14',512)]:
    img=out.resize((size,size),Image.Resampling.LANCZOS)
    if size==256: img.save(root/'Resources'/'Icon.png')
    stream=BytesIO();img.save(stream,format='PNG');data=stream.getvalue();blocks.append(typ+pack('>I',len(data)+8)+data)
body=b''.join(blocks);(root/'Resources'/'AppIcon.icns').write_bytes(b'icns'+pack('>I',len(body)+8)+body)
