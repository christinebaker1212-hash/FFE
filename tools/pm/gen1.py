"""Red, Green, Blue, Yellow: addresses, tables, menus.  Addresses are those of Red (Rev 1); the same
code is looked up in the other versions."""
import os,re,json
import build,sig,enc,textlib as T,asm
from build import *
class Gen1(build.Build):
    first=0x20; W=0xdf00
    def setup(s):
        g=s.game; f=s.find
        s.cart=0x13                                   # MBC3 with battery: the ROM is larger than MBC1 allows here
        if g=='yellow': s.first=0x40
        ps=s.ps=f(0,0x405,40)
        a=s.adr
        s.defs=dict(PLACESTRING=ps,TEXTCMD=a(0,0x5f1,18),LETTERDELAY=a(0,0x390b,20),DELAYFRAMES=a(0,0x376f,7),SHOWTEXT=a(0,0x5eb,6),
          CLEARAREA=a(0,0x374,12),SCROLL1=a(0,0x5c9,20),PRINTNUM=a(0,0x3c7d,20),PRINTBCD=a(0,0x2fb2,14),
          SCRHI=0xc3,ROW0=0xc4a5,ROW1=0xc4b9,ROW2=0xc4cd,ROW3=0xc4e1,LASTROW=17,ARROW=0xc4f2,hBANK=0xffb8,hMAPLO=0xffbc,hMAPHI=0xffbd,hTB=0xffe2,hFL=0xfff5 if g!='yellow' else 0xfff6,hTL=0xfff6 if g!='yellow' else 0xfffd,hLSL=0xfff7,hLSH=0xfffb)
        # the wait-for-button call in the prompt code, the names and turn flag in the name codes
        o=s.src.index(bytes.fromhex('3eeeeaf2c4cd'),ps); s.defs['WAITBUTTON']=s.w16(o+9)
        assert s.src[o+8]==0xcd
        def jz(code):
            i=s.src.index(bytes([0xfe,code,0xca]),ps); return i+3,s.w16(i+3)
        s.jz=jz
        p=jz(0x52)[1]; s.defs['wPLAYER']=s.w16(p+2); p=jz(0x53)[1]; s.defs['wRIVAL']=s.w16(p+2)
        p=jz(0x59)[1]; assert s.src[p]==0xf0; s.defs['hTURN']=0xff00|s.src[p+1]
        q=jz(0x5a)[1]; assert s.src[q+6]==0x11 or s.src[q+5]==0x11
        i=s.src.index(b'\x11',q); s.defs['wMYMON']=s.w16(i+1); i=s.src.index(b'\x11',i+3); i=s.src.index(b'\x11',i+3); s.defs['wENMON']=s.w16(i+1)
        s.defs.update(xSTRINGS=8)
        s.extstr=['sAC']
        s.oldwords={0x54:'wPOKEMON',0x5b:'wPC',0x5c:'wTM',0x5d:'wTRAINER',0x5e:'wROCKET',0x56:'wDOTS'}
    def engine_extra(s): return '''SweepWindows:           ; the two copies of the screen that are kept while a window is open
  ld hl,.list
  jp SweepList
.list:
  db $08,$c5,$68,$01
  db $7c,$cd,$68,$01
  db 0,0
SweepTop:
SweepPart:
  ld de,$c508
  ld bc,360
  jp SweepList__one
Extra:
  scf
  ret
ArrowWait:
  ldh a,[hFL]
  and $f7
  ldh [hFL],a
  push hl
  push de
  push bc
  ld a,$ee
  ld [ARROW],a
  call SHOWTEXT
  call WAITBUTTON
  ld a,$7f
  ld [ARROW],a
  pop bc
  pop de
  pop hl
  ret
'''
    def engine_strings(s):
        en=lambda t: s.words(t)+s.coder.text(' ')+bytes([4,s.defs['wENMON']&255,s.defs['wENMON']>>8,0x50])
        w=lambda t: s.words(t)+b'\x50'
        return dict(sA=enc.plain('a ')+b'\x50',sAN=enc.plain('an ')+b'\x50',sAC=enc.plain('A ')+b'\x50',sANCAP=enc.plain('An ')+b'\x50',sTHEENEMY=en('The enemy'),sTHEENEMY2=en('the enemy'),
          wPOKEMON=w('Pokémon'),wPC='PC',wTM=w('Move Machine'),wTRAINER=w('Trainer'),wROCKET=w('Rocket Gang'),wDOTS='......')
    # ---- names: the lists of the ROM hold tokens ----
    def load_names(s):
        s.D={k:dict(map(tuple,v)) for k,v in NAMES.items()}; sec=None; s.shortcl={}
        F=[open(os.path.join(R,'translations/pokemon/gen%d_names.txt'%i)).readlines() for i in range(1,s.gen+1)]
        for l in sum(F,[]):
            l=l.rstrip('\n')
            if not l or l[0]=='#': continue
            if l[0]=='[': sec=l[1:-1]; continue
            a,b=l.split('=',1); (s.shortcl if sec=='short classes' else s.D.setdefault(sec,{}))[a]=b
        s.D['people'].update({'オーキド':'Okido','マチス':'Matis','ウツギ':'Utsugi'})
        s.lists={k:[''] for k in KIND}
        N=NAMES; sp=[b for a,b in N['pokemon_localized' if s.loc else 'pokemon']]; mv=[b for a,b in N['moves_localized' if s.loc else 'moves']]
        s.lists['pokemon']=['']+sp; s.lists['moves']=['']+mv
        if s.loc:
            for k in('pokemon','moves'): s.D[k]=dict(map(tuple,N[k+'_localized']))
        s.C=T.codes(s.game)
    def token(s,kind,en):
        L=s.lists[kind]
        if en not in L[1:]:
            if kind=='people' and len(L)>=250: return s.token('words',en)
            if len(L)==0xaf and s.gen==2: L.append('')                      # no code for this one (see nametoken)
            L.append(en); assert len(L)<=256,kind
        return s.nametoken(kind,L.index(en,1))
    def name_lists(s): return [s.lists[k] for k in KIND]
    def en(s,kind,ja):
        k=ja.replace('　','') if ja not in s.D[kind] else ja
        if k in s.D[kind]: return s.D[kind][k]
        if kind=='places':
            m=re.match(r'^(\d+)ばん(どうろ|すいどう)$',k)
            if m: return ('Route ' if m[2]=='どうろ' else 'Sea Route ')+m[1]
        raise KeyError((kind,ja))
    def jstr(s,o):
        r=T.chars(s.src,o,s.C); return r[0],r[2]
    def plate(s,t):
        """the name of a place on the map's plate: two rows of eleven columns, one name in the lower row or two halves"""
        t=A.names(t,s.loc)
        if len(t)<=10: return '~_'+t
        w=t.split(' '); r=[(max(len(' '.join(w[:i])),len(' '.join(w[i:]))),i) for i in range(1,len(w))]; n,i=min(r); assert n<=11,t
        return '~'.join(('_' if n<11 else '')+' '.join(x) for x in(w[:i],w[i:]))
    def replace(s,o,kind,why,en=None):
        """one string -> token in its place; returns the end of the old one"""
        ja,e=s.jstr(o); t=s.token(kind,en or s.en(kind,ja))+b'\x50'; assert len(t)<=e-o,(hex(o),ja)
        s.put(o,t+bytes(e-o-len(t)),why); return e
    def pack(s,o,n,kind,tail=b''):
        """n strings one after the other, which the game counts"""
        st=o; out=b''; L=[]
        for i in range(n):
            ja,o=s.jstr(o); L.append(ja)
            if kind=='items': s.lists[kind].append(s.en(kind,ja)); out+=s.nametoken(kind,i+1)+b'\x50'
            else: out+=s.token(kind,s.en(kind,ja))+b'\x50'
        out+=tail; assert len(out)<=o-st; s.put(st,out+bytes(o-st-len(out)),'list of '+kind); return L
    def lookfor(s,ja,after=0,which=0):
        import extract_menus as X
        rx=X.regex(ja,X.encoder(s.game)); r=[m.start() for m in rx.finditer(s.src,after)]; return r[which] if which is not None else r
    def names(s):
        s.load_names(); g=s.game; d=s.src; w16=s.w16
        s.moves=s.pack(0x10000,165,'moves')
        s.items=s.pack(s.lookfor('マスターボール'),0,'items') if 0 else s.pack({'red':0x433f,'green':0x433f,'blue':0x4733,'yellow':0x45c4}[g],115,'items')
        s.lists['items']+=['']*(0xc4-len(s.lists['items']))+['Secret Machine %02d'%i for i in range(1,6)]+['Move Machine %02d'%i for i in range(1,51)]
        s.pack({'red':0x39d1c,'green':0x39d1c,'blue':0x39db5,'yellow':0x39d34}[g],47,'classes')
        o={'red':0x39068,'green':0x39068,'blue':0x39446,'yellow':0x39462}[g]; out=b''; keys=[a for a,b in NAMES['pokemon']]
        for i in range(190):
            ja=T.chars(d[o+5*i:o+5*i+5]+b'\x50',0,s.C)[0]; out+=(s.nametoken('pokemon',keys.index(ja)+1)+b'\x50\x50\x50')
        s.put(o,out,'species')
        # types: a table of 27 pointers in front of the names
        o={'red':0x27e4a,'green':0x27e4a,'blue':0x27de7,'yellow':0x27d9c}[g]
        for i in range(16):
            ja,e=s.jstr(o); s.replace(o,'types','type',s.D['types'][ja.strip('　')]); o=e
        # short names of the trainer classes
        o=s.lookfor('たんパン'); L=sorted({w16(o-94+2*i) for i in range(47)}); 
        for a in L:
            if a>=0x8000: continue
            p=9*0x4000+a-0x4000; ja,_=s.jstr(p); s.replace(p,'words','short class',s.shortcl[ja])
        # places on the map
        o=s.find(0x1c,0x588d,28); t1,t2=w16(o+20),w16(o+8); base=0x70000-0x4000; seen=set()
        for a in [w16(base+t1+3*i+1) for i in range(0x25)]: seen.add(a)
        p=base+t2
        while d[p]!=0xff: seen.add(w16(p+2)); p+=4
        for a in sorted(seen):
            ja,e=s.jstr(base+a); s.menuat(base+a,e-base-a,s.plate(s.en('places',ja)),short=True)
        # cities and leaders of the gyms
        for c,l in(('タマムシ','エリカ'),('ニビ','タケシ'),('ハナダ','カスミ'),('クチバ','マチス'),('ヤマブキ','ナツメ'),('トキワ','サカキ'),('セキチク','キョウ'),('グレン','カツラ')):
            import extract_menus as X
            I=X.encoder(g); rx=re.compile(X.regex(c,I).pattern[:-1]+b'('+X.regex(l,I).pattern[7:-1]+b'))'); r=[m.start() for m in rx.finditer(d)]; assert len(r)==1,(c,r)
            e=s.replace(r[0],'places','gym'); s.replace(e,'people','leader')
        # names the player can choose
        for k in(0,1):
            o=s.lookfor('じぶんできめる',0,None)[k]; st=o; out=b''; ja,o=s.jstr(o); menu=['Own Name']; out=b'\x50'
            for i in range(3):
                ja,o=s.jstr(o); en=s.en('people',ja); menu.append(en); out+=s.token('people',en)+b'\x50'
            s.put(st,out+bytes([0x50])*(o-st-len(out)),'chosen names')
            I=[i for i in range(st-0x60,st) if d[i:i+8]==bytes.fromhex('2c3cde33b7d2d94e')]; m=I[k]; e=s.jstr(m)[1]
            s.menuat(m,e-m,'/'.join(menu))
        for ja in('やまぐち','いしはら','おじいさん','ゲーフリ','クリチャ'):
            for o in s.lookfor(ja,0,None):
                if g!='red' or 1: s.replace(o,'people','other name')
        # Pokémon that are traded in houses
        if g=='blue': o,st,n=0x72033,7,4
        elif g=='yellow': o,st,n=0x71b77,8,5
        else: o,st,n=0x72043,8,5
        for i in range(10):
            p=o+st*i+3; ja=T.chars(d[p:p+n]+b'\x50',0,s.C)[0]; t=s.token('people',s.en('people',ja)); s.put(p,(t+b'\x50'*n)[:n],'nickname')
        for o in range(0x72000 if g!='yellow' else 0x71b00,0x72400):
            if d[o:o+2]==b'\x5d\x50' : s.log.append('trainer name at %x'%o)
    def menuat(s,o,room,en,short=False):
        f=s.rows(s.jstr(o)[0]) if '<P>' not in en else None
        if f:
            en=f[1] or en; s.check(en,f[0])
        s.enat[o]=en.replace('`','')
        if room==2: assert en==' '; s.put(o,bytes([cNOP,0x50]),'menu'); return
        blob=s.stream_blob(en.replace('<P>','<PLAYER>'),{},box=False) if '<P>' in en else s.menu(en); t=(s.ref2(blob,cU) if room>=4 and not short else s.shortref(blob))+b'\x50'; assert len(t)<=room,(hex(o),en)
        if s.gen==2 and not(o>>14==0x10 and room>=12): t=t[:-1]+bytes([cNOP])*(room-len(t))+b'\x50'      # lists are read by counting the 50s
        s.put(o,t+bytes(room-len(t)),'menu'); s.free(o+len(t),room-len(t))
    def cut(s,o,e):
        """where a string really has to end: at a later part of it that the code uses as a string of its own"""
        if not hasattr(s,'places'): s.places=sorted(int(h,16) for r in json.load(open(PM('menus.json'))) for h in r['where'].get(s.game,[]))
        for i in s.places:
            if o+4<=i<e-1:
                b=i>>14; a=i%0x4000+(0x4000 if b else 0); q=bytes([a&255,a>>8]); bank=s.src[b*0x4000:b*0x4000+0x4000]
                if any(bank.find(bytes([k])+q)>=0 for k in(1,0x11,0x21)): return i
        return e
    def menus(s):
        # yes/no and the other small choices
        t=s.yesno(); tr={'はい/いいえ':'Yes/No','きた/にし':'North/West','みなみ/ひがし':'South/East','きた/ひがし':'North/East','こうかん/やめる':'Trade/Quit','あずける/やめる':'Leave/Quit','いいえ/はい':'No/Yes'}
        s.yn=t; done=set()
        for i in range(8):
            q=t+5*i; a=s.w16(q+3); ja,e=s.jstr(a); 
            if a not in done: done.add(a); s.menuat(a,e-a,tr[ja])
        # the plate of a Pokémon that is traded
        old=bytes.fromhex('7a7a74f24e4eb5d4f34e7374f250'); o=s.src.index(old)          # (Blue has remains of a second one)
        s.put(o,old[:6]+s.shortref(s.menu('Parent÷'))+b'\x4e'+old[10:],'trade plate',old)
        # words that no pointer of their bank leads to, or that a loop counts
        F={'つづきから/さいしょから':'Continue/New Game','トレードセンター/コロシアム/コロシアム2/やめる':'Trade Center/Colosseum/Colosseum 2/Quit','…　300まい':'- 300 Coins','…　100まい':'- 100 Coins','…　　　8まい':'-   8 Coins','…　　15まい':'-  15 Coins','しんきとうろく':'New Entry'}
        for ja,en in F.items():
            for o in s.lookfor(ja,0,None):
                if not(en=='Continue/New Game' and s.src[o-1]!=0x50) and T.chars(s.src,o,s.C)[0]==ja: s.menuat(o,s.jstr(o)[1]-o,en)
        if s.game=='yellow': [s.replace(o,'people','other name') for o in s.lookfor('オーキド',0x3d000,None) if o<0x3d200]
        for r in sorted(json.load(open(PM('menus.json'))),key=lambda r:(-len(r['ja']),'bank' not in r)):       # long ones first: a string may end like a shorter one
            for h in r['where'].get(s.game,[]):
                o=int(h,16); ja,e=s.jstr(o); en=r['en']; e=s.cut(o,e)
                if any(i in s.owner for i in range(o,e)): continue
                s.menuat(o,e-o,en if en!='_' else ' ')
    def credits(s):
        """the staff roll: a table of names, and where each one starts"""
        d=s.src; o=[x for x in s.lookfor('ディレクター',0,None)][0]; base=o&~0x3fff; blue=s.game in('blue','yellow')
        a=(o&0x3fff|0x4000)-blue; t=[i for i in range(base,o) if s.w16(i)==a][-1]
        while 0x4000<=s.w16(t-2)<0x8000: t-=2
        L=[]; p=t; first=0x8000
        while (p&0x3fff|0x4000)<first: L.append(s.w16(p)); first=min(first,L[-1]); p+=2
        if not blue: i=d.index(b'\xe1\x09\xcd',base+0x100); q=d.rindex(b'\x21',0,i-6); tab=base+(s.w16(q+1)&0x3fff); assert d[tab:tab+3]==b'\xff\xfd\xfd'
        for k,a in enumerate(L):
            o=base+(a&0x3fff)+blue; ja,e=s.jstr(o); en=s.D['staff'][ja]; x=(20-max(map(len,en.split('~'))))//2-9; assert x<0,en
            s.put(o-1 if blue else tab+k,bytes([x&255]),'credits'); s.menuat(o,e-o,en)
        s.log.append('%d names in the staff roll'%len(L))
    def abilities(s):
        """abilities and badges that are copied into the texts"""
        W={'たいリょく':'strength','こうげきリょく':'attack','ぼうぎょリょく':'defense','すばやさ':'speed','とくしゅのうリょく':'Special power','めいちゅうリつ':'accuracy','かいひリつ':'evasion'}; n=0
        for o in s.lookfor('こうげきリょく',0,None):      # the game counts the 50s: no filler between the words
            for q in range(o-8,o):
                r=T.chars(s.src,q,s.C)
                if r and r[0]=='たいリょく': o=q; break
            L=[]; e=o
            while True:
                r=T.chars(s.src,e,s.C)
                if not r or r[0] not in W: break
                L.append(W[r[0]]); e=s.jstr(e)[1]
            t=b''.join(s.token('words',x)+b'\x50' for x in L); assert len(t)<=e-o; s.put(o,t+bytes(e-o-len(t)),'abilities'); n+=len(L)
        B={'グリーン':'Green','クリムゾン':'Crimson','ゴールド':'Gold','ピンク':'Pink','レインボー':'Rainbow','オレンジ':'Orange','ブルー':'Blue'}
        o=[x for x in s.lookfor('グリーン',0,None) if s.jstr(s.jstr(x)[1])[0]=='クリムゾン']; assert len(o)==1; o=o[0]
        for i in range(7): o=s.replace(o,'words','badge',B[s.jstr(o)[0]])
        s.log.append('%d words for abilities'%n)
    def art(s,name):
        """a picture of translations/pokemon/gfx (. white, 1 2 greys, 3 or # black) as rows of tiles"""
        v={'.':0,'1':1,'2':2,'3':3,'#':3}; g=[[v[c] for c in l.rstrip('\n')] for l in open(os.path.join(R,'translations/pokemon/gfx',name+'.txt'))]
        W=len(g[0]); assert W%8==0 and len(g)%8==0 and all(len(r)==W for r in g),name
        return [[b''.join(bytes([sum((g[y+j][x+k]&1)<<7-k for k in range(8)),sum((g[y+j][x+k]>>1)<<7-k for k in range(8))]) for j in range(8)) for x in range(0,W,8)] for y in range(0,len(g),8)]
    def pictures(s):
        """pictures with lettering: the title, the badges on the trainer card, Yellow's certificate"""
        ref=s.ref
        if s.game!='yellow':
            o=s.src.index(ref[0x10419:0x10a19]); s.put(o,b''.join(b''.join(r) for r in s.art('title1')),'title')
        else:
            for y,r in enumerate(s.art('title_yellow')):
                for x,t in enumerate(r): s.put(0xa4197+16*(16*y+x),t,'title')
            for t in(0x10,0x20,0x30): s.put(0xa4187+16*t,bytes(16),'title')
            b=s.art('bubble_yellow'); M=[[0x40+i for i in range(7)],[0x50+i for i in range(7)],[0x57+i for i in range(6)]]
            for r,m in zip(b,M):
                for t,i in zip(r,m): s.put(0xa4187+16*i,t,'title')
            r=s.art('certificate_yellow')[0]
            for x,t in enumerate(r): s.put(0xe93c3+16*(0x12+x),t,'certificate')
            s.put(0xe924b,bytes(range(0x12,0x1a))+b'\x11'*8,'certificate')
        o=s.src.index(bytes.fromhex('5076707172737475765 0'.replace(' ','')))+1
        s.put(o,(b'\x76\x7f'+s.shortref(s.menu('Pokémon Badges'))+b'\x7f\x76\x50').ljust(9,b'\x50'),'badges')
    def halltime(s):
        """The page of the Hall of Fame has no `ret` behind its last call: the original runs on into the
        letters of プレイじかん, which end with a C9 by chance.  A real `ret` goes in front of the words."""
        o=[x for x in s.lookfor('プレイじかん',0,None) if s.src[x-3]==0xcd and s.src[x-5]==0x0e]; assert len(o)==1; o=o[0]
        a=o&0x3fff|0x4000; base=o&~0x3fff; i=[k for k in range(base,o) if s.src[k:k+3]==bytes([0x11,a&255,a>>8])]; assert len(i)==1
        s.put(i[0]+1,bytes([a+1&255,a+1>>8]),'hall of fame'); s.put(o,b'\xc9','hall of fame'); s.menuat(o+1,s.jstr(o)[1]-o-1,'Play Time')
    def diploma(s):
        o=s.src.find(bytes.fromhex('70bce2b32ce2b37050'))
        if o>=0:                                  # Yellow has a picture there
            s.put(o,b'\x70'+s.ref2(s.menu('Certificate'),cU)+b'\x70\x50\0\0','diploma')
            t=s.src.index(bytes([o&255,(o>>8&0x3f)|0x40,0xce,0xc3])); s.put(t+2,b'\xcb','diploma'); assert s.src[t+18]==0xd7; s.put(t+18,b'\xd0','diploma')
    def dex(s):
        """entries of the encyclopedia: category, height, weight, text"""
        import apply_dex
        o={'red':0x4045e,'green':0x4045e,'blue':0x4045b,'yellow':0x4049d}[s.game]; at={}
        for r in json.load(open(PM('dex.json'))):
            for h in r['where'].get(s.game,[]): at[int(h,16)]=r
        seen=set(); n=0
        for i in range(190):
            p=0x40000-0x4000+s.w16(o+2*i)
            if p in seen: continue
            seen.add(p)
            if s.src[p:p+4]==b'\xe6\xe6\xe6\x50':            # the entry without a Pokémon
                q=p+7; ja,e=s.jstr(q); assert ja=='コメント　さくせいちゅう'; s.menuat(q,e-q,'This comment is~still being~written.'); continue
            if p not in at: s.log.append('dex: nothing for entry %d at %x: %s'%(i+1,p,s.src[p:p+12].hex())); continue
            c=at[p]; ja,e=s.jstr(p); num=s.src[e:e+3]; q=e+3; t=at.get(q)
            cat=s.squeeze(c['en']+' Pokémon',80); assert s.rowwidth(cat)<=80,(cat,s.rowwidth(cat))
            new=s.token('words',cat)+b'\x50'+num
            if t is None: assert s.src[q]==0x50 or i==0,(i,hex(q)); new+=b'\x50'; q2=q+1
            else:
                _,q2=s.jstr(q); L=s.wrap(A.names(t['en'],s.loc)); assert len(L)<=3,(t,L)
                new+=s.ref2(s.menu('/'.join(x.replace('/','÷') for x in L)),cU)+b'\x50'
            assert len(new)<=q2-p,(i,hex(p)); s.put(p,new+bytes(q2-p-len(new)),'dex'); s.free(p+len(new),q2-p-len(new)); n+=1
        s.log.append('%d encyclopedia entries'%n)
        a=s.find(0x10,0x4335,30); a=0x40000-0x4000+s.w16(a+4); s.heightat=a
        e=s.src.index(b'\x50',a)+1; s.menuat(a,e-a,'Height{6}???{8}m/Weight{6}???{8}kg')
    KEYS=['ABCDEFGHI','JKLMNOPQR','STUVWXYZ ','012345678','9.,\'"-?!&','()/:;♂♀é']
    def fontload(s):
        """the letters 80-e2 of the font are not loaded any more: their tiles belong to the text engine"""
        for m in re.finditer(rb'(?s)\x21(..)\x11\0\x88\x01\0\x04\x3e\x04\xc3|\x11(..)\x21\0\x88\x01\x80\x04\xc3',s.src[:0x4000]):
            o=m.start(); a=s.w16(o+1)+0x63*8
            s.put(o,bytes([s.src[o],a&255,a>>8,s.src[o+3],0x30,0x8e,1])+(b'\xe8\0' if m[1] else b'\x1d\4'),'font loading')
            s.log.append('font loading at %x'%o)
    def keyboards(s):
        up=s.KEYS; lo=[k.lower() if i<3 else k for i,k in enumerate(up)]
        for ja,k,label in(('80858a8f94999da2',up,'Lower Case'),('b1b6bbc0c5cacfd4',lo,'Upper Case')):
            o=s.src.index(bytes.fromhex(ja)); t=b''.join(enc.plain(x) for x in k)+b'\xf0'; assert len(t)==54 and s.src[o+53]==0xf0
            e=s.jstr(o+54)[1]; s.put(o,t,'keyboard'); s.put(o+54,s.shortref(s.menu(label))+b'\x50','label'); assert e==o+57,(e-o)
    def fieldmoves(s):
        o=s.lookfor('いあいぎリ',0x4000); o=[x for x in s.lookfor('いあいぎリ',0,None) if x<0x8000][0]
        st=o; out=b''
        for i in(0x0f,0x13,0,0x39,0x46,0x94,0x5b,0x64,0x87):
            ja,o=s.jstr(o); assert ja==(s.moves[i-1] if i else ''),(ja,i); out+=(s.nametoken('moves',i) if i else b'')+b'\x50'
        s.put(st,out+bytes(o-st-len(out)),'field moves'); s.free(st+len(out),o-st-len(out))
    def movetext(s):
        """"X used Y!": put together by code in five pieces, now one sentence for each kind of move"""
        d=s.src; o=d.index(bytes.fromhex('005a5008f0')); c=o+28 if s.gen==1 else re.compile(rb'(?s)\xfa..\xa7\x21..\xc0').search(d,o).start(); end=(o&~0x3fff)+(s.w16(c-2)&0x3fff); assert d[c-3]==0xcd
        num=d[c-5:c-3] if s.gen==1 else re.compile(rb'(?s)\xfa(..)\xfe\x03\x21').search(d,c)[1]
        i=d.index(bytes.fromhex('87c506004f09c12a666fc9'),c-1); tab=i+11; T5=[]
        for k in range(5):
            r=T.stream(d,(o&~0x3fff)+(s.w16(tab+2*k)&0x3fff),s.game)['ja'].replace('<DONE>','').strip('　'); T5.append(r)
        ram='<USER> %s {RAM}%s'; arg={'RAM':d[c:end][d[c:end].index(b'\x50\x01')+2:][:2].hex()}
        EN={'を　つかった!':'<USER> used {RAM}!','を　した!':'<USER> performed {RAM}!','した!':'<USER> performed {RAM}!','こうげき!':"<USER>'s {RAM} attack!",'!':"<USER>'s {RAM}!"}
        blobs=[s.stream_blob(EN[x],arg) for x in T5]+[s.stream_blob('<USER> ignored orders and used {RAM}!',arg)]
        flag=d[c:c+4]; assert flag[0]==0xfa and flag[3]==0xa7
        src='''
 ld a,[$%02x%02x]
 or a
 ld a,5
 jr nz,.k
 ld a,[$%02x%02x]
.k:
 push bc
 ld c,a
 add a,a
 add a,a
 add a,c
 ld c,a
 ld b,0
 ld hl,.t
 add hl,bc
 pop bc
 ret
.t:
'''%(flag[2],flag[1],num[1],num[0])
        src+=''.join(' db '+','.join('$%02x'%x for x in b'\0'+s.ref2(b,cT)+b'\x57')+'\n' for b in blobs)
        s.put(o,bytes([0,cNOP,0x50]),'move text'); a,_=asm.assemble(src,sig.adr(c),{}); assert len(a)<=end-c
        s.put(c,a+bytes(end-c-len(a)),'move text'); s.free(c+len(a),end-c-len(a))
        if s.loc: # "Wing Attack" and "Horn Attack" do not get another "attack"
            z=d.index(b'\0\x01\x0a\x0b\x11',end); e=d.index(b'\xff',z)
            for m in(0x11,0x1e): q=d.index(bytes([m]),z,e); s.put(q,b'\x01','move kind')
    def window(s,k,x0,y0,x1,y1,tx,ty):
        t=s.src.index(b'\x05\0\0\x0e\x11',0x7000)
        while s.src[t]!=k: t+=9; assert s.src[t]!=0xff,hex(k)
        s.put(t+1,bytes([x0,y0,x1,y1]),'window'); s.put(t+7,bytes([tx,ty]),'window')
    def yesno(s):
        return [m.start() for m in re.finditer(rb'(?s)\x04\x03\x00..\x04\x03\x00..\x04\x03\x00..\x06\x03',s.src)][0]
    # ---- bank 0 ----
    def home(s):
        ps=s.ps; f=s.src.index(bytes.fromhex('fee42804fee52009'),ps)      # the marks above kana
        store=s.src.index(bytes.fromhex('22cd'),f); nxt=store+4           # ld [hl+],a / call delay / inc de / jp loop
        assert s.src[nxt]==0x13
        # free: the kana code, the words written out in letters
        w=s.jz(0x54)[1]; w2=s.jz(0x55)[1]                                 # ポケモン ... up to <CONT>
        com=s.src.index(bytes([0xcd,ps&255,ps>>8,0x60,0x69,0xd1,0x13,0xc3]),w)   # shared by the player's name
        t0=s.jz(0x5d)[1]                                                 # トレーナー: first of the unused word codes
        eng=dict(s.defs,PSNEXT=nxt,ENGINEBANK=s.first)
        home=open(os.path.join(H,'home.asm')).read(); k=home.index('Fetch:'); hook,rest=home[:k],home[k:]
        code,L=asm.assemble(rest,com+11,eng); room=w2-(com+11); assert len(code)<=room,(len(code),room)
        s.put(com+11,code+bytes(room-len(code)),'home'); eng.update(L)
        c,L=asm.assemble('cp $60\njr c,Hook\ncp $80\njr c,%d\ncp $c1\njr nc,%d\n'%(store,store)+hook,f,eng); assert len(c)<=store-f,(len(c),store-f)
        s.put(f,c+bytes(store-f-len(c)),'kana code'); eng.update(L)
        s.log.append('home code: %d of %d and %d of %d bytes'%(len(code),room,len(c),store-f))
        s.defs.update({k:eng[k] for k in('Hook','Fetch','FarCmd','SetBank')}); L=eng
        for c in(0x54,0x5b,0x5c,0x5d,0x5e,0x56,0x59,0x5a):
            i,_=s.jz(c); s.put(i,bytes([L['Hook']&255,L['Hook']>>8]),'word code')
        return
    def bits(s):
        """two texts of one letter behind a name: name『 (words after a battle) and nameは (got experience points)"""
        for c,after,why,end in((0x72,s.words(':')+s.coder.text(' '),'name: words after a battle',0x4000),(0xca,b'','name got experience points',None)):
            i=[m.start() for m in re.finditer(rb'(?s)\x01..\x00'+bytes([c])+rb'\x50\x08',s.src[:end])]; assert len(i)==1; i=i[0]
            s.put(i,b'\0'+s.shortref(bytes([CMD['RAM']])+s.src[i+1:i+3]+after+b'\x50',cW)+b'\x50\0\x50',why)
        for rx,after in((rb'(?s)\x01..\x00\xe7\x57',s.coder.text('!')),(rb'(?s)\x01..\x00\x7f\x50\x08',b'')):       # Go! name! / name, that's enough!
            i=[m.start() for m in re.finditer(rx,s.src) if m.start()>0x20000]; assert len(i)==1,(rx,[hex(x) for x in i]); i=i[0]
            s.put(i,b'\0'+s.shortref(bytes([CMD['RAM']])+s.src[i+1:i+3]+after+b'\x50',cW)+(b'\x57\x50\x50' if after else b'\x50\0\x50'),'name sent out or called back')
    def patches(s):
        s.home(); s.numbers(); s.bits(); s.names(); s.credits(); s.diploma(); s.halltime(); s.pictures(); s.abilities(); s.menus(); s.dex(); s.fontload(); s.signs(); s.keyboards(); s.fieldmoves(); s.movetext()
        import layout
        s.defs.update({'t'+k:s.shortref(s.menu(v))[1] for k,v in dict(DYING='Dying',NUMB='Numb',FROZEN='Frozen',BURN='Burn',POISON='Poison',SLEEP='Sleep').items()}); s.defs['tTO']=s.shortref(s.coder.text(' to')+b'\x50')[1]
        L=layout.Layout(s,os.path.join(H,'gen1_layout.txt')); L.run(); L.finish(); s.log+=L.warn
        b=enc.font(s.fontsrc()); s.put(s.fonto,b,'font')
    def fontsrc(s):
        m=re.search(rb'(?s)\xf0\x40\xcb\x7f\x20.\x21(..)\x11\x00\x88\x01\x00\x04\x3e(.)',s.src[:0x4000]); a=m[1][0]|m[1][1]<<8
        s.fonto=m[2][0]*0x4000+a-0x4000; return s.src[s.fonto:s.fonto+1024]
