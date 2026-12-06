"""Draws the tap-a-spot build wheel: ring, round option buttons (turret art from the pack), upgrade, sell, max, price pill, name plate."""
import sys, math, numpy as np
sys.path.insert(0,'/home/claude/tools')
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from mkui import grad, shadow, cheese, text, INK, CREAM, F, SS
GOLD=(246,196,84,255)
def circ(N,c,r,fill): m=Image.new('L',(N,N),0); ImageDraw.Draw(m).ellipse([c-r,c-r,c+r,c+r],fill=fill); return m
def wheel(out,W=520):
    S=SS; N=W*S; c=N/2; im=Image.new('RGBA',(N,N),(0,0,0,0)); ro,ri=N*0.43,N*0.33
    band=Image.new('L',(N,N),0); d=ImageDraw.Draw(band); d.ellipse([c-ro,c-ro,c+ro,c+ro],fill=255); d.ellipse([c-ri,c-ri,c+ri,c+ri],fill=0)
    im.alpha_composite(shadow(band,8*S,(0,6*S),120)); im.paste(Image.new('RGBA',(N,N),(26,22,34,170)),(0,0),band)
    ln=Image.new('RGBA',(N,N),(0,0,0,0)); d=ImageDraw.Draw(ln)
    for r,w in ((ro,7),(ri,5)): d.ellipse([c-r,c-r,c+r,c+r],outline=INK,width=(w+6)*S)
    for r,w in ((ro-3*S,7),(ri-3*S,5)): d.ellipse([c-r,c-r,c+r,c+r],outline=GOLD,width=w*S)
    im.alpha_composite(ln)
    d=ImageDraw.Draw(im); rm=(ro+ri)/2
    for i in range(24):
        a=i/24*2*math.pi; x,y=c+rm*math.cos(a),c+rm*math.sin(a); d.ellipse([x-3*S,y-3*S,x+3*S,y+3*S],fill=(246,196,84,150))
    im.resize((W,W),Image.LANCZOS).save(out)
def disc(out,inner_top,inner_bot,paint,W=220,rim=GOLD):
    S=SS; N=W*S; c=N/2; R=N*0.44; im=Image.new('RGBA',(N,N),(0,0,0,0))
    im.alpha_composite(shadow(circ(N,c,R,255),7*S,(0,8*S),160)); im.paste(Image.new('RGBA',(N,N),INK),(0,0),circ(N,c,R,255))
    im.paste(grad(N,N,(255,226,130,255),(196,128,40,255)) if rim==GOLD else grad(N,N,(190,194,206,255),(110,114,128,255)),(0,0),circ(N,c,R-7*S,255))
    im.paste(Image.new('RGBA',(N,N),INK),(0,0),circ(N,c,R-19*S,255)); inner=circ(N,c,R-25*S,255); im.paste(grad(N,N,inner_top,inner_bot),(0,0),inner)
    gl=Image.new('RGBA',(N,N),(0,0,0,0)); ImageDraw.Draw(gl).ellipse([c-R,c-R*1.5,c+R,c-R*0.05],fill=(255,255,255,34)); g2=Image.new('RGBA',(N,N),(0,0,0,0)); g2.paste(gl,(0,0),inner); im.alpha_composite(g2)
    layer=Image.new('RGBA',(N,N),(0,0,0,0)); paint(layer,N,c,R,S)
    sh=Image.new('RGBA',(N,N),(0,0,0,0)); sh.paste(Image.new('RGBA',(N,N),(0,0,0,150)),(0,6*S),layer.split()[3]); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(5*S))); im.alpha_composite(layer)
    im.resize((W,W),Image.LANCZOS).save(out)
def art_painter(path):
    def p(layer,N,c,R,S):
        a=Image.open(path); k=min(R*1.42/a.size[0],R*1.3/a.size[1]); a=a.resize((int(a.size[0]*k),int(a.size[1]*k)),Image.LANCZOS); layer.alpha_composite(a,(int(c-a.size[0]/2),int(c-a.size[1]/2)))
    return p
