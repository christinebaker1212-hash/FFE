"""Gold, Silver, Crystal: addresses, tables, menus.  Addresses are those of Gold (Rev 1); the same
code is looked up in the other versions."""
import os,re,json,textwrap
import build,sig,enc,textlib as T,asm,gen1,apply as A
from build import *
DAYS=('Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday')
class Gen2(gen1.Gen1):
    first=0x40
    LOWER={62}          # the frame of a menu covers the first row of the text box
    SKIP={657,3686,3687,3689,3690,3691,3692,3694}      # parts of the questions about the time: see clock()
    def setup(s):
        g=s.game; c=g=='crystal'; a=s.adr; s.c=c
        s.cart=s.src[0x147]
        if c: s.first=0x60
        ps=s.ps=s.src.index(bytes.fromhex('e51afe502009444de1c9d113'))
        def jz(code):
            i=s.src.index(bytes([0xfe,code,0xca]),ps); return i+3,s.w16(i+3)
        s.jz=jz
        cont,para=jz(0x4c)[1],jz(0x51)[1]
        s.defs=dict(PLACESTRING=ps,TEXTCMD=a(0,0x1286,18),LETTERDELAY=0x3109 if c else 0x319e,DELAYFRAMES=a(0,0x33c,14),
          CLEARAREA=0xfa0 if c else 0xe8f,SCROLL1=0x13af if c else 0x122c,SHOWTEXT=0x13d9 if c else 0x1249,PRINTNUM=0x30fd if c else 0x31f9,PRINTBCD=a(0,0x3a42,16),
          WAITBUTTON=a(0,0xa55,20),ARROWON=0x13f4 if c else 0x1264,ARROWOFF=0x13fa if c else 0x126a,WEEKDAY=a(0,0x351b,12),
          LOADTRAINER=0x5957 if c else 0x5910,LTBANK=0xe,wCLASS=0xd264 if c else 0xd10f,wCLASSNAME=0xc64c if c else 0xcb2a,wTRNAME=0xd05b if c else 0xcf87,
          SCRHI=0xc4 if c else 0xc3,ROW0=0xc5a5 if c else 0xc4a5,ROW1=0xc5b9 if c else 0xc4b9,ROW2=0xc5cd if c else 0xc4cd,ROW3=0xc5e1 if c else 0xc4e1,LASTROW=18,wLINK=0xc2dc if c else 0xd03c,
          hMAPLO=0xffd6 if c else 0xffd8,hFRAME=0xff9b if c else 0xff9d,hMAPHI=0xffd7 if c else 0xffd9,hBANK=0xff9d if c else 0xff9f,hTB=0xffee,hFL=0xff99,hTL=0xfff2 if c else 0xff9b,hLSL=0xffeb,hLSH=0xffed,
          hTURN=0xffe4 if c else 0xffe6,wBATTLE=0xd25e if c else 0xd108,wMYMON=0xc61c if c else 0xcafc,wENMON=0xc616 if c else 0xcaf6)
        assert s.src[s.defs['CLEARAREA']:][:2]==b'\x3e\x7f'
        s.W=0xc000 if c else 0xdf00
        if c: s.defs['PRINTNUM']=0x3164; assert s.src[0x3164:0x3169]==b'\xf0\x9d\xf5\x3e\x03'
        else: assert s.src[0x31f9:0x31fd]==bytes.fromhex('c5afe0b5')
        for k,x in(('wPLAYER',0x52),('wRIVAL',0x53),('wMOM',0x49),('wRED',0x38),('wGREEN',0x39)):
            p=jz(x)[1]; assert s.src[p:p+2]==b'\xd5\x11'; s.defs[k]=s.w16(p+2)
        assert all(v<0x4000 for k,v in s.defs.items() if k in('PLACESTRING','TEXTCMD','LETTERDELAY','DELAYFRAMES','CLEARAREA','SCROLL1','SHOWTEXT','PRINTNUM','PRINTBCD','WAITBUTTON','ARROWON','ARROWOFF','WEEKDAY'))
        s.defs.update(xSTRINGS=8,XLONG=5 if s.loc else 2,SCREEN=0xc4a0 if s.c else 0xc3a0,ATTRS=0xcdcd if s.c else 0xcccd,BGMAPLO=0xffd6 if s.c else 0xffd8)
        s.extstr=['sAC','sENEMY','sDAY','sMOM','sRED','sGREEN']
        s.oldwords={0x54:'wPOKEMON',0x5b:'wPC',0x5c:'wTM',0x5d:'wTRAINER',0x5e:'wROCKET',0x56:'wDOTS',0x3f:'sENEMY'}
        if c: s.oldwords[0x14]='sPLAYER'
        for b in range(s.first):                # the zeros at the end of each bank
            x=s.src[b*0x4000:b*0x4000+0x4000]; n=len(x)-len(x.rstrip(b'\0'))-4
            if n>=8:
                o=b*0x4000+0x4000-n
                for i in range(o,o+n): s.owner[i]='padding'
                s.free(o,n)
    def engine_extra(s): return ('''SweepTop:               ; the newest window alone
  ld a,2
  jr SweepWindows__go
SweepPart:              ; the same, if it is smaller than the screen
  xor a
  jr SweepWindows__go
SweepWindows:           ; the parts of the screen that lie under open windows: WRAM bank 7, from the pointer up to dfff
  ld a,1
.go:
  ld b,a
  ldh a,[$70]
  push af
  ld a,7
  ldh [$70],a
  push bc
  call .r
  pop bc
  pop af
  ldh [$70],a
  ret
.r:
  ld a,b
  push af
  bit 0,a
  ld hl,$cf65
  ld a,[hl+]
  ld e,a
  ld d,[hl]
  ld bc,$dfff
  call z,Below
  pop hl
  ld a,c
  sub e
  ld c,a
  ld a,b
  sbc d
  ret c
  ld b,a
  or c
  ret z
  ld a,h
  or a
  ld a,1
  jr z,.m
  ld a,$10
.m:
  cp b
  ret z
  ret c
  inc de
  ld a,[WEXTRA]
  add a
  jp nc,SweepList__one
  jp ScanExtra
''' if s.c else '''SweepTop:               ; the newest window alone
  ld a,2
  jr SweepWindows__go
SweepPart:              ; the same, if it is smaller than the screen
  xor a
  jr SweepWindows__go
SweepWindows:           ; the parts of the screen that lie under open windows: SRAM bank 0, from the pointer up to bfff
  ld a,1
.go:
  ld b,a
  ld hl,$bff0           ; is the memory open already?
  ld a,$ff
.t:
  and [hl]
  inc l
  jr nz,.t
  inc a
  jr nz,.open
  push bc
  call $309d
  pop bc
  call .open
  jp $30ad
.open:
  ld hl,$cedc
  ld a,[hl+]
  ld e,a
  ld d,[hl]
  ld a,b
  push af
  bit 0,a
  ld bc,$bfff
  call z,Below
  pop hl
  ld a,c
  sub e
  ld c,a
  ld a,b
  sbc d
  ret c
  ld b,a
  or c
  ret z
  ld a,h
  or a
  ld a,1
  jr z,.m
  ld a,$20
.m:
  cp b
  ret z
  ret c
  inc de
  ld a,[WEXTRA]
  add a
  jp nc,SweepList__one
  jp ScanExtra
''')+'''Below:                  ; bc = end of the newest window: the pointer before it stands at its beginning
  inc de
  ld a,[de]             ; (the tiles stand between it and 16 bytes about the window)
  sub 16
  ld c,a
  inc de
  ld a,[de]
  sbc 0
  ld b,a
  ret
ScanExtra:              ; WEXTRA = $80 + one behind the last of the tiles 00-5f in bc places from de
  ld a,[WEXTRA]
  and $7f
  ld l,a
  inc b
  inc c
  jr .d
.o:
  ld a,[de]
  inc de
  cp $60
  jr nc,.d
  cp l
  jr c,.d
  inc a
  ld l,a
.d:
  dec c
  jr nz,.o
  dec b
  jr nz,.o
  ld a,l
  or $80
  ld [WEXTRA],a
  ret
Extra:                  ; the list of the party, outside of a battle: the tiles of the map are loaded again after it
  ld a,[wBATTLE]
  or a
  scf
  ret nz
  ld hl,ROW1-253        ; column 8 of the rows 1, 3 ... 11: ":L" (a submenu covers everything from column 10 on)
  ld de,40
  ld b,6
.p:
  ld a,[hl]
  cp $6e
  jr z,.yes
  add hl,de
  dec b
  jr nz,.p
.full:
  scf
  ret
.yes:
  ld a,[WEXTRA]
  cp $60
  jr c,.has
  ld a,$80
  ld [WEXTRA],a
  ld de,ROW0-261
  ld bc,360
  call ScanExtra
  call SweepPart
  ld a,[WEXTRA]
  and $7f
  cp $60
  jr nc,.full
.has:
  ld b,a
  inc a
  ld [WEXTRA],a
  ld a,b
  or a
  ret
ArrowWait:
  ldh a,[hFL]
  and $f7
  ldh [hFL],a
  push hl
  push de
  push bc
  ld a,[wLINK]
  cp 3
  jr z,.a
  cp 4
  jr z,.a
  call ARROWON
  call SHOWTEXT
.a:
  call WAITBUTTON
  call ARROWOFF
  pop bc
  pop de
  pop hl
  ret
FindEnemy:              ; the trainer you fight: class and name
  ld a,[wLINK]
  or a
  ld hl,wCLASSNAME
  jr nz,.f
  ld a,[wCLASS]
  ld hl,wRIVAL
  cp $9
  jr z,.f
  cp $2a
  jr z,.f
  push de
  push bc
  ld hl,LOADTRAINER
  ld a,LTBANK
  rst $08
  pop bc
  pop de
  ld hl,sENEMYFULL
.f:
  jp Resolve1__found
FindDay:                ; the day of the week
  push de
  push bc
  call WEEKDAY
  ld c,a
  ld b,0
  ld hl,sDAYTAB
  add hl,bc
  ld c,[hl]
  add hl,bc
  pop bc
  pop de
  jp Resolve1__found
'''
    def engine_strings(s):
        en=lambda t: s.words(t)+s.coder.text(' ')+bytes([4,s.defs['wENMON']&255,s.defs['wENMON']>>8,0x50])
        ram=lambda k: bytes([4,s.defs[k]&255,s.defs[k]>>8])
        dy=[s.words(x)+b'\x50' for x in DAYS]; tab=bytes(7-i+sum(map(len,dy[:i])) for i in range(7))
        j=lambda l: (lambda L: b'\x03\xc3'+bytes([L.get(l,0)&255,L.get(l,0)>>8]))(s.labels)
        return dict(sA=enc.plain('a ')+b'\x50',sAN=enc.plain('an ')+b'\x50',sAC=enc.plain('A ')+b'\x50',sANCAP=enc.plain('An ')+b'\x50',sTHEENEMY=en('The enemy'),sTHEENEMY2=en('the enemy'),
          sENEMYFULL=ram('wCLASSNAME')+s.coder.text(' ')+ram('wTRNAME')+b'\x50',sENEMY=j('FindEnemy'),sDAY=j('FindDay'),sDAYTAB=tab+b''.join(dy),
          sMOM=ram('wMOM')+b'\x50',sRED=ram('wRED')+b'\x50',sGREEN=ram('wGREEN')+b'\x50',sPLAYER=ram('wPLAYER')+b'\x50',
          wPOKEMON='Pokémon',wPC='PC',wTM='Move Machine',wTRAINER='Trainer',wROCKET='Rocket Gang',wDOTS='......')
    labels={}
    def ext(s,n,arg=None):
        if n=='PLAYERKUN': return bytes([CMD['PLAYER']])
        if n=='BUF':
            i=bytes.fromhex(arg)[0]; a=s.w16(9*0x4000+2*i); return bytes([4,a&255,a>>8])
        k={'ENEMY':'sENEMY','DAY':'sDAY','MOM':'sMOM','RED':'sRED','GREEN':'sGREEN'}[n]
        return bytes([0,s.defs['xSTRINGS']+s.extstr.index(k)])
    def nametoken(s,kind,i,size=5):
        """codes 14-16 are commands of the Crystal text routine"""
        c=0x10+KIND[kind]; alt=i==0x50 or (s.c and c in(0x14,0x15,0x16)); assert not alt or i!=0xaf
        return bytes([c+8,i^255]) if alt else bytes([c,i])
    # ---- bank 0 ----
    def home(s):
        ps=s.ps; f=s.src.index(bytes.fromhex('fee42804fee52007'),ps)      # the marks above kana
        store=s.src.index(bytes.fromhex('22cd'),f); nxt=s.w16(store+5); assert s.src[store+4]==0xc3
        # free: the code for the words the game wrote out in letters, and the words
        t0=s.jz(0x5d)[1]; com=s.src.index(bytes([0xcd,ps&255,ps>>8,0x60,0x69,0xd1,0xc3]),t0); t1=s.jz(0x4e)[1]
        end=com if not s.c else s.jz(0x14)[1]
        assert s.src[end]==(0xcd if not s.c else 0xd5)
        eng=dict(s.defs,PSNEXT=nxt,ENGINEBANK=s.first)
        home=open(os.path.join(H,'home.asm')).read(); k=home.index('Fetch:'); hook,rest=home[:k],home[k:]
        code,L=asm.assemble(rest,t0,eng); room=end-t0; assert len(code)<=room,(len(code),room)
        s.put(t0,code+bytes(room-len(code)),'home'); s.free(t0+len(code),room-len(code)); eng.update(L)
        c,L=asm.assemble('cp $60\njr c,Hook\ncp $80\njr c,%d\ncp $c1\njr nc,%d\n'%(store,store)+hook,f,eng); assert len(c)<=store-f,(len(c),store-f)
        s.put(f,c+bytes(store-f-len(c)),'kana code'); eng.update(L)
        s.log.append('home code: %d of %d and %d of %d bytes'%(len(code),room,len(c),store-f))
        s.defs.update({k:eng[k] for k in('Hook','Fetch','FarCmd','SetBank')}); L=eng
        for c in(0x54,0x5b,0x5c,0x5d,0x5e,0x56,0x59,0x5a,0x3f,0x35,0x36,0x37,0x22,0x23,0x24,0x25,0x4a,0x1d,0x1e,0x1f)+((0x14,) if s.c else ()):
            i,_=s.jz(c); s.put(i,bytes([L['Hook']&255,L['Hook']>>8]),'word code')
    def names(s):
        s.load_names(); g=s.game; d=s.src; pick=lambda *a: a[('gold','silver','crystal').index(g)]
        for i in range(1,51): s.D['items']['わざマシン%02d'%i]='Move Machine %02d'%i
        for i in range(1,8): s.D['items']['ひでんマシン%02d'%i]='Secret Machine %02d'%i
        s.pack(pick(0x4163e,0x4163e,0x4163b),251,'moves')
        s.lists['items'][0]='?'                       # number 0 is the last of the list
        s.items=s.pack(pick(0x7293,0x7258,0x70fa),255,'items',s.nametoken('items',0)+b'\x50')       # "no item" reads a 256th name
        s.pack(pick(0x2d2d6,0x2d2d6,0x2d319),67 if s.c else 66,'classes')
        o=pick(0x53a09,0x53a09,0x5341a); keys=[a for a,b in NAMES['pokemon']]; s.lists['pokemon']+=['Egg']; out=b''
        for i in range(253):
            ja=T.chars(d[o+5*i:o+5*i+5]+b'\x50',0,s.C)[0]
            if ja=='?????': out+=d[o+5*i:o+5*i+5]; continue
            out+=s.nametoken('pokemon',keys.index(ja)+1 if ja!='タマゴ' else len(s.lists['pokemon'])-1)+b'\x50\x50\x50'
        s.put(o,out,'species')
        for o,n in((pick(0x50ad6,0x50ad6,0x50aa3),19),(s.lookfor('ほのお　')[0] if 0 else pick(0x40e8f,0x40e8f,0x40e8f),17)):
            for i in range(n if o else 0):
                ja,e=s.jstr(o); s.replace(o,'types','type',s.D['types'][ja.strip('　')]); o=e
        for o in s.lookfor('たんパン',0x50000,None):
            for i in range(21): ja,e=s.jstr(o); s.replace(o,'words','short class',s.shortcl[ja]); o=e
        o=pick(0x92632,0x92632,0x926d7)
        for i in range(100): o=s.replace(o,'places','place')
        s.trainers(pick(0x3995c,0x3995c,0x399ba)); s.trades()
        for o in s.lookfor('じぶんできめる',0,None):          # names to choose from, and the one the player gets without a choice
            o=s.jstr(o)[1]; s.menuat(o-8,8,'Own Name')
            for i in range(4): ja,e=s.jstr(o); t=s.token('people',s.en('people',ja)); s.put(o,t+bytes([cNOP])*(e-o-3)+b'\x50','name to choose'); s.enat[o]=s.en('people',ja); o=e   # (read by counting the 50s)
        if s.c: ja,e=s.jstr(0x625d); assert ja=='クリス'; s.replace(0x625d,'people','own name')
    def trades(s):
        """Pokémon that are traded inside the game: 16 bytes each, nickname (4) and parent (3)"""
        a=s.src.index(bytes.fromhex('42b7dec6b83766'))-2
        for k in range(7 if s.c else 6):
            for o,n in((a+16*k+3,4),(a+16*k+12,3)):
                ja=T.chars(s.src[o:o+n]+b'\x50',0,s.C)[0]; t=s.token('people',s.en('people',ja)); s.put(o,t+b'\x50'*(n-len(t)),'trade')
    def trainers(s,t):
        """parties of the trainers: name, kind, Pokémon, FF.  The game counts the FFs, so a name may become shorter."""
        L=[]; p=t; first=0x8000; d=s.src; n=0
        while (p&0x3fff|0x4000)<first: L.append(s.w16(p)); first=min(first,L[-1]); p+=2
        for k,a in enumerate(L):
            o=st=0x38000+a-0x4000; end=0x38000+L[k+1]-0x4000 if k+1<len(L) else None; out=b''
            while end is None or o<end:
                r=T.chars(d,o,s.C)
                if not r or d[r[2]]>3 or r[0] not in s.D['people']: assert end is None,(hex(o),r); break
                q=r[2]+1; z=(2,6,3,7)[d[r[2]]]
                while d[q]!=0xff: q+=z
                x=(b'\xe6' if r[0]=='?' else s.token('people',s.en('people',r[0])))+b'\x50'; assert len(x)<=r[2]-o,(hex(o),r[0])
                out+=x+d[r[2]:q+1]; o=q+1; n+=1
            assert len(out)<=o-st; s.put(st,out+b'\xff'*(o-st-len(out)),'trainers')
        s.log.append('%d trainers'%n)
    # ---- lists, windows ----
    def strat(s,o,en,why='text',room=None):
        """an English string (menu notation) in the place of the Japanese one"""
        e=s.jstr(o)[1]; s.menuat(o,room or e-o,en)
    def rowsof(s,en):
        """wrapped rows of a text box: up to three rows start in its second row"""
        L=s.wrap(A.names(en,s.loc).replace('/','÷')); assert len(L)<=3,(en,L)
        return ('/' if len(L)<3 else '~').join(L)
    def desc(s):
        """what items and moves do: two tables of pointers in bank 0B"""
        D=dict(l.rstrip('\n').split('=',1) for l in open(PM('../../translations/pokemon/desc.txt')) if l.strip() and l[0]!='#')
        n=0; seen=set()
        for t,cnt in((0x2c02d,255 if s.c else 256),(0x2c000+s.w16(s.movedesc())-0x4000,251)):
            for i in range(cnt):
                o=0x2c000+s.w16(t+2*i)-0x4000
                if o in seen: continue
                seen.add(o); ja,e=s.jstr(o)
                if ja in('?',''): continue
                assert ja in D,(hex(o),ja); s.menuat(o,e-o,s.rowsof(D[ja])); n+=1
        s.log.append('%d descriptions'%n)
    def movedesc(s):
        """the operand with the table of the move descriptions"""
        m=re.search(rb'\xe5\x21(..)\xfa..\x3d\x4f\x06\x00\x09\x09\x2a\x5f\x56\xe1\xc3',s.src[0x2c000:0x30000]); return 0x2c000+m.start(1)
    def dex(s):
        """entries of the encyclopedia: category, height, weight, text"""
        n=0; rows=sorted((int(h,16),r) for r in json.load(open(PM('dex.json'))) for h in r['where'].get(s.game,[]) if r['kind']=='cat')
        s.dexlines={}; T2={int(h,16):r for r in json.load(open(PM('dex.json'))) for h in r['where'].get(s.game,[]) if r['kind']=='dex'}
        for p,c in rows:
            ja,e=s.jstr(p); num=s.src[e:e+3]; q=e+3; t=T2[q]; end=s.src[q:].index(b'\x5f' if b'\x5f' in s.src[q:q+80] else b'\x50')+q+1
            cat=s.squeeze(c['en']+' Pokémon',80); assert s.rowwidth(cat)<=80,(cat,s.rowwidth(cat))
            new=s.ref2(s.menu(cat),cU)+b'\x50'+num
            L=s.wrap(A.names(t['en'],s.loc)); assert len(L)<=3,t
            L=[x.replace('/','÷') for x in L]
            new+=s.ref2(s.menu('/'.join(L)),cU)+b'\x50'
            assert len(new)<=end-p; s.put(p,new+bytes(end-p-len(new)),'dex'); s.free(p+len(new),end-p-len(new)); n+=1
            s.dexlines[q]=(c['en']+' Pokémon',A.names(t['en'],s.loc))
        s.log.append('%d encyclopedia entries'%n)
    def dexradio(s):
        """the radio reads the encyclopedia aloud: category, then the text, two rows at a time"""
        m=[m for m in re.finditer(rb'(?s)\xfa(..)\xfe\x64\x21(..)\x38.\xd6\x63\x21(..)\x3d.{5}\x3e\x11\xcd(..)\xe5\x11(..)',s.src[0xb8000:0xbc000])]; assert len(m)==1; m=m[0]
        sp,t1,t2,far,buf=(x[0]|x[1]<<8 for x in m.groups()); o=0xb8000+m.start(); tab=b''; n=0
        for i in range(251):
            p=0x44000+s.w16(0x40000+t1+2*i if i<99 else 0x40000+t2+2*(i-99))-0x4000; q=s.src.index(b'\x50',p)+4
            c,t=s.dexlines[q]; L=['']
            for w in t.split(' '):          # the arrow has its place at the end of every second row
                if L[-1] and s.rowwidth(L[-1]+' '+w)>144: L.append(w)
                else: L[-1]=(L[-1]+' '+w).strip()
            L=[c]+[' '.join(L[k:k+2]) for k in range(0,len(L),2)]; assert len(L)<=5,(L)
            n+=len(L); tab+=b''.join(s.ref2(s.words(x)+b'\x50',cT)[1:3] for x in L)+bytes(12-2*len(L))
        s.extrabank(); T,_=s.helper(s.XBANK,' db '+','.join(map(str,tab)))
        J=[s.src.index(x,o)-0 for x in(bytes([0x21,(buf-2)&255,buf-2>>8,0x2a,0x66,0x6f,0x23]),bytes([0x21,(buf-2)&255,buf-2>>8,0x2a,0x66,0x6f,0x3e,0x11]))]; J.append(s.src.index(bytes([0x21,(buf-2)&255,buf-2>>8,0x2a,0x66,0x6f,0x3e,0x11]),J[1]+1))
        end=s.src.index(b'\x3e\x01\xc3',J[2]); nxt=s.w16(end+3); end+=5
        L=s.code(o,"""
 xor a
 ld [BUF-2],a
Line:
 ld a,[SPECIES]
 dec a
 ld l,a
 ld h,0
 ld d,h
 ld e,l
 add hl,hl
 add hl,de
 add hl,hl               ; six entries for each
 ld a,[BUF-2]
 ld e,a
 inc a
 ld [BUF-2],a
 add hl,de
 add hl,hl
 ld de,TABLE
 add hl,de
 push hl
 ld a,XBANK
 call FARWORD
 ld a,l
 ld [BUF+2],a
 ld a,h
 ld [BUF+3],a
 pop hl
 inc hl
 inc hl
 ld a,XBANK
 call FARWORD
 ld a,h
 or l
 ld a,1
 jr z,.last
 ld a,$13
.last:
 ld hl,BUF
 ld [hl],0
 inc hl
 ld [hl],cT
 inc hl
 inc hl
 inc hl
 ld [hl],$57
 ld hl,BUF
 jp SAY
""",J[0]-o,BUF=buf,SPECIES=sp,TABLE=T,XBANK=s.XBANK,FARWORD=far,SAY=nxt,cT=cT)
        for a in J: s.code(a,' jp LINE',(end if a==J[2] else J[J.index(a)+1])-a,LINE=L['Line'])
        s.log.append('%d radio lines from the encyclopedia'%n)
    XBANK=0x7b            # helpers and tables that need more room than their own bank has
    def extrabank(s):
        if getattr(s,'extra',0): return
        s.extra=1
        if len(s.d)<0x200000: s.d+=bytes(0x200000-len(s.d))
        o=s.XBANK*0x4000; s.put(o,bytes(0x4000),'extra bank'); s.free(o,0x4000)
    def alphabet(s):
        """the order of the alphabetical mode"""
        t=s.ref[0x40b31:0x40b31+251]; o=s.src.index(t[:40]); assert sorted(s.src[o:o+251])==list(range(1,252)); p=0x5341a if s.c else 0x53a09
        D=dict(json.load(open(PM('names.json')))['pokemon_localized' if s.loc else 'pokemon']); en=lambda i: D[T.chars(s.src[p+5*i-5:p+5*i]+b'\x50',0,s.C)[0]]
        s.put(o,bytes(sorted(range(1,252),key=lambda i:en(i).lower().replace('.','').replace("'",''))),'alphabet')
    def dayword(s,at,seq,en,ends=b'\x50'):
        """short words one after the other"""
        o=at
        for ja,x in zip(seq,en):
            j,e=s.jstr(o); assert j==ja,(hex(o),j,ja); t=(s.token('words',x) if e-o>2 else None)
            s.put(o,(t+b'\x50'+bytes(e-o-3)) if t else bytes([cNOP,0x50]),'word'); o=e
    def menus(s):
        d=s.src; n=0
        # weekdays: the first letters and the word for day
        for o in s.lookfor('にち',0,None):
            q=o; L=[]
            for w in('にち','げつ','か','すい','もく','きん','ど'):
                r=T.chars(d,q,s.C)
                if not r or r[0]!=w: break
                L.append((q,r[2])); q=r[2]
            if len(L)==7: s.weekdays(o,L,(T.chars(d,q,s.C) or ' ')[0]=='ようび')
        for o in [m.start() for m in re.finditer(rb'(?s)[\xbc\xbe]\xe1\x2c\xde\xba\xb3\x7f\x52\x50',d[:0x8000])]: s.menuat(o,9,'Hero     <P>')
        o=[x for x in s.lookfor('いいえ',0,None) if x<0x4000][0]-3; assert s.src[o:o+3]==b'\xca\xb2\x50'; s.menuat(o,3,'Yes')
        rows=[r for r in json.load(open(PM('menus.json'))) if any(g in r['where'] for g in('gold','silver','crystal'))]
        for r in sorted(rows,key=lambda r:(-len(r['ja']),'bank' not in r)):       # long ones first: a string may end like a shorter one
            for h in r['where'].get(s.game,[]):
                o=int(h,16); ja,e=s.jstr(o); en=r['en']; e=s.cut(o,e)
                if any(i in s.owner for i in range(o,e)): continue
                if e-o==2:
                    if s.src[o] in s.oldwords or s.src[o]==0x36: continue     # the engine writes these; 36 is code
                    if en!='_': s.moved(o,en); n+=1; continue
                m=re.match(r'(@[A-Za-z-]+|Machine \d+) +(\d+)$',en)
                if m: en=A.names(m[1],s.loc)+('{10}{s}' if len(m[2])==3 else '{10}')+m[2]       # prizes: names and prices
                s.menuat(o,e-o,en if en!='_' else ' '); n+=1
        s.log.append('%d words of menus'%n)
    def tm(s,x,y): return (0xc4a0 if s.c else 0xc3a0)+20*y+x
    def clock(s):
        """Okido's and the mother's questions about the time: period of the day, hour, minutes, day of the week"""
        B=0x24; tm=s.tm; w=lambda v: bytes([v&255,v>>8]); d=s.src
        def f(a,n=8):
            o=B*0x4000+a-0x4000+(0x2c if s.c else 0); r=sig.pattern(s.ref,sig.off(B,a),n) if n else b''; assert re.match(b'(?s)'+r,d[o:o+40]),hex(a); return o
        ad=lambda a: a+(0x2c if s.c else 0)
        HR=s.w16(f(0x47d2)+1); MIN=s.w16(f(0x4819)+2); RAM=s.w16(f(0x4a9a)+1); f(0x4aae); f(0x4ad0); f(0x482b); per=ad(0x4ac7)
        for a,b in((0x4893,0x48ab),(0x48be,0x48d3),(0x48d3,0x4933),(0x4a6d,0x4a86)):
            o=f(a,1); e=f(b,1); s.put(o+4,bytes(e-o-4),'question'); s.free(o+4,e-o-4)
        for i,x in enumerate(('Night','Morning','Day')): s.menuat(f(0x4ac7,1)+3*i,3,x)
        s.menuat(f(0x48bb,1),3,'min')
        D=dict(HR=HR,MIN=MIN,RAM=RAM,NUM=ad(0x482b),PERIOD=ad(0x4aae),H12=ad(0x4ad0),PLACE=s.ps,PER0=per&255)
        n=lambda v,k: '%02x%02x'%(v&255,v>>8)+k; st=lambda t: s.stream(t,{'NUM1':n(RAM,'12'),'NUM2':n(MIN,'92'),'NUM3':n(MIN,'12')})
        t=f(0x4a28,0); b=b''.join(s.shortref(s.menu(x))+b'\x50' for x in DAYS); o=s.alloc(B,21); s.put(o,b,'days')
        s.put(t,b''.join(w(sig.adr(o)+3*(i%7)) for i in range(8)),'days'); o=f(0x4a38,0); e=f(0x4a60,0); assert T.chars(d,o,s.C)[0]=='にちようび' and d[e]==0; s.put(o,bytes(e-o),'days'); s.free(o,e-o)
        D['T7']=s.streams_at(B,[st(x+". That's right, isn't it?") for x in DAYS])
        def asm_(a,b,src):                       # bc, the place on the screen, has to survive
            k,_=s.helper(B,' push bc\n call Ask\n pop bc\n ret\nAsk:\n'+src,**D); o=f(a,1); e=f(b,1); s.put(o,b'\x08\xc3'+w(k),'question')
        OH='Oh, no! It seems I overslept.'
        D['T4']=s.streams_at(B,[st('{NUM1}:{NUM2} '+x+'!/'+y) for x,y in(('at night',"No wonder it's so dark!"),('in the morning',OH),('in the daytime',OH),('in the daytime','This is bad! I really overslept!'))])
        asm_(0x48d3,0x4933,"""
 ld a,[HR]
 ld c,a
 push bc
 call H12
 ld [RAM],a
 pop bc
 ld a,c
 ld hl,T4
 ld de,6
 cp 4
 ret c
 cp 18
 ret nc
 add hl,de
 cp 10
 ret c
 add hl,de
 cp 11
 ret c
 add hl,de
 ret
""")
        num=lambda a,fmt: bytes([5,a&255,a>>8,fmt]); db=lambda b: ' db '+','.join('$%02x'%x for x in b+b'\x50'); W=s.words; hh,mm=(0xff94,0xff96) if s.c else (0xff96,0xff98)
        D['OC'],_=s.helper(B,db(s.ref2(num(RAM,0x12)+s.menu(" o'clock  "),cU)))
        s.defs.update(CLOCKRAM=RAM,hHOUR=hh,hMIN=mm,
          tTIME=s.shortref(b'\0\7'+W(' ',False,False)+num(RAM,0x12)+W(':')+num(mm,0x92)+b'\x50')[1],
          tAM=s.shortref(num(RAM,0x12)+W(':')+num(mm,0x92)+W(' ',False,False)+W('AM')+b'\x50')[1],tPM=s.shortref(num(RAM,0x12)+W(':')+num(mm,0x92)+W(' ',False,False)+W('PM')+b'\x50')[1])
        pk,_=s.helper(B,"""
 push hl
 ld b,6
 ld a,$7f
.c:
 ld [hl+],a
 dec b
 jr nz,.c
 pop hl
 ld a,[HR]
 ld c,a
 push hl
 push bc
 call PERIOD
 call PLACE
 pop bc
 pop hl
 ld de,20
 add hl,de
 call H12
 ld [RAM],a
 ld de,OC
 jp PLACE
""",**D)
        s.put(f(0x47d2),b'\xc3'+w(pk)+bytes(5),'hour')
        for a in(0x4701,0x47c5): o=f(a,3); assert d[o]==0x21 and s.w16(o+1)==tm(13,9); s.put(o+1,w(tm(13,8)),'place')
        D['T3']=s.streams_at(B,[st('What! {NUM1} o\'clock %s, you say?'%x) for x in('at night','in the morning','in the daytime')])
        asm_(0x4893,0x48ab,"""
 ld a,[HR]
 ld c,a
 call H12
 ld [RAM],a
 call PERIOD
 ld a,e
 sub a,PER0
 add a
 ld e,a
 ld d,0
 ld hl,T3
 add hl,de
 ret
""")
        D['T1']=s.streams_at(B,[st('My goodness! 1 minute?'),st('My goodness! {NUM3} minutes?')])
        asm_(0x48be,0x48d3,"""
 ld hl,T1
 ld a,[MIN]
 dec a
 ret z
 ld de,6
 add hl,de
 ret
""")
        D['DAY']=s.w16(f(0x4a14)+2)
        asm_(0x4a6d,0x4a86,"""
 ld a,[DAY]
 ld c,a
 add a
 add c
 add a
 ld c,a
 ld b,0
 ld hl,T7
 add hl,bc
 ret
""")
    def moved(s,o,en):
        """a string of one letter: the code that draws it gets another one"""
        bank=o&~0x3fff; a=o&0x3fff|(0x4000 if bank else 0); q=[bank+m.start() for m in re.finditer(re.escape(bytes([0x11,a&255,a>>8])),s.src[bank:bank+0x4000])]; assert len(q)==1,(hex(o),en,q)
        t=s.shortref(s.menu(en))+b'\x50'; z=s.alloc(o>>14,3); s.put(z,t,'word'); a=z&0x3fff|(0x4000 if bank else 0); s.put(q[0]+1,bytes([a&255,a>>8]),'word')
    def at(s):
        """strings that are looked up inside a range only (translations/pokemon/at.txt)"""
        import extract_menus as X
        cur=None; opt={}; R=[]
        for l in open(PM('../../translations/pokemon/at.txt')):
            l=l.rstrip('\n')
            if not l or l[0]=='#': continue
            if l[0]=='[':
                g,r,*o=l[1:-1].split(); lo,hi=(int(x,16) for x in r.split('-')); cur=(lo,hi) if s.game in g.split(',') else None; opt=dict(x.split('=') for x in o); continue
            if cur: ja,en=l.split('=',1); R.append((ja,en,cur,opt))
        en_=X.encoder(s.game); n=0
        for ja,en,(lo,hi),o in sorted(R,key=lambda r:-len(r[0])):
            rx=re.compile(b'(?s)'+b'\x51'.join(X.regex(p,en_).pattern[7:-2] if p else b'' for p in ja.split('|'))+(b'\x57' if o.get('end')=='57' else b'\x50')); k=0
            en0=en
            for m in rx.finditer(s.src,lo,hi):
                en=en0
                a,e=m.start(),m.end()
                if any(i in s.owner for i in range(a,e)): continue
                k+=1
                if 'wrap' in o:
                    w,h=map(int,o['wrap'].split('x')); L=s.wrap(en,8*w) if '_' not in en else [en]; assert len(L)<=h,(en,L); en='/'.join(L)
                t=b''.join((b'' if i==0 else b'\x51')+(s.ref2(s.menu(p),cU) if p else b'') for i,p in enumerate(en.split('|')))+s.src[e-1:e]
                if len(t)>e-a: t=b'\x51'.join(s.shortref(s.menu(p)) if p else b'' for p in en.split('|'))+s.src[e-1:e]
                if len(t)>e-a: s.log.append('at: no room at %x for %s'%(a,en)); continue
                s.put(a,t[:-1]+bytes([cNOP])*(e-a-len(t))+t[-1:],'string'); s.enat[a]=en
            n+=k
            if not k: s.log.append('at: NOT FOUND %s'%ja)
        s.log.append('%d strings by range'%n)
    def headers(s):
        """menu windows: flags, top, left, bottom, right, address of (flags, number, strings)"""
        d=s.src; out=[]
        for m in re.finditer(rb'(?s)(?=[\x40\x00\x50\x10][\x00-\x10][\x00-\x10][\x02-\x11][\x03-\x13])',d):
            o=m.start(); y0,x0,y1,x1=d[o+1:o+5]
            if not(y0+2<=y1 and x0+3<=x1): continue
            p=s.w16(o+5); b=o&~0x3fff
            if not(0x4000<=p<0x8000 if b else p<0x4000): continue
            q=b+(p&0x3fff if b else p); n=d[q+1]; q+=2; L=[]
            if not 1<=n<=12: continue
            for i in range(n):
                r=T.chars(d,q,s.C)
                if not r or r[1]!=0x50 or not 2<=r[2]-q<=20: L=[]; break
                L.append((q,r[0])); q=r[2]
            if L and any('ぁ'<=c<='ヶ' for _,x in L for c in x): out.append((o,y0,x0,y1,x1,L))
        return out
    def lzput(s,o,b,why):
        """compressed graphics, in the place of the original"""
        import lz
        _,e=lz.unpack(s.src,o); c=lz.pack(b); assert len(c)<=e-o,(why,len(c),e-o); s.put(o,c+s.src[o+len(c):e],why)
    def graphics(s):
        """words in graphics; places are those of Gold, found by their contents in the other games"""
        import lz,lettering as L
        def at(b,a,n):
            r=s.ref[b*0x4000+a-0x4000:][:n]; i=s.src.find(r); assert i>=0 and s.src.find(r,i+1)<0,(hex(b),hex(a)); return i
        def lzat(b,a): _,e=lz.unpack(s.ref,b*0x4000+a-0x4000); return at(b,a,e-(b*0x4000+a-0x4000))
        # rucksack: names of the pockets (white on black, 4 x 2 tiles) and the line at the top
        o=at(4,0x4f8b,0x500)
        for i,t in enumerate(('Items','Key','Machines','Balls')):
            p=o+0x40+0x80*i; c=L.Canvas.tiles(s.src[p:p+0x80],4); c.box(0,2,32,12,3); c.text(0,4,t,0,room=32,center=True); s.put(p,c.data(),'pocket')
        p=o+0x280; c=L.Canvas.tiles(s.src[p:p+0x280],20); c.box(16,0,64,16,3); c.box(96,0,64,16,3)
        c.text(17,4,'Choose a pocket',0,room=63); c.text(97,4,'Choose an item',0,room=63); s.put(p,c.data(),'rucksack')
        # trainer card: the labels and the names of the Gym Leaders (number, name 3 tiles, face 6 tiles)
        p=at(9,0x5720,0x50); c=L.Canvas.tiles(s.src[p:p+0x50],5); c.box(0,1,40,7,0); c.text(1,1,'Status',3); s.put(p,c.data(),'card')
        q=s.src.index(bytes.fromhex('00005c5c525652525252525 65c5c0000'.replace(' ',''))); s.put(q,b''.join(bytes(v for a in b for v in(a,a)) for b in [dict(s.signtab())[bytes.fromhex(x)] for x in('00005c5252525c00','000090d7f5b59700')]),'card')
        p+=0x60
        for q in(p,p+0x560):
            assert s.src[q:q+0x560]==s.src[p:p+0x560]
            for i,t in enumerate(('Hayato','Tsukushi','Akane','Matsuba','Shijima','Mikan','Yanagi','Ibuki')):
                a=q+0xa0*i; c=L.Canvas(4,1); c.text(int(i==2),0,str(i+1),2)
                if t=='Tsukushi': c.text(4,0,'T',3); c.text(7,0,t[1:],3,room=25)
                else: c.text(min(5+(i==2),32-L.width(t)),0,t,3,room=28)
                s.put(a,c.data(),'leader')
            a=q+0x500; c=L.Canvas.tiles(s.src[a:a+0x60],6); c.box(0,1,48,7,0); c.text(1,1,'Leaɡue Badɡe',3,room=47); s.put(a,c.data(),'card')
        # status screen: page
        p=at(0x3e,0x4ac2-16,0x40); c=L.Canvas.tiles(s.src[p:p+0x40],4); c.box(6,0,20,8,0); c.text(5,0,'Page',3,room=22,center=True); s.put(p,c.data(),'page')
        # encyclopedia: labels at the edge
        o=lzat(0x10,0x5245); b=lz.unpack(s.src,o)[0]; c=L.Canvas.tiles(b,16)
        for k,n,t in((0x13,4,'Options'),(0x1a,4,'Search'),(0x20,4,'Print'),(0x24,3,'Habitat'),(0x27,4,'Cry')):
            x,y=k%16*8,k//16*8; c.box(x,y,8*n,8,3); c.text(x,y,t,0,room=8*n,center=True)
        s.lzput(o,s.signin(c.data()[:len(b)]),'encyclopedia')
        # Pokégear and map
        for a,L2 in((lzat(0x24,0x5475),((0x28,6,'Tuning'),)),(lzat(0x3e,0x4c92),((0x28,4,'Joto'),(0x2c,4,'Kanto')))):
            b=lz.unpack(s.src,a)[0]; c=L.Canvas.tiles(b,16)
            for k,n,t in L2: x,y=k%16*8,k//16*8; c.box(x,y,8*n,8,0); c.text(x,y,t,3,room=8*n,center=True)
            s.lzput(a,c.data()[:len(b)],'label')
        # letter puzzle
        o=lzat(0x38,0x600a); b=lz.unpack(s.src,o)[0]; c=L.Canvas.tiles(b,16); c.box(0x0c*8,0,24,8,3); c.text(0x0c*8+1,0,'Button',0,room=23); c.box(0,8,24,8,3); c.text(1,8,'Quit',0,room=23)
        s.lzput(o,c.data()[:len(b)],'puzzle')
        # other copies of the letters: white on black, and on grey
        new=enc.font(s.fontsrc()); old=s.fontsrc()
        o={'crystal':0xe453a,'gold':0xe4f10,'silver':0xe4d96}[s.game]; assert s.src[o+8*0x63:][:8]==bytes(x^255 for x in old[8*0x63:][:8])
        s.put(o,b''.join(s.src[o+8*i:o+8*i+8] if new[8*i:8*i+8]==old[8*i:8*i+8] else bytes(x^255 for x in new[8*i:8*i+8]) for i in range(128)),'font')
        if s.c: o=0x106613; s.put(o,b''.join(s.src[o+16*i:o+16*i+16] if new[8*i:8*i+8]==old[8*i:8*i+8] else bytes(v for x in new[8*i:8*i+8] for v in(255,x)) for i in range(128)),'font')
        if s.c: s.mobilegraphics()
        s.title()
    def title(s):
        """the lettering of the title screen, and other large lettering"""
        import lz,lettering as L
        def big(c,t,x,w,y,fill,rings): g=L.caps(t); n=len(rings); assert len(g[0])+2*n<=w,(t,len(g[0])); put(c,g,x+(w-len(g[0]))//2,y+n,fill,rings)
        def pic(n): return [[c not in'.' for c in l.rstrip('\n')] for l in open(L.G+n+'.txt')]
        def letters():
            g=pic('title_yellow'); H,W=len(g),len(g[0]); body=[[False]*W for _ in g]; seen=set()
            for y in range(H):            # the letters without their outline: the pieces that do not touch the background
                for x in range(W):
                    if not g[y][x] or(x,y) in seen: continue
                    todo=[(x,y)]; part=set(todo)
                    while todo:
                        X,Y=todo.pop()
                        for i,j in((1,0),(-1,0),(0,1),(0,-1)):
                            q=(X+i,Y+j)
                            if q not in part and 0<=q[0]<W and 0<=q[1]<H and g[q[1]][q[0]]: part.add(q); todo.append(q)
                    seen|=part
                    if min(p[0] for p in part)>3 and len(part)>20 and len(part)<250:
                        for X,Y in part: body[Y][X]=True
            return body
        def put(c,g,x0,y0,fill,rings):
            """letters g with rings of colours around them (from the outside in)"""
            h,w=len(g),len(g[0]); n=len(rings); S={(x,y) for y in range(h) for x in range(w) if g[y][x]}
            for k,v in enumerate(rings):
                r=n-k
                for x,y in S:
                    for i in range(-r,r+1):
                        for j in range(-r,r+1):
                            if abs(i)+abs(j)<2*r or r==1:
                                X,Y=x0+x+i,y0+y+j; assert 0<=X<c.w and 0<=Y<c.h,(X,Y); c.p[Y][X]=v
            for x,y in S: c.p[y0+y][x0+x]=fill(x0+x,y0+y)
        # certificate: eleven more tiles
        a=s.src.index(b'\x11\0\x90\xcd',0x38*0x4000)-3; assert s.src[a]==0x21 and a<0x38*0x4000+0x40
        o=0x38*0x4000+s.src[a+1]+256*s.src[a+2]-0x4000; b,e=lz.unpack(s.src,o); assert len(b)==0x680
        ids=[0x12,0x13,0x14,0x15,0x16,0x23,0x24,0x25,0x26,*range(0x68,0x73)]; c=L.Canvas(10,2,L.Canvas.tiles(b[0x180:0x190],1).p[0][0]); big(c,'CERTIFICATE',0,80,2,lambda x,y:0,())
        b=bytearray(b+bytes(0xb0)); t=c.data()
        for i,k in enumerate(ids): b[16*k:16*k+16]=t[16*i:16*i+16]
        s.lzput(o,bytes(b),'certificate')
        m=0x38*0x4000+s.src[a+10]+256*s.src[a+11]-0x4000; assert s.src[a+9]==0x21 and s.src[m+45:m+55]==bytes.fromhex('18121815161314151618')
        s.put(m+45,bytes(ids[:10]),'certificate'); s.put(m+65,bytes(ids[10:]),'certificate')
        # Mystery Gift: the question mark behind the words
        if not s.c:
            o=s.src.index(s.ref[0x3f*0x4000+0x12f1:][:0x1e0]); c=L.Canvas(15,2,3)
            for y,(p,q) in enumerate(((32,36),(32,36),(32,36),(32,37),(33,37),(33,37),(33,37),(33,37),(33,37),(32,37),(32,36),(32,36),(31,36),(29,36),(22,35),(20,35))): c.box(32+p,y,q-p+1,1,1)
            for y,p,q in((0,10,12),(1,10,12),(2,10,11),(3,9,10),(4,8,9)): c.box(32+p,y,q-p+1,1,1)
            big(c,'MYSTERY GIFT',0,120,1,lambda x,y:0,(3,)); s.put(o,c.data(),'Mystery Gift')
        else:
            o=0x41*0x4000+0x1400; c=L.Canvas(16,2,2); c.box(45,0,5,16,1); c.box(50,0,1,16,3); c.box(33,0,4,1,3)
            big(c,'MYSTERY GIFT',0,128,0,lambda x,y:1 if y<8 else 0,(0,3)); s.put(o,c.data(),'Mystery Gift')
            o=0x41*0x4000+0x13b0; c=L.Canvas.tiles(s.src[o:o+0x20],2); c.box(0,7,10,1,2); s.put(o,c.data(),'Mystery Gift')     # the edge of a letter
            o=0x41*0x4000+0x1c42; c=L.Canvas(12,1,2); s.put(o,c.data(),'swapping cards')
            o=0x41*0x4000+0x1ad2; order=[*range(11),None,*range(11,23)]; c=L.Canvas(12,2,2)
            big(c,'SWAP CARDS',0,88,0,lambda x,y:1 if y<8 else 0,(0,3)); t=c.data(); s.put(o,t[:0xb0]+t[0xc0:],'swapping cards')
        if not s.c:
            o=0x6469 if s.game=='gold' else s.src.index(bytes.fromhex('2110441100903e39')); assert s.src[o]==0x21 and s.src[o+3:o+8]==bytes.fromhex('1100903e39')
            o=0x39*0x4000+s.src[o+1]+256*s.src[o+2]-0x4000; b=lz.unpack(s.src,o)[0]
            t=0x62 if s.game=='gold' else 0x72; M=[[0xe,t,t+1]+[0xe]*15]+[[*range(16*k,16*k+16),*((0x40,0xe),(0x50,0x51),(0x60,0x61),(0x70,0x71))[k]] for k in range(4)]
            if s.game=='silver': M[1][14]=0x74; M[1][17]=0x75
            order=sum(M,[]); c=L.Canvas.tiles(b,18,order); c.box(0,7,144,33,2); c.box(16,0,16,8,2)
            body=letters()
            put(c,body,-1,7,lambda x,y:1,(3,0))
            put(c,pic('title_'+s.game),113,17,lambda x,y:0 if 21<=y<=23 else 1,(3,))
            new=c.data(); out=bytearray(b)
            for i,k in enumerate(order):
                t=new[16*i:16*i+16]
                if k==0xe: assert t==b[0xe0:0xf0],i
                out[16*k:16*k+16]=t
            s.lzput(o,bytes(out),'title')
        else:
            # the screen on a Game Boy without colour
            o=0x13*0x4000+0x2a63; b=lz.unpack(s.src,o)[0]; order=[*range(8,0x40)]; c=L.Canvas.tiles(b,14,order); tm=[r[100:111] for r in c.p[25:30]]; c.box(0,0,112,32,0)
            put(c,letters(),0,0,lambda x,y:1 if y<8 or 15<y<24 else 2 if (x+y)%2 or 11<y<16 or y>27 else 1,(3,))
            for y,r in enumerate(tm): c.p[8+y][99:110]=r
            b=b[:0x80]+c.data()+b[0x400:]; s.lzput(o,b,'title')
            o=0x43*0x4000+0x332b; b=lz.unpack(s.src,o)[0]; c=L.Canvas.tiles(b,16)
            mark=[r[119:127] for r in c.p[35:43]]
            c.box(0,8,128,40,0); c.box(24,48,80,16,0)
            for row,y0 in((1,9),(25,29)):
                g=pic('title1')[row:row+21]; g=[r for i,r in enumerate(g) if i not in(3,10,17)]; H,W=len(g),len(g[0])
                put(c,g,0,y0,lambda x,y:3,(3,))
                for y in range(H):
                    for x in range(W):
                        if not g[y][x]: continue
                        f=lambda i,j: 0<=y+j<H and 0<=x+i<W and g[y+j][x+i]
                        Y=y0+y; v=3 if Y<37 or Y<40 and (x+Y)%2 else 2
                        if not f(1,0) or not f(0,1): v=1
                        elif not f(-1,0) or not f(0,-1): v=2
                        c.p[Y][x]=v
            for j,r in enumerate(mark):
                for i,v in enumerate(r): c.p[19+j][120+i]=v
            put(c,pic('title_crystal'),29,50,lambda x,y:2 if y<53 else 1,(3,))
            z=lz.pack(c.data()[:len(b)]); q=0x43*0x4000+0x394b; e=lz.unpack(s.src,q)[1]; two=s.src[q:e]        # the picture behind it moves to the free end of the bank
            n=s.alloc(0x43,len(two)); assert o+len(z)<=q+len(two)
            s.put(o,z.ljust(e-o,b'\0'),'title'); s.put(n,two,'title')
            i=s.src.index(b'\x21\x4b\x79\x11\0\x80',0x43*0x4000); assert i<0x44*0x4000; s.put(i+1,bytes([n&255,n>>8&0x3f|0x40]),'title')
    def mobilegraphics(s):
        """Crystal: words in the pictures of the mobile screens (tiles without compression)"""
        import lettering as L
        def words(b,a,cols,order,todo,why,shadow=None):
            """todo: (x, y, w, h of the old words, their background, English, colour)"""
            o=b*0x4000+a-0x4000; n=max(order)+1; c=L.Canvas.tiles(s.src[o:o+16*n],cols,order); src=bytearray(s.src[o:o+16*n])
            for x,y,w,h,bg,t,v,gap in todo:
                c.box(x,y,w,h,bg)
                if shadow is not None: c.text(x+1,y+1,t,shadow,room=w,gap=gap,center=True,clip=True)
                if t: c.text(x,y,t,v,room=w,gap=gap,center=True)
            new=c.data()
            for i,k in enumerate(order): src[16*k:16*k+16]=new[16*i:16*i+16]
            for k in sorted(set(order)): s.put(o+16*k,bytes(src[16*k:16*k+16]),why)
        R=range
        words(0x5e,0x60ff,8,[*R(0x15,0x1d),*R(0x1f,0x26),0x51],[(4,4,58,8,1,'Card Folder',0,2)],'card folder')
        words(0x5e,0x74d9,11,[0,*R(2,10),1],[(16,0,48,8,2,'Card List',0,2)],'card list')
        words(0x5e,0x604f,12,[*R(12)],[(0,0,32,8,0,'Name/',3,2),(32,0,24,8,0,'Phone',3,1),(56,0,32,8,0,'Number',3,1),(88,0,8,8,0,'',3,1)],'business card',1)
        words(0x5e,0x6fa5,10,[*R(0x30,0x3a)],[(1,0,78,8,0,'Enter phone number',3,1)],'phone number')
        for k,t in(((0x1f,0x20,0x2a,0x2b),'Quit'),((0x1d,0x1e,0x28,0x29),'Del')): words(0x5e,0x6fa5,2,k,[(1,1,14,14,3,'',0,1),(1,5,14,8,3,t,0,1)],'phone number')
        words(0x5f,0x4083,7,[*R(0x0b,0x12),*R(0x19,0x20)],[(0,0,56,16,0,'',3,1),(0,4,56,8,0,'Pokémon to give',3,1)],'Trade Corner')
        words(0x5f,0x4083,7,[*R(0x32,0x39)],[(0,0,56,8,0,'Pokémon_wanted',3,1)],'Trade Corner')
        for k in(0x29,0x2a): o=0x5f*0x4000+0x83; s.put(o+16*k,s.src[o+0x80:o+0x90],'Trade Corner')
        words(0x5b,0x4ca3,16,[*R(16)],[(0,0,128,8,0,'Checking the Mobile Adapter.',3,1)],'mobile adapter',1)
        words(0x5c,0x5798,15,[*R(9,0x18)],[(0,0,120,8,0,'Press Select and A to quit',1,1)],'mobile adapter')
    def bits(s):
        """texts of a name and one letter, parts of a sentence that code puts together"""
        R=lambda x: bytes([1])[:0]+bytes([4])+x          # the text at an address
        for pat,after,end in((rb'\x01(..)\x00\xca\x50\x08',b'',b'\x50\0\x50'),(rb'\x01(..)\x00\xe7\x57',s.words('!'),b'\x57'),(rb'\x01(..)\x00\x7f\x50\x08',b'',b'\x50\0\x50')):
            i=[m for m in re.finditer(b'(?s)'+pat,s.src[0x3c000:0x40000])]; assert len(i)==1,(pat,len(i)); m=i[0]
            s.put(0x3c000+m.start(),b'\0'+s.shortref(R(m[1])+after+b'\x50',cW)+end,'name in a battle text')
        o=0xb8000; i=[m for m in re.finditer(rb'(?s)\x00\x4f\x50\x01(..)\x00\xc6\x57',s.src[o:o+0x4000])]; assert len(i)==1
        s.put(o+i[0].start(),(b'\0'+s.ref2(R(i[0][1])+s.words('...')+b'\x50',cT)+b'\x57').ljust(9,b'\0'),'radio: place')
        i=[m for m in re.finditer(rb'(?s)\x00\x4f\x50\x01(..)\x50\xcd',s.src[o:o+0x4000])]; assert len(i)==1
        s.put(o+i[0].start(),(b'\0'+s.ref2(R(i[0][1])+b'\x50',cT)+b'\x57').ljust(7,b'\0'),'radio: Pokémon')
    def spelled(s):
        """names that code writes letter by letter"""
        n=0
        for ja,t in(('8f9d09',s.nametoken('pokemon',len(s.lists['pokemon'])-1)),('97ac8be3',s.token('people','Nessie')),('9d9580',s.token('people','Maniac')),('a28c8086',s.token('people','Yasuaki'))):
            b=bytes.fromhex(ja); f=lambda x: b''.join(bytes([0x3e,v,0x22]) for v in x)
            for m in re.finditer(re.escape(f(b))+rb'(?=\x36\x50|\x3e\x50\x77)',s.src): s.put(m.start(),f(t.ljust(len(b),b'\x50')),'name in code'); n+=1
        s.log.append('%d names in code'%n)
    def pieces(s):
        """short strings with tiles of their own among the letters, names that code puts into buffers"""
        d=s.src; n=0
        def every(pat,new,why,k=None):
            nonlocal n
            L=[m.start() for m in re.finditer(b'(?s)'+pat,d)]; assert L and(k is None or len(L)==k),(why,[hex(x) for x in L])
            for o in L: s.put(o,new,why); n+=1
        every(re.escape(bytes.fromhex('b5d4f34e7374f250')),s.shortref(s.menu('Parent÷'))+bytes([cNOP])+bytes.fromhex('4e7374f250'),'trade box')
        a,b=b'\xef',b'\xf5'            # the two buttons are tiles in the place of the signs for male and female
        every(re.escape(bytes.fromhex('ef1c8fabed42d8ab934e')),(b'\xef'+s.shortref(s.menu('▶Print'))+bytes([cNOP])*6+b'\x4e'),'blackboard keys',1)
        every(re.escape(bytes.fromhex('f51c8fabedd4d2d94ecb30d87fedcfb44ed0277f')),b'\xf5'+s.shortref(s.menu('▶Quit'))+bytes([cNOP])*5+b'\x4e'+s.shortref(s.menu('Left ▶Prev'))+bytes([cNOP])*5+b'\x4e'+s.shortref(s.menu('Right▶Next'))+b'\x50','blackboard keys',1)
        every(rb'\x7a\xb7\xd8\xb6\xb4\xed\x50',b'\x7a'+s.shortref(s.menu('Switch▶'))+bytes([cNOP])*3+b'\x50','colour test')
        every(re.escape(bytes.fromhex('b5dcd8cfbdb6e64ecab2f2f2f27a4eb2b2b4f2f27b50')),s.shortref(s.menu('The end?'))+bytes([cNOP])*5+b'\x4e'+s.shortref(s.menu('Yes...'))+bytes([cNOP])*3+b'\x7a\x4e'+s.shortref(s.menu('No....'))+bytes([cNOP])*3+b'\x7b\x50','colour test')
        for pat,t in(('b5c6b2bbde50',s.token('people','Young Man')),('8ba619e350',s.token('people','Silver')),('8f9d0950',s.nametoken('pokemon',len(s.lists['pokemon'])-1))):
            for m in re.finditer(re.escape(bytes.fromhex(pat)),d):       # copied to the name of the player, the rival, a Pokémon: ld hl or de, the copy
                x=m.start(); b=x&~0x3fff; a=bytes([x&255,x>>8&0x3f|0x40]); q=[k for k in range(b,b+0x3ffd) if d[k] in(0x21,0x11) and d[k+1:k+3]==a]
                if any(re.match(rb'(?s)\x21..(\x28.|\x11..\x01\x06\x00)|\x11..\xcd(\x75\x2f|..)\xc9',d[k:k+9]) and not re.match(rb'(?s)\x11..\xcd(\x46\x0f|\x57\x10)',d[k:k+9]) for k in q) and x not in s.owner:
                    k=len(m[0]); s.put(x,t+b'\x50'*(k-len(t)),'name for a buffer'); s.enat[x]='(name)'; n+=1; s.log.append('name at %x'%x)
        # names that end up in the save file: codes that stay the same when texts are added
        for pat,L in (('e6e6e650a7ac135007d8e3ab50b5b6b1bbde50',((4,'???'),(4,'Red'),(5,'Green'),(6,'Mother'))),('cbb7e0b850a382 0b50'.replace(' ',''),((5,'Courier'),(4,'Yuji')))):
            k=bytes.fromhex(pat); assert d.count(k)==1,pat; x=d.index(k)
            for l,en in L: u=s.token('people',en); s.put(x,u+b'\x50'*(l-len(u)),'name for a buffer'); s.enat[x]='(name)'; x+=l
        s.log.append('%d pieces'%n)
    def windows(s):
        """yes and no; the windows keep the size of the original, so every row has to fit"""
        left=[]; wide=[]
        for o,y0,x0,y1,x1,L in s.headers():
            if (y0,x0,y1,x1)==(0,0,9,14) and L[0][1].startswith('しゅじんこう'): continue
            for a,ja in L:
                if ja in('はい','いいえ') and a not in s.enat and a not in s.owner: s.menuat(a,s.jstr(a)[1]-a,'Yes' if ja=='はい' else 'No')
                if a not in s.enat: left.append((hex(a),ja,s.owner.get(a))); continue
                w=max(map(s.rowwidth,s.plainrows(s.enat[a])))
                if w>8*max(x1-x0-2,len(ja)): wide.append((hex(o),s.enat[a],w,8*(x1-x0-2)))
        s.log.append('no English for %s'%left); s.log.append('too wide for their windows: %s'%wide)
    def weekdays(s,o,L,suffix):
        """the seven days: a list with the word for day behind it (drawn by code), or strings that are copied into a text"""
        d=s.src; en=DAYS; bank=o&~0x3fff; adr=lambda x: x&0x3fff|(0x4000 if bank else 0); w=lambda v: bytes([v&255,v>>8])
        if suffix:
            t=b''.join(s.shortref(s.menu(x))+b'\x50' for x in en); assert len(t)==21; end=L[-1][1]; e=s.jstr(end)[1]
            s.put(o,t+b'\x50'+bytes(e-o-22),'days')
            q=[bank+m.start() for m in re.finditer(re.escape(b'\x11'+w(adr(end))),d[bank:bank+0x4000])]; assert len(q)==1; s.put(q[0]+1,w(adr(o+21)),'days')
            q=[bank+m.start() for m in re.finditer(re.escape(b''.join(w(adr(a)) for a,_ in L)),d[bank:bank+0x4000])]
            for x in q: s.put(x,b''.join(w(adr(o+3*i)) for i in range(7)),'days')
            s.log.append('days of the week at %x: %s'%(o,'list of pointers' if q else 'strings in a row'))
        else:
            room=L[-1][1]-o; t=b''; at=[]
            for i,x in enumerate(en):
                k=s.token('words',x)+b'\x50'
                if len(t)+3<=room: at.append(o+len(t)); t+=k
                else: z=s.alloc(o>>14,3); s.put(z,k,'day'); at.append(z)
            s.put(o,t+bytes(room-len(t)),'days')
            for (a,_),z in zip(L,at):
                q=[bank+m.start() for m in re.finditer(re.escape(b'\x44'+w(adr(a))+b'\0\x90'),d[bank:bank+0x4000])]; assert len(q)==1,(hex(a),q); s.put(q[0]+1,w(adr(z)),'days')
    def species(s,i,D):
        return D[T.chars(s.src[(0x5341a if s.c else 0x53a09)+5*i-5:][:5]+b'\x50',0,s.C)[0]]
    def easychat(s):
        if not s.c: return
        D=dict(l.rstrip('\n').split('=',1) for l in open(PM('../../translations/pokemon/easychat.txt')) if l.strip() and l[0]!='#' or l[:2] in('==',))
        o=0x11d805; k=0; W=[]
        while s.src[o+6]<8 and s.src[o+7]==0 and k<747:
            ja=''.join(s.C.get(x) or T.D[x] for x in s.src[o:o+5] if x!=0x50); en=s.squeeze(D[ja],40); assert s.rowwidth(en)<=40,en      # five columns
            W.append((o,en)); o+=8; k+=1
        # alphabetical order: 26 letters and one group for the rest; each word holds twice its place in the order
        group=lambda w: ord(w[0].upper())-65 if w[0].isalpha() else 26
        order=sorted(W,key=lambda w:(group(w[1]),w[1].lower().replace('`',''),w[0])); count=[0]*45
        for i,(o,en) in enumerate(order):
            count[group(en)]+=1; s.put(o,s.ref2(s.menu(en),cU)+b'\x50\x50'+bytes([2*i&255,2*i>>8]),'greeting word')
        # each letter stands in a cell of the original grid; the cursor goes from letter to letter
        ROWS=[[*range(5),*range(20,25)],[*range(5,10),*range(25,30)],[*range(10,15),30,44]]; CELL=[c for r in ROWS for c in r]; at=s.CELLS=[CELL.index(c) if c in CELL else None for c in range(45)]
        t=b''; start=[sum(count[:i]) for i in range(46)]
        for g in at: t+=bytes([2*start[g]&255,2*start[g]>>8,count[g],0]) if g is not None else bytes(4)
        J=0x47*0x4000+0xe70; assert s.src[J:J+4]==b'\xff\x01\x05\xff'; L=[list(s.src[J+4*i:J+4*i+4]) for i in range(48)]; no=0xff       # up, right, down, left
        for y,r in enumerate(ROWS):
            for x,c in enumerate(r):
                up=no if y==0 else ROWS[y-1][x] if c!=44 else 29; down=ROWS[y+1][min(x,5)] if y<2 else 45 if x<5 else 46 if x==5 else 47
                L[c]=[up,r[x+1] if x+1<len(r) else no,down,r[x-1] if x else no]
        for b,c in((45,10),(46,30),(47,44)): L[b][0]=c
        s.put(J,bytes(v for x in L for v in x),'cursor of the letters')
        s.put(0x11ef79,t,'greeting words by letter')
        assert [s.src[0x11ef5d+2*i] for i in range(2)]==[18,36]
        s.put(0x11ef5d,bytes(x for i in range(14) for x in(s.src[0x11ef5d+2*i],(s.src[0x11ef5d+2*i]-1)//7)),'pages of the greeting words')
        k2=lambda r,c0: ''.join('{%d}%s'%(c0+i,x) if c0+i else x for i,x in enumerate(r))
        s.put(0x11cf30,(s.ref2(s.menu(k2('ABCDE',0)+k2('FGHIJ',6)+'/'+k2('KLMNO',0)+k2('PQRST',6)+'/'+k2('UVWXY',0)+k2('Z',6)+'{12}Other'),cU)+b'\x50').ljust(60,b'\x50'),'letters of the greeting words')
        # the Pokémon under each letter
        N=json.load(open(PM('names.json')))['pokemon_localized' if s.loc else 'pokemon']; N=dict(N); L=[[] for _ in range(27)]
        for i in sorted(range(1,252),key=lambda i:s.species(i,N).lower()): L[group(s.species(i,N))].append(i)
        a=0x550f; ptr=[]; out=b''
        for i in range(45):
            g=s.CELLS[i]
            if g is not None and L[g]: ptr.append(a+len(out)); out+=bytes(L[g])+b'\xff'
            else: ptr.append(None)
        ptr=[x if x else a+len(out)-1 for x in ptr]
        assert len(out)<=0x5635-0x550f; s.put(0x11d4b5,b''.join(bytes([x&255,x>>8]) for x in ptr)+out,'Pokémon by letter')
        assert k==747
    KEYS=['ABCDE FGHIJ KLM !','NOPQR STUVW XYZ ?',"01234 56789 é.,-'",'♂♀():  ;/&+% *"×¥ ']
    def keyboards(s):
        d=s.src; U=['ABCDE FGHIJ KLM !','NOPQR STUVW XYZ ?',"01234 56789 é.,-'",'()/:; &+%*" ♂♀×¥ ']; V=['ABCDE FGHIJ KLMNO.','PQRST UVWXY Z?!-,\'','01234 56789 é():;/','♂♀×¥" &+%*         ']
        low=lambda K: [k.lower() if i<2 else k for i,k in enumerate(K)]
        for first,K,w in((bytes.fromhex('b1b2b3b4b57fc5c6'),U,17),(bytes.fromhex('b1b2b3b4b57fb6b7'),V,18)):
            r=[m.start() for m in re.finditer(re.escape(first),d) if m.start()!=0x11cf30]; assert r,first      # (that one: the letters of the greeting words)
            for o in r:
                for q,k,t in((o,low(K),'ABC'),(o+5*w,K,'abc')):
                    rows=k[:4]
                    for i,x in enumerate(rows): x=x[:w].ljust(w); s.put(q+i*w,enc.plain(x),'keyboard')
                    s.put(q+4*w,s.shortref(s.menu('{1}'+t+'{6}Fix{12}Done')).ljust(w,b'\x50'),'keyboard')
            s.log.append('keyboards at '+' '.join(hex(x) for x in r))
    def tutorial(s):
        """the lesson in catching plays itself from a list of (buttons, reads of the pad). The original reads the pad
        thousands of times while it writes a text, the new engine only now and then, so the two presses of A that end
        a text would come half a minute late: take the difference (measured in the emulator) out of the pauses before them"""
        d=s.src; o=d.index(b'\xb5\xc6\xb2\xbb\xde\x50\x00\xff')+6; T=[]
        while d[o+2*len(T)]!=0xff: T.append(list(d[o+2*len(T):][:2]))
        A=[i for i,x in enumerate(T) if x[0]==1]
        for a,cut in((A[0],1513 if s.c else 1585),(A[-1],2599 if s.c else 2724)):
            i=a-1
            while cut: assert T[i][0]==0; c=min(cut,T[i][1]); T[i][1]-=c; cut-=c; i-=1
        s.put(o,bytes(sum(T,[])),'tutorial'); s.log.append('the lesson in catching keeps its pace')
    def credits(s):
        """the staff roll: headings stand in column 3 (Pokémon ... staff: 2), names in column 7, as in the original"""
        d=s.src; m=re.search(rb'(?s)\x21(..)\x19\x19\x2a\x56\x5f\xf1\xfe(.)\x28.\xfe(.)\x38.\x21(..)\x18.\x21..\x18.\x21(..)',d); n=m[2][0]; bank=m.start()&~0x3fff
        t=bank+(s.w16(m.start(1))&0x3fff)
        for i in range(n):
            o=bank+(s.w16(t+2*i)&0x3fff); ja,e=s.jstr(o); en=s.D['staff'][ja]
            for x in re.split('[~/]',en): assert s.rowwidth(x)<=(104 if i<m[3][0] else 136),(ja,en,i)
            s.menuat(o,e-o,en)
        s.log.append('%d names in the staff roll'%n)
    def numorig(s):
        """the start of the routine that prints numbers"""
        if not s.c: return super().numorig()
        assert s.src[0x3164:0x3170]==bytes.fromhex('f09df53e03d7cde044f1d7c9'); return ' ldh a,[$9d]\n push af\n ld a,3\n rst $10\n call $44e0\n pop af\n rst $10\n ret\n'
    def fontload(s):
        """the letters 80-e2 of the font are not loaded any more: their tiles belong to the text engine"""
        a=s.fonto&0x3fff|0x4000; w=lambda v: bytes([v&255,v>>8]); b=s.fonto>>14; n=0
        for m in re.finditer(re.escape(b'\x11'+w(a)+b'\x21\0\x88\x01')+rb'([\x80\x0c\x20])'+bytes([b]),s.src):
            o=m.start(); k=m[1][0]
            if k==0x20: s.code(o,' ld de,%d\n ld hl,$8e30\n ld bc,%d\n jp $dc6\n'%(a+0x63*8,b<<8|0x1d),0x2d)
            else: s.put(o+1,w(a+0x63*8)+b'\x21\x30\x8e\x01'+bytes([0x1d]),'font loading')
            n+=1
        s.log.append('font loading at %d places'%n)
    def patches(s):
        s.home(); s.numbers(); s.names(); s.movetext(); s.bits(); s.clock(); s.easychat(); s.desc(); s.dex(); s.dexradio(); s.keyboards(); s.credits(); s.tutorial(); s.pieces(); s.spelled(); s.at(); s.menus(); s.windows(); s.graphics(); s.alphabet()
        import layout
        for x,h in(('A','001e366666fec6c6'),('B','00f8ccccf8ccccf8')):          # signs of the stamp printer
            h=bytes.fromhex(h); o=s.src.index(h); assert s.src.count(h)==1
            s.put(o,bytes(sum(int(v)<<6-i for i,v in enumerate(r)) for r in enc.NARROW[x]),'sign')
        # figures of seven rows for the machine and the card game, where one tile each stands right below or above a picture
        D7=[]
        for c in '0123456789':
            g=[list(r) for r in enc.NARROW[c]]; z=next(y for y in(4,5,3,2,1) if g[y]==g[y+1] or g[y]==g[y-1]); del g[z]; w=len(g[0])
            D7.append(bytes(sum(int(v)<<7-(8-w)//2-x for x,v in enumerate(r)) for r in g))
        for n,f in(('SLOTDIG',lambda b:b'\0'+b),('CARDDIG',lambda b:b+b'\0')):
            b=b''.join(bytes(v for a in f(x) for v in(a,a)) for x in D7); o=s.alloc(s.XBANK,len(b)); s.put(o,b,'figures'); s.defs[n]=sig.adr(o)
        s.defs.update({'t'+k:s.shortref(s.menu(v))[1] for k,v in dict(DYING='Dying',NUMB='Numb',FROZEN='Frozen',BURN='Burn',POISON='Poison',SLEEP='Sleep',QUIT='Quit',SECRET='S',SEEN='Seen',CAUGHT='Caught',HEIGHT='Height',WEIGHT='Weight',WON='won',LOST='lost',DRAW='draw',COLON=':',OF30='÷30',BANG='{j}!').items()})
        L=layout.Layout(s,os.path.join(H,'gen2_layout.txt')); L.run(); L.finish(); s.log+=L.warn
        b=enc.font(s.fontsrc()); s.fontload(); s.signs(); s.put(s.fonto,b,'font')
    def fontsrc(s):
        s.fonto=FONT[s.game]; return s.src[s.fonto:s.fonto+1024]
FONT={'gold':0xf82f2,'silver':0xf82f2,'crystal':0xf8200}
