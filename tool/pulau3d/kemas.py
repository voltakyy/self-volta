from PIL import Image, ImageFilter
import glob,os
D='/home/claude/self-volta/assets/pulau/'; os.makedirs(D,exist_ok=True)
for f in sorted(glob.glob('out/*.png')):
    n=os.path.basename(f)[:-4]; m=Image.open(f).convert('RGBA')
    if n=='bukit': pass
    elif n=='awan':
        # tepi berbulu halus: inti tetap terbaca, pinggirnya larut
        # premultiply supaya tepinya tidak menghitam
        p=m.convert('RGBa'); a=p.filter(ImageFilter.GaussianBlur(5)); g=p.filter(ImageFilter.GaussianBlur(14))
        g=Image.blend(Image.new('RGBa',m.size),g,.55); 
        from PIL import ImageChops
        m=ImageChops.lighter(a,g).convert('RGBA').resize((360,180),Image.LANCZOS)
    else:
        import numpy as np
        m=m.convert('RGBa').resize((320,320),Image.LANCZOS).convert('RGBA'); a=np.array(m).astype('float32')
        y,x=np.mgrid[0:320,0:320]; ss=lambda t:np.clip(t,0,1)**2*(3-2*np.clip(t,0,1))
        mask=ss(np.minimum(np.minimum(x,319-x),319-y)/42); al=a[...,3]/255; solid=ss((al-.62)/.25)
        a[...,3]*=mask+(1-mask)*solid; m=Image.fromarray(a.round().astype('uint8'))
    m.save(D+n+'.webp',quality=88,method=6)
