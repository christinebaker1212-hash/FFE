"""Drive a ROM with PyBoy and take pictures.
  play.py ROM OUT.png "SCRIPT" [STATE_IN] [STATE_OUT]
SCRIPT: words: a b start select up down left right (press; `a*3` three times), w60 (wait frames),
s (picture), wr:ADDR=VAL (hex, write RAM), mash:N (press A every 20 frames N times, a picture each `mashs:N`).
All pictures go to one sheet."""
import sys,re,warnings
warnings.filterwarnings('ignore')
from pyboy import PyBoy
from PIL import Image
STUB=0xde80
def run(rom,script,si=None,so=None,hold=6,gap=14,cgb=None,hook=None):
    import tempfile,shutil,os
    t=tempfile.mkdtemp(); r=os.path.join(t,os.path.basename(rom)); shutil.copy(rom,r)
    p=PyBoy(r,window='null',sound_emulated=False,**({} if cgb is None else {'cgb':cgb})); p.set_emulation_speed(0)
    if si: p.load_state(open(si,'rb'))
    pics=[]
    def press(k,g=gap):
        p.button_press(k); p.tick(hold,False); p.button_release(k); p.tick(g,True)
    def shot(): p.tick(1,True); pics.append(p.screen.image.convert('RGB').copy())
    for w in script.split():
        m=re.match(r'^(a|b|start|select|up|down|left|right)(?:\*(\d+))?$',w)
        if m:
            for _ in range(int(m[2] or 1)): press(m[1])
        elif w=='s': shot()
        elif re.match(r"^[a-z]+(\+[a-z]+)+$",w):       # several buttons together
            for k in w.split('+'): p.button_press(k)
            p.tick(hold,False)
            for k in w.split('+'): p.button_release(k)
            p.tick(gap,True)
        elif re.match(r'^w\d+$',w): p.tick(int(w[1:]),True)
        elif w.startswith('wrs:'):       # wrs:BANK:ADDR=HEX  save RAM
            _,b,x=w.split(':'); a,v=x.split('=')
            for i,y in enumerate(bytes.fromhex(v)): p.memory[int(b,16),int(a,16)+i]=y
        elif w.startswith('wr:'):
            a,v=w[3:].split('='); 
            for i,x in enumerate(bytes.fromhex(v)):
                if 0xd000<=int(a,16)+i<0xe000 and rom.endswith('gbc'): p.memory[1,int(a,16)+i]=x
                elif 0xa000<=int(a,16)+i<0xc000: p.memory[0,int(a,16)+i]=x      # save RAM, bank 0
                else: p.memory[int(a,16)+i]=x
        elif w.startswith('call:'):      # call:ADDR[,b=..,c=..,a=..]  a routine of bank 0, from WRAM
            f=w[5:].split(','); r=dict((x.split('=')[0],int(x.split('=')[1],16)) for x in f[1:]); a=int(f[0],16); R=p.register_file
            code=bytes([0,0xfb,0xf5,0xc5,0xd5,0xe5]); 
            for k,op in(('b',6),('c',0xe),('d',0x16),('e',0x1e),('h',0x26),('l',0x2e),('a',0x3e)):
                if k in r: code+=bytes([op,r[k]])
            code+=bytes([0xcd,a&255,a>>8,0xf3,0xe1,0xd1,0xc1,0xf1,0xc9]); stub=STUB
            for i,x in enumerate(code): p.memory[stub+i]=x
            sp=R.SP-2; p.memory[sp]=R.PC&255; p.memory[sp+1]=R.PC>>8; R.SP=sp; R.PC=stub
        elif re.match(r'txt\d?:',w):       # Generation 1: a map text of these bytes (FE.. shop, F9 Pokémon Center PC, FC items PC, F5 vending ...)
            n=int(w[3]) if w[3]!=':' else 1; x=bytes.fromhex(w.split(':')[1]); d=open(rom,'rb').read(0x4000); a=re.search(rb'(?s)\xf0\xb8\xf5\x06\x01\x21..\xcd..\x21\x0c\xcf',d).start(); R=p.register_file; B=0xde40
            for i,v in enumerate(bytes([B+2*n&255,B>>8])*n+x): p.memory[B+i]=v
            p.memory[0xd2eb]=B&255; p.memory[0xd2ec]=B>>8; p.memory[0xff8c]=n; p.memory[0xd460]=0
            for i,v in enumerate(bytes([0,0xfb,0xf5,0xc5,0xd5,0xe5,0xcd,a&255,a>>8,0xf3,0xe1,0xd1,0xc1,0xf1,0xc9])): p.memory[STUB+i]=v
            sp=R.SP-2; p.memory[sp]=R.PC&255; p.memory[sp+1]=R.PC>>8; R.SP=sp; R.PC=STUB
        elif w.startswith('scr:'):       # Generation 2, in the field: run a script of these bytes
            c=0xd42a if 'crystal' in rom else 0xd152; m=p.memory
            for i,v in enumerate(bytes.fromhex(w[4:])): m[0xde90+i]=v
            for i,v in enumerate((1,0x90,0xde,0)): m[c+i]=v
            m[c-1]=255; m[c-2]=1; m[c-5]=m[c-5]|1
        elif w.startswith('scrb:'):      # scrb:BANK:ADDRESS  the script that stands there
            c=0xd42a if 'crystal' in rom else 0xd152; m=p.memory; b,a=(int(x,16) for x in w[5:].split(':'))
            for i,v in enumerate((b,a&255,a>>8,0)): m[c+i]=v
            m[c-1]=255; m[c-2]=1; m[c-5]=m[c-5]|1
        elif w.startswith('mash'):
            m=re.match(r'mash(s?)(b?):(\d+)(?::(\d+))?',w)
            for _ in range(int(m[3])):
                if m[1]: shot()
                press('b' if m[2] else 'a',int(m[4] or 20))
        elif w.startswith('rd:'):
            a,n=w[3:].split(','); print(a,' '.join('%02x'%p.memory[int(a,16)+i] for i in range(int(n))))
        elif w=='tn':                    # tile numbers on the screen (from video RAM; +100 = bank 1)
            m=p.memory; c=m[0xff40]; W=c&32 and m[0xff4a]<144 and m[0xff4b]<167; b=0x9c00 if c&(64 if W else 8) else 0x9800
            print('--- %x %s'%(b,'window' if W else 'scroll %d %d'%(m[0xff42],m[0xff43])))
            if not rom.endswith('gbc'):
                for y in range(18): print('%2d '%y+' '.join('%02x'%m[b+32*y+x] for x in range(20)))
                continue
            for y in range(18): print('%2d '%y+' '.join('%x%02x'%(m[1,b+32*y+x]>>3&1,m[0,b+32*y+x]) if m[1,b+32*y+x]&8 else ' %02x'%m[0,b+32*y+x] for x in range(20)))
        elif w[:3] in('tmj','tme'):      # the tile map in RAM as text (Japanese or English letters)
            import textlib,enc; b=0xc4a0 if 'crystal' in rom else 0xc3a0; C=textlib.codes('crystal' if b==0xc4a0 else 'gold')
            if w[2]=='e': T={**{0x79+i:c for i,c in enumerate('+-+|++')},**enc.CHAR}
            else: T={**textlib.D,**{k:v for k,v in C.items() if v and len(v)==1},**{0x79+i:c for i,c in enumerate('┌─┐│└┘')}}
            print('--- '+w[3:]); [print('%2d '%y+''.join(T.get(p.memory[b+20*y+x],'·')[:1] for x in range(20)).replace(' ' if w[2]=='j' else '\0','　')) for y in range(18)]
        else: raise SystemExit('? '+w)
    if so: p.save_state(open(so,'wb'))
    if hook: hook(p)
    p.stop(False); shutil.rmtree(t); return pics
def sheet(pics,cols=5,z=2):
    if not pics: return None
    w,h=pics[0].size; rows=(len(pics)+cols-1)//cols
    im=Image.new('RGB',((w*z+4)*min(cols,len(pics)),(h*z+4)*rows),(255,0,255))
    for i,x in enumerate(pics): im.paste(x.resize((w*z,h*z),0),((i%cols)*(w*z+4),(i//cols)*(h*z+4)))
    return im
if __name__=='__main__':
    a=sys.argv; P=run(a[1],a[3],*(x if x!='-' else None for x in a[4:6])); s=sheet(P)
    if s: s.save(a[2])
