"""Gold, Silver, Crystal: addresses, tables, menus.  Addresses are those of Gold (Rev 1); the same
code is looked up in the other versions."""
import os,re,json,textwrap
import build,sig,enc,textlib as T,asm,gen1,apply as A
from build import *
DAYS=('Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday')
class Gen2(gen1.Gen1):
    first=0x40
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
          SCRHI=0xc4 if c else 0xc3,ROW0=0xc5a5 if c else 0xc4a5,ROW1=0xc5b9 if c else 0xc4b9,ROW2=0xc5cd if c else 0xc4cd,ROW3=0xc5e1 if c else 0xc4e1,wLINK=0xc2dc if c else 0xd03c,
          hBANK=0xff9d if c else 0xff9f,hTB=0xffee,hFL=0xff99,hTL=0xfff2 if c else 0xff9b,hLSL=0xffeb,hLSH=0xffed,
          hTURN=0xffe4 if c else 0xffe6,wMYMON=0xc61c if c else 0xcafc,wENMON=0xc616 if c else 0xcaf6)
        assert s.src[s.defs['CLEARAREA']:][:2]==b'\x3e\x7f'
        if c: s.defs['PRINTNUM']=s.src.index(bytes.fromhex('c5afe0b3e0b4e0b5'))
        else: assert s.src[0x31f9:0x31fd]==bytes.fromhex('c5afe0b5')
        for k,x in(('wPLAYER',0x52),('wRIVAL',0x53),('wMOM',0x49),('wRED',0x38),('wGREEN',0x39)):
            p=jz(x)[1]; assert s.src[p:p+2]==b'\xd5\x11'; s.defs[k]=s.w16(p+2)
        s.defs.update(xSTRINGS=3)
        s.extstr=['sAC','sENEMY','sDAY','sMOM','sRED','sGREEN']
        s.oldwords={0x54:'wPOKEMON',0x5b:'wPC',0x5c:'wTM',0x5d:'wTRAINER',0x5e:'wROCKET',0x56:'wDOTS',0x3f:'sENEMY'}
        if c: s.oldwords[0x14]='sPLAYER'
    def engine_extra(s): return '''ArrowWait:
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
        return bytes([0,3+s.extstr.index(k)])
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
        c,L=asm.assemble('cp $60\njr nc,%d\n'%store+hook,f,eng); assert len(c)<=store-f,(len(c),store-f)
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
        s.items=s.pack(pick(0x7293,0x7258,0x70fa),255,'items')
        s.pack(pick(0x2d36b,0x2d36b,0x2d3ae),46 if s.c else 45,'classes')
        o=pick(0x53a09,0x53a09,0x5341a); keys=[a for a,b in NAMES['pokemon']]; s.lists['pokemon']+=['Egg']; out=b''
        for i in range(253):
            ja=T.chars(d[o+5*i:o+5*i+5]+b'\x50',0,s.C)[0]
            if ja=='?????': out+=d[o+5*i:o+5*i+5]; continue
            out+=s.nametoken('pokemon',keys.index(ja)+1 if ja!='タマゴ' else len(s.lists['pokemon'])-1)+b'\x50\x50\x50'
        s.put(o,out,'species')
        for o,n in((pick(0x50ad6,0x50ad6,0x50aa3),19),(s.lookfor('ほのお　')[0] if 0 else pick(0x40e8f,0x40e8f,0),17)):
            for i in range(n if o else 0):
                ja,e=s.jstr(o); s.replace(o,'types','type',s.D['types'][ja.strip('　')]); o=e
        for o in s.lookfor('たんパン',0x50000,None):
            for i in range(21): ja,e=s.jstr(o); s.replace(o,'words','short class',s.shortcl[ja]); o=e
        o=pick(0x92632,0x92632,0x926d7)
        for i in range(100): o=s.replace(o,'places','place')
        s.trainers(pick(0x3995c,0x3995c,0x399ba))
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
        """wrapped rows of a text box: one or two rows keep the places of the original, three or four use every row from the one above"""
        L=textwrap.wrap(A.names(en,s.loc).replace('/','÷'),18); assert len(L)<=4 and max(map(len,L))<=18,(en,L)
        return '~'+'/'.join(L) if len(L)<3 else '~'.join(L)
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
        T2={int(h,16):r for r in json.load(open(PM('dex.json'))) for h in r['where'].get(s.game,[]) if r['kind']=='dex'}
        for p,c in rows:
            ja,e=s.jstr(p); num=s.src[e:e+3]; q=e+3; t=T2[q]; end=s.src[q:].index(b'\x5f' if b'\x5f' in s.src[q:q+80] else b'\x50')+q+1
            new=s.ref2(s.menu(c['en']),cU)+b'\x50'+num
            L=A.wrap(A.names(t['en'],s.loc)); assert len(L)<=7 and max(map(len,L))<=18,t
            new+=s.ref2(s.menu('~'.join(x.replace('/','÷') for x in L)),cU)+b'\x50'
            assert len(new)<=end-p; s.put(p,new+bytes(end-p-len(new)),'dex'); s.free(p+len(new),end-p-len(new)); n+=1
        s.log.append('%d encyclopedia entries'%n)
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
        rows=[r for r in json.load(open(PM('menus.json'))) if any(g in r['where'] for g in('gold','silver','crystal'))]
        for r in sorted(rows,key=lambda r:(-len(r['ja']),'bank' not in r)):       # long ones first: a string may end like a shorter one
            for h in r['where'].get(s.game,[]):
                o=int(h,16); ja,e=s.jstr(o); en=r['en']
                if any(i in s.owner for i in range(o,e)): continue
                if e-o==2:
                    if s.src[o] in s.oldwords or s.src[o]==0x36: continue     # the engine writes these; 36 is code
                    if en!='_': s.moved(o,en); n+=1; continue
                m=re.match(r'(@[A-Za-z-]+|Machine \d+) +(\d+)$',en)
                if m: en=A.names(m[1],s.loc).ljust(11,'_')+m[2].rjust(4,'_')       # prizes: names and prices
                s.menuat(o,e-o,en if en!='_' else ' '); n+=1
        s.log.append('%d words of menus'%n)
    def moved(s,o,en):
        """a string of one letter: the code that draws it gets another one"""
        bank=o&~0x3fff; a=o&0x3fff|(0x4000 if bank else 0); q=[bank+m.start() for m in re.finditer(re.escape(bytes([0x11,a&255,a>>8])),s.src[bank:bank+0x4000])]; assert len(q)==1,(hex(o),en,q)
        t=s.shortref(s.menu(en))+b'\x50'; z=s.alloc(o>>14,3); s.put(z,t,'word'); a=z&0x3fff|(0x4000 if bank else 0); s.put(q[0]+1,bytes([a&255,a>>8]),'word')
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
    def easychat(s):
        if not s.c: return
        D=dict(l.rstrip('\n').split('=',1) for l in open(PM('../../translations/pokemon/easychat.txt')) if l.strip() and l[0]!='#' or l[:2] in('==',))
        o=0x11d805; k=0
        while s.src[o+6]<8 and s.src[o+7]==0 and k<747:
            ja=''.join(s.C.get(x) or T.D[x] for x in s.src[o:o+5] if x!=0x50); en=D[ja]; assert len(en)<=13,en
            s.put(o,s.ref2(s.menu(en),cU)+b'\x50\x50','greeting word'); o+=8; k+=1
        assert k==747
    KEYS=['ABCDE FGHIJ KLM !','NOPQR STUVW XYZ ?',"01234 56789 é.,-'",'♂♀():  ;/&+% *"×¥ ']
    def keyboards(s):
        d=s.src; U=['ABCDE FGHIJ KLM !','NOPQR STUVW XYZ ?',"01234 56789 é.,-'",'()/:; &+%*" ♂♀×¥ ']; V=['ABCDE FGHIJ KLMNO.','PQRST UVWXY Z?!-,\'','01234 56789 é():;/','♂♀×¥" &+%*         ']
        low=lambda K: [k.lower() if i<2 else k for i,k in enumerate(K)]
        for first,K,w in((bytes.fromhex('b1b2b3b4b57fc5c6'),U,17),(bytes.fromhex('b1b2b3b4b57fb6b7'),V,18)):
            r=[m.start() for m in re.finditer(re.escape(first),d)]; assert r,first
            for o in r:
                for q,k,t in((o,low(K),'ABC'),(o+5*w,K,'abc')):
                    rows=k[:4]+[t.ljust(6)+'Fix'.ljust(6)+'Done']
                    for i,x in enumerate(rows): x=x[:w].ljust(w); s.put(q+i*w,enc.plain(x),'keyboard')
            s.log.append('keyboards at '+' '.join(hex(x) for x in r))
    def credits(s):
        """the staff roll: the game draws names in column 7 and headings in column 3; here every line starts in column 0 and is centred"""
        d=s.src; m=re.search(rb'(?s)\x21(..)\x19\x19\x2a\x56\x5f\xf1\xfe(.)\x28.\xfe.\x38.\x21(..)\x18.\x21..\x18.\x21(..)',d); n=m[2][0]; bank=m.start()&~0x3fff
        for i in(3,4): assert m[i][0] in(0x1b,0x1f); s.put(m.start(i),b'\x18','column of the staff roll')
        t=bank+(s.w16(m.start(1))&0x3fff)
        for i in range(n):
            o=bank+(s.w16(t+2*i)&0x3fff); ja,e=s.jstr(o); en=s.D['staff'][ja]; L=re.split('([~/])',en)
            if 'Staff' in en and len(L)>1: w=(20-max(map(len,L)))//2; L=[x if x in '/~' else '_'*w+x for x in L]
            else: L=[x if x in '/~' else '_'*((20-len(x))//2)+x for x in L]
            assert max(map(len,L))<=20,L; s.menuat(o,e-o,''.join(L))
        s.log.append('%d names in the staff roll'%n)
    def patches(s):
        s.home(); s.names(); s.easychat(); s.desc(); s.dex(); s.keyboards(); s.credits(); s.menus()
        b=enc.font(s.fontsrc()); s.put(s.fonto,b,'font')
    def fontsrc(s):
        s.fonto=FONT[s.game]; return s.src[s.fonto:s.fonto+1024]
FONT={'gold':0xf82f2,'silver':0xf82f2,'crystal':0xf8200}
