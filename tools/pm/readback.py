"""Play every text of the script in a built game and read the letters back from the picture.
  readback.py GAME BUILT_ROM ORIGINAL_ROM STATE PART/PARTS [loc] [id,id,...]
STATE: a save state of BUILT_ROM in which the player stands in a room and can walk.
Each text runs from its own place in the ROM through the game's own text routines; whenever the box stands still
the rows are read by comparing the pixels with our letters. A text that does not show exactly the English of
script/pokemon/text.json (names and numbers from RAM: anything) is listed."""
import sys,re,json,os,io,warnings,tempfile,shutil
warnings.filterwarnings('ignore')
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import enc,textlib as T,apply as A
import numpy as np
from pyboy import PyBoy
game,rom,orig,state,part=sys.argv[1:6]; rest=sys.argv[6:]; loc='loc' in rest; ids=[int(i) for r in rest if r not in('loc','ja') for i in r.split(',')]
gen=2 if game in('gold','silver','crystal') else 1; crystal=game=='crystal'
G=[]
for c in enc.CODE:
    if c in enc.NARROW and c not in ' _l':
        g=np.array([[bool(v) for v in r] for r in enc.NARROW[c]]); G.append((g.shape[1],g.sum(),c,g))
G.sort(key=lambda t:(-t[0],-t[1]))
def read(px):
    """one row of 8 x n pixels -> text ('#' where nothing fits)"""
    x=0; out=''; n=px.shape[1]; col=px.any(0); gap=0
    while x<n:
        if not col[x]: gap+=1; x+=1; continue
        if out and gap>=3: out+=' '
        for w,_,c,g in G:
            # a sign may begin with empty columns
            if x+w<=n and (px[:,x:x+w]==g).all() and (x+w==n or not col[x+w]): out+=c; x+=w; break
        else:
            out+='#'
            while x<n and col[x]: x+=1
        gap=0
    return out
def expect(en):
    en=re.sub(r'<(DONE|PROMPT)>$','',A.names(en,loc)); r=''
    for t in re.split(r'(\{[A-Z0-9]+\}|<[A-Z]+>|[|/\\^ ]+)',en):
        if not t: continue
        if t[0]=='<' or t[:4] in('{RAM','{NUM','{BCD','{BUF','{DAY'): r+=r'.*?'
        elif t[:5]=='{DOTS': r+=r'[. ]*'
        elif t[0]=='{': continue
        elif re.match(r'[|/\\^ ]+$',t): r+=r'\s*' if r.endswith('-') else r'\s+'
        else: r+=re.sub(r'\\?-(?=.)',r'-\\s?',re.escape(t.replace('l','I')))
    r=re.sub(r'(\\s[+*])+',r'\\s*',r)
    return r'\s*'+r+r'\s*'
tmp=tempfile.mkdtemp(); R=os.path.join(tmp,os.path.basename(rom)); shutil.copy(rom,R)
p=PyBoy(R,window='null',sound_emulated=False); p.set_emulation_speed(0); st=open(state,'rb').read(); m=p.memory
src=open(orig,'rb').read(); d0=open(rom,'rb').read(0x4000)
PT={'red':0x3c67,'green':0x3c67,'blue':0x3c8d,'yellow':0x3c42}.get(game)
if gen==1: g=re.search(rb'(?s)\xf0[\xf3\xf4]\xd5\xa7\x20.\x11(..)\x18.\x11..\xcd..\x60\x69\x11(..)',src[:0x4000]); NICK=[int.from_bytes(x,'little') for x in g.groups()]
else: NICK=[0xcafc,0xcaf6,0xcb2a] if not crystal else [0xc616,0xc61c,0xc64c]
MAP=0xc4a0 if crystal else 0xc3a0
def start(o,args):
    b,a=o>>14,o%0x4000+(0x4000 if o>=0x4000 else 0)
    if gen==1:
        F=0xde30; code=bytes([8,0xf0,0xb8,0xf5,0x3e,b,0xe0,0xb8,0xea,0,0x20,0x21,a&255,a>>8,0xcd,PT&255,PT>>8,0xf1,0xe0,0xb8,0xea,0,0x20,0x3e,1,0xea,F&255,F>>8,0x21,0,0,0xc9,0x50])
        z=0xde42; code=code[:-4]+bytes([(z+len(code)-1)&255,(z+len(code)-1)>>8])+code[-2:]
        # `ld hl,..` in front of the ret points at the 50 behind it
        for i,v in enumerate(code): m[z+i]=v
        m[F]=0; m[0xde40]=z&255; m[0xde41]=z>>8; r=re.search(rb'(?s)\xf0\xb8\xf5\x06\x01\x21..\xcd..\x21\x0c\xcf',d0).start(); Rg=p.register_file
        m[0xd2eb]=0x40; m[0xd2ec]=0xde; m[0xff8c]=1; m[0xd460]=0
        for i,v in enumerate(bytes([0,0xfb,0xf5,0xc5,0xd5,0xe5,0xcd,r&255,r>>8,0xf3,0xe1,0xd1,0xc1,0xf1,0xc9])): m[0xde80+i]=v
        sp=Rg.SP-2; m[sp]=Rg.PC&255; m[sp+1]=Rg.PC>>8; Rg.SP=sp; Rg.PC=0xde80
        return lambda: m[F]==1
    b=b or 1; c=0xd42a if crystal else 0xd152
    for i,v in enumerate(bytes([0x47,0x4b,b,a&255,a>>8,0x90])): m[1,0xde90+i]=v
    for i,v in enumerate((1,0x90,0xde,0)): m[1,c+i]=v
    m[1,c-1]=255; m[1,c-2]=1; m[1,c-5]=m[1,c-5]|1
    return lambda: m[1,c-1]==0
