"""Red, Green, Blue, Yellow: addresses, tables, menus.  Addresses are those of Red (Rev 1); the same
code is looked up in the other versions."""
import os,re,json
import build,sig,enc,textlib as T,asm
from build import *
class Gen1(build.Build):
    first=0x20
    def setup(s):
        g=s.game; f=s.find
        s.cart=0x13                                   # MBC3 with battery: the ROM is larger than MBC1 allows here
        if g=='yellow': s.first=0x40
        ps=s.ps=f(0,0x405,40)
        a=s.adr
        s.defs=dict(PLACESTRING=ps,TEXTCMD=a(0,0x5f1,18),LETTERDELAY=a(0,0x390b,20),DELAYFRAMES=a(0,0x376f,7),SHOWTEXT=a(0,0x5eb,6),
          CLEARAREA=a(0,0x374,12),SCROLL1=a(0,0x5c9,20),PRINTNUM=a(0,0x3c7d,20),PRINTBCD=a(0,0x2fb2,14),
          ROW0=0xc4a5,ROW1=0xc4b9,ROW2=0xc4cd,ROW3=0xc4e1,ARROW=0xc4f2,hBANK=0xffb8,hTB=0xffe2,hFL=0xfff5 if g!='yellow' else 0xfff6,hTL=0xfff6,hLSL=0xfff7,hLSH=0xfffb)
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
        s.defs.update(xSTRINGS=3)
        s.extstr=['sANC']
        s.oldwords={0x54:'wPOKEMON',0x5b:'wPC',0x5c:'wTM',0x5d:'wTRAINER',0x5e:'wROCKET',0x56:'wDOTS'}
    def engine_extra(s): return ''
    def engine_strings(s):
        en=lambda t: s.words(t)+s.coder.text(' ')+bytes([4,s.defs['wENMON']&255,s.defs['wENMON']>>8,0x50])
        return dict(sA=s.coder.text('a ')+b'\x50',sAN=s.coder.text('an ')+b'\x50',sANC=b'\x50',sTHEENEMY=en('The enemy'),sTHEENEMY2=en('the enemy'),
          wPOKEMON='Pokémon',wPC='PC',wTM='Move Machine',wTRAINER='Trainer',wROCKET='Rocket Gang',wDOTS='......')
    def name_lists(s):
        N=NAMES; sp=[b for a,b in N['pokemon_localized' if s.loc else 'pokemon']]; mv=[b for a,b in N['moves_localized' if s.loc else 'moves']]
        return [['']+sp[:151]+[sp[-1]],['']+mv[:165]]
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
        c,L=asm.assemble('cp $60\njr nc,%d\n'%store+hook,f,eng); assert len(c)<=store-f,(len(c),store-f)
        s.put(f,c+bytes(store-f-len(c)),'kana code'); eng.update(L)
        s.log.append('home code: %d of %d and %d of %d bytes'%(len(code),room,len(c),store-f))
        s.defs.update({k:eng[k] for k in('Hook','Fetch','FarCmd','SetBank')}); L=eng
        for c in(0x54,0x5b,0x5c,0x5d,0x5e,0x56,0x59,0x5a):
            i,_=s.jz(c); s.put(i,bytes([L['Hook']&255,L['Hook']>>8]),'word code')
        return
    def patches(s):
        s.home()
        b=enc.font(s.fontsrc()); s.put(s.fonto,b,'font')
    def fontsrc(s):
        o=s.find(0,0x36b8,8); i=s.src.index(b'\x11\x00\x88',o); a=s.w16(i-2); s.fonto=4*0x4000+a-0x4000
        assert s.src[s.fonto:s.fonto+4]!=b''; return s.src[s.fonto:s.fonto+1024]
