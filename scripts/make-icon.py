#!/usr/bin/env python3
# Draws the TidyBox app icon. Usage: python3 scripts/make-icon.py out.png  (needs: pip install cairocffi)
# Then: python3 -c "from PIL import Image; Image.open('out.png').save('Resources/AppIcon.icns')"
import cairocffi as cairo, math, sys
S=1024
def squircle(ctx,x,y,w,h,r):
    # continuous-ish corners via bezier
    k=0.62
    ctx.move_to(x+r,y)
    ctx.line_to(x+w-r,y); ctx.curve_to(x+w-r*(1-k),y,x+w,y+r*(1-k),x+w,y+r)
    ctx.line_to(x+w,y+h-r); ctx.curve_to(x+w,y+h-r*(1-k),x+w-r*(1-k),y+h,x+w-r,y+h)
    ctx.line_to(x+r,y+h); ctx.curve_to(x+r*(1-k),y+h,x,y+h-r*(1-k),x,y+h-r)
    ctx.line_to(x,y+r); ctx.curve_to(x,y+r*(1-k),x+r*(1-k),y,x+r,y)
    ctx.close_path()
def rrect(ctx,x,y,w,h,r):
    ctx.new_sub_path()
    ctx.arc(x+w-r,y+r,r,-math.pi/2,0); ctx.arc(x+w-r,y+h-r,r,0,math.pi/2)
    ctx.arc(x+r,y+h-r,r,math.pi/2,math.pi); ctx.arc(x+r,y+r,r,math.pi,1.5*math.pi); ctx.close_path()
surf=cairo.ImageSurface(cairo.FORMAT_ARGB32,S,S); c=cairo.Context(surf)
# drop shadow
for i in range(24):
    a=0.012
    squircle(c,100-i*0.5,110+i*0.9,824+i,824+i*0.4,190); c.set_source_rgba(0,0,0,a); c.fill()
X,Y,W=100,100,824
squircle(c,X,Y,W,W,190)
g=cairo.LinearGradient(0,Y,0,Y+W); g.add_color_stop_rgb(0,0.35,0.70,1.0); g.add_color_stop_rgb(1,0.05,0.36,0.93)
c.set_source(g); c.fill_preserve()
c.save(); c.clip()
# soft top highlight
g2=cairo.RadialGradient(512,140,10,512,140,620); g2.add_color_stop_rgba(0,1,1,1,0.28); g2.add_color_stop_rgba(1,1,1,1,0)
c.set_source(g2); c.paint()
c.restore()
# documents fanned
def doc(cx,cy,ang,col,lines=True):
    c.save(); c.translate(cx,cy); c.rotate(math.radians(ang))
    w,h=300,370
    # shadow
    rrect(c,-w/2+6,-h/2+14,w,h,34); c.set_source_rgba(0,0.1,0.35,0.22); c.fill()
    rrect(c,-w/2,-h/2,w,h,34); c.set_source_rgb(*col); c.fill()
    if lines:
        c.set_source_rgba(0.55,0.68,0.88,0.9)
        for i,lw in enumerate([200,230,170,215]):
            rrect(c,-w/2+40,-h/2+60+i*52,lw,22,11); c.fill()
    c.restore()
doc(425,450,-13,(0.86,0.92,1.0),False)
doc(605,445,11,(0.90,0.95,1.0),False)
doc(512,425,0,(1,1,1),True)
# tray: an inbox tray whose front edge dips in the middle, like the SF "tray" symbol
tx,ty,tw,th=196,560,632,262
r=56; notch_l=tx+170; notch_r=tx+tw-170; depth=64; slope=46
c.new_path()
c.move_to(tx+r,ty)
c.line_to(notch_l-slope,ty)
c.curve_to(notch_l-slope/3,ty,notch_l-slope/3,ty+depth,notch_l+slope/2,ty+depth)
c.line_to(notch_r-slope/2,ty+depth)
c.curve_to(notch_r+slope/3,ty+depth,notch_r+slope/3,ty,notch_r+slope,ty)
c.line_to(tx+tw-r,ty)
c.arc(tx+tw-r,ty+r,r,-math.pi/2,0)
c.line_to(tx+tw,ty+th-r); c.arc(tx+tw-r,ty+th-r,r,0,math.pi/2)
c.line_to(tx+r,ty+th); c.arc(tx+r,ty+th-r,r,math.pi/2,math.pi)
c.line_to(tx,ty+r); c.arc(tx+r,ty+r,r,math.pi,1.5*math.pi)
c.close_path()
c.save()
c.translate(0,10); c.set_source_rgba(0,0.12,0.45,0.25); c.fill_preserve(); c.restore()
gt=cairo.LinearGradient(0,ty,0,ty+th); gt.add_color_stop_rgb(0,1,1,1); gt.add_color_stop_rgb(1,0.86,0.92,1.0)
c.set_source(gt); c.fill()
surf.write_to_png(sys.argv[1])