def grab():
    s=p.screen.ndarray[:,:,:3].astype(int).sum(2); px=s[104:136,8:152]<300
    if m[MAP+16*20+18]==0xee: px[24:32,136:]=False
    return px
def play(o,st_):
    p.load_state(io.BytesIO(st))
    Q=[int(a[2:4]+a[:2],16) for k,a in st_['args'].items() if k[:3]=='RAM']+NICK; Q=[q for q in Q if q>=0xc000]
    def names():
        for q in Q:
            for i,v in enumerate((0x80,0x81,0x82,0x83,0x84,0x50)):
                if gen==2 and q>=0xd000: m[1,q+i]=v
                else: m[q+i]=v
    names()
    if gen==2: a=0xcfc0 if crystal else 0xd1ab; m[1,a]=m[1,a]|0x10
    done=start(o,st_['args']); 
    for _ in range(24 if gen==2 else 1): p.tick(1,False); names()
    rows=[]; last=None; same=0; prev=[]
    ticks=0
    while ticks<1500:
        p.tick(6,True); ticks+=6; px=grab(); fin=done()
        if last is not None and (px==last).all(): same+=1
        else: same=0
        last=px
        if same>=(1 if fin and gen==1 else 3):
            now=[t for t in(read(px[y:y+8]) for y in range(0,32,8)) if t]
            k=next((k for k in range(min(len(prev),len(now)),0,-1) if prev[-k:]==now[:k]),0)
            if not k:                     # a row that went on behind a wait, perhaps one row higher now
                k=next((k for k in range(min(len(prev),len(now)),0,-1) if prev[len(prev)-k:-1]==now[:k-1] and now[k-1].startswith(prev[-1])),0)
                if k: rows[-1]=now[k-1]
            rows+=now[k:]; prev=now; same=0; last=None
            if fin: break
            p.button_press('a'); p.tick(3,False); p.button_release('a'); p.tick(3,False); ticks+=6
    if os.environ.get('MAP'):
        b=0x9c00 if m[0xff40]&0x40 and gen==1 else 0x9800
        for y in range(12,18): print(' '.join('%02x'%m[MAP+20*y+x] for x in range(20)),'|',' '.join('%02x'%m[0,0x9c00+32*y+x] for x in range(20)),'|',' '.join('%02x'%m[0,0x9800+32*y+x] for x in range(20)))
    if os.environ.get('MAP'): W=0xdf00 if not crystal else 0xc000; print('W',bytes(m[W:W+48]).hex(' ')); print('80',bytes(m[0x8800:0x8810]).hex(' '),'e2',bytes(m[0x8e20:0x8e30]).hex(' '))
    if os.environ.get('PIC'): p.screen.image.convert('RGB').resize((480,432)).save(os.environ['PIC'])
    return rows,ticks<1500
i0,n0=map(int,part.split('/')); rows=[r for r in json.load(open(os.path.join(H,'../../script/pokemon/text.json'))) if game in r['where'] and r['en'] and not r['ja'].endswith('<DEX>')]
if ids: rows=[r for r in rows if r['id'] in ids]
bad=n=0
for r in rows[i0::n0]:
    h=r['where'][game][0]; o=int(h,16); s=T.stream(src,o,game); got,ok=play(o,s); n+=1; t=' '.join(got).replace('l','I')
    if '{ASM}' in r['en'][-7:]: ok=True; e=expect(r['en'])+'.*'            # (what the code behind the text does is not the text)
    else: e=expect(r['en'])
    if not re.fullmatch(e,t) or not ok: bad+=1; print(r['id'],h,'' if ok else '(does not end)','|',' / '.join(got),'|',r['en'][:200],flush=True)
print('%s part %s: %d texts, %d to look at'%(os.path.basename(rom),part,n,bad)); p.stop(False); shutil.rmtree(tmp)