def arrow(layer,N,c,R,S):
    d=ImageDraw.Draw(layer); pts=[(0,-0.62),(0.58,0.02),(0.24,0.02),(0.24,0.6),(-0.24,0.6),(-0.24,0.02),(-0.58,0.02)]; P=[(c+x*R*0.82,c+y*R*0.82) for x,y in pts]
    d.polygon(P,fill=INK); d.line(P+[P[0]],fill=INK,width=int(16*S),joint='curve'); d.polygon(P,fill=(255,255,255,255))
def sell(layer,N,c,R,S):
    ch=cheese(int(R*1.15)); layer.alpha_composite(ch,(int(c-ch.size[0]/2-R*0.1),int(c-ch.size[1]/2-R*0.02)))
    d=ImageDraw.Draw(layer); text(d,(c+R*0.42,c+R*0.34),'+',ImageFont.truetype(F,int(R*0.7)),(255,255,255,255),INK,int(6*S))
def mx(layer,N,c,R,S): text(ImageDraw.Draw(layer),(c,c-R*0.04),'MAX',ImageFont.truetype(F,int(R*0.5)),CREAM,INK,int(6*S))
def pill(out,W=176,H=64):
    S=SS; im=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); m=Image.new('L',im.size,0); ImageDraw.Draw(m).rounded_rectangle([6*S,4*S,(W-6)*S,(H-10)*S],25*S,fill=255)
    im.alpha_composite(shadow(m,5*S,(0,5*S),150)); im.paste(Image.new('RGBA',im.size,INK),(0,0),m); m2=Image.new('L',im.size,0); ImageDraw.Draw(m2).rounded_rectangle([12*S,10*S,(W-12)*S,(H-16)*S],19*S,fill=255); im.paste(grad(im.size[0],im.size[1],(58,61,80,255),(34,36,48,255)),(0,0),m2)
    ch=cheese(36*S); im.alpha_composite(ch,(18*S,9*S)); im.resize((W,H),Image.LANCZOS).save(out)
def plate(out,W=360,H=76):
    S=SS; im=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); m=Image.new('L',im.size,0); ImageDraw.Draw(m).rounded_rectangle([6*S,4*S,(W-6)*S,(H-10)*S],22*S,fill=255)
    im.alpha_composite(shadow(m,5*S,(0,5*S),150)); im.paste(Image.new('RGBA',im.size,INK),(0,0),m); m2=Image.new('L',im.size,0); ImageDraw.Draw(m2).rounded_rectangle([13*S,11*S,(W-13)*S,(H-17)*S],16*S,fill=255); im.paste(grad(im.size[0],im.size[1],(252,240,202,255),(236,212,160,255)),(0,0),m2)
    im.resize((W,H),Image.LANCZOS).save(out)
if __name__=='__main__':
    wheel('ui/wheel.png'); SL=((104,110,140,255),(42,45,62,255))
    disc('ui/opt_chili.png',*SL,art_painter('ui/art_chili.png')); disc('ui/opt_honey.png',*SL,art_painter('ui/art_honey.png'))
    disc('ui/opt_up.png',(140,224,84,255),(40,140,48,255),arrow); disc('ui/opt_sell.png',(236,120,80,255),(150,48,36,255),sell); disc('ui/opt_max.png',(120,124,138,255),(66,68,80,255),mx,rim=None)
    pill('ui/pill.png'); plate('ui/plate.png')
    s=Image.new('RGBA',(1400,560),(96,150,150,255)); w=Image.open('ui/wheel.png'); s.alpha_composite(w,(10,20))
    for n,(x,y) in (('opt_chili',(40,60)),('opt_honey',(280,60))): s.alpha_composite(Image.open('ui/%s.png'%n),(x,y))
    for n,x in (('pill',62),('pill',302)): s.alpha_composite(Image.open('ui/pill.png'),(x,250))
    x=560
    for n in ('opt_up','opt_sell','opt_max','plate'): i=Image.open('ui/%s.png'%n); s.alpha_composite(i,(x,40)); x+=i.size[0]+10
    s.convert('RGB').save('menu_sheet.jpg',quality=92)
