"""Scripted PyBoy driver for LADX tests.  from play import Game"""
import io, os
from pyboy import PyBoy
from PIL import Image
class Game:
    def __init__(s, rom, cgb=True, sav=None):
        ram=rom+'.ram'
        if os.path.exists(ram): os.remove(ram)
        if sav: open(ram,'wb').write(sav)
        s.pb=PyBoy(rom,window='null',cgb=cgb,sound_emulated=False,log_level='ERROR'); s.pb.set_emulation_speed(0); s.m=s.pb.memory; s.f=0
    def run(s,n=1,each=None):
        for _ in range(n):
            s.pb.tick(1,True); s.f+=1
            if each: each(s)
    def press(s,b,hold=4,after=8):
        for x in b.split('+'): s.pb.button_press(x)
        s.run(hold)
        for x in b.split('+'): s.pb.button_release(x)
        s.run(after)
    def img(s): return s.pb.screen.image.convert('RGB').copy()
    def shot(s,p,k=2): i=s.img(); i.resize((160*k,144*k),0).save(p)
    def save(s): b=io.BytesIO(); s.pb.save_state(b); return b.getvalue()
    def load(s,b): s.pb.load_state(io.BytesIO(b))
    def stop(s): s.pb.stop(save=False)
def sheet(ims,w=4,k=2,gap=4):
    h=(len(ims)+w-1)//w; im=Image.new('RGB',(w*(160*k+gap),h*(144*k+gap)),(255,0,255))
    for i,x in enumerate(ims): im.paste(x.resize((160*k,144*k),0),(i%w*(160*k+gap),i//w*(144*k+gap)))
    return im
def give(g):
    """sword, shield, all items, instruments, lots of rupees; clears the 'no menu yet' flags"""
    for i,v in enumerate((1,4,2,3,5,6,7,8,9,10,11,12)): g.m[0xdb00+i]=v
    for a,v in ((0xdb44,2),(0xdb4e,2),(0xdb43,2),(0xdb49,7),(0xdb5e,0x09),(0xdb5d,0x99),(0xdb5b,14),(0xdb5a,14*8),(0xdb0c,1),(0xdb4d,0x30),(0xdb45,0x30)): g.m[a]=v
    for i in range(8): g.m[0xdb65+i]=2
def warp(g,cat,mp,room,x=0x50,y=0x60,n=220):
    """leave for map category cat (0 overworld, 1 indoor), map mp, room"""
    for a,v in ((0xd401,cat),(0xd402,mp),(0xd403,room),(0xd404,x),(0xd405,y),(0xc16b,0),(0xc16c,0),(0xc11c,3)): g.m[a]=v
    g.run(n)
