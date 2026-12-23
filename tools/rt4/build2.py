"""Build disc 2 (Character Tkool): python3 -I tools/rt4/build2.py SOURCE.bin OUT.bin"""
import os,sys,struct,hashlib,json
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import disc,build1,font,asm,strings
SRC_SHA='499ac1c2fdac7522fe5e88bd8da258fe4a312e9b'
EXE='/SLPS_028.62;1'; DUMMY='/DUMMY.DAT;1'
BASE=0x80010000; EXE_END=0x800af800; ENTRY=0x8001c7b4
BLOB=0x801f6f60            # end of the program's variables; the C library's heap (never used) moves up behind it
BLOB_END=0x801fb800        # leaves 18 KB of stack
def load(src):
    d=disc.Disc(src); assert hashlib.sha1(d.d).hexdigest()==SRC_SHA,'not the untouched Japanese disc 2'
    F={f[0]:(f[1],f[2]) for f in d.walk()}
    return d,build1.Mod('exe',BASE,d.read(*F[EXE]),0x800),F
def main(src,out,strs=True):
    import text1,patch2
    d,m,F=load(src); old=build1.Mod('exe',BASE,bytes(m.d),0x800)
    c,a=font.build(); c2,a2=font.build2(); data={'font_cells':c,'font_adv':bytes(a),'font2_cells':c2,'font2_adv':bytes(a2)}
    extra=text1.apply(d,{'disc2':m},None,asm.engine2(BLOB,data)[1]['pool']) if strs else b''
    blob,sym=asm.engine2(BLOB,data,extra)
    print('engine %d bytes, end %x, pool %d, free %d'%(len(blob),sym['_end'],len(extra),BLOB_END-sym['_end'])); assert sym['_end']<=BLOB_END
    for i in range(16): sym['rt2_blocks_%d'%i]=struct.unpack_from('<I',blob,sym['rt2_blocks']-BLOB+4*i)[0]
    P=list(patch2.P)
    hs=(sym['_end']+3)&~3; P.append((0x8001c804,'lui a0,%d\n addiu a0,a0,%d'%((hs+0x8000)>>16,((hs+0x8000)&0xffff)-0x8000)))
    ch=[]
    for a,b in asm.assemble(P,sym): m.put(a,b); ch.append((a,len(b)))
    if strs:
        T={int(r['id'],16):(strings.unshow(r['ja']).encode('cp932'),strings.unshow(r['en']).encode('cp932')) for r in text1.rows('disc2')}
        for a,b in patch2.columns(old,T)[0]: m.put(a,b); ch.append((a,4))
    code=lambda x: 0x8001c7b4<=x<0x80092000
    b=asm.check_sites(old.u32,0x8001c7b4,(0x80092000-0x8001c7b4)//4,[(a,n,[m.u32(a+i) for i in range(0,n,4)]) for a,n in ch if code(a)]); assert not b,b
    stub=asm.assemble([(EXE_END,build1.STUB(EXE_END+0x80,BLOB,len(blob),ENTRY))],{})[0][1]; assert len(stub)<=0x80
    assert len(m.d)==EXE_END-BASE+0x800; m.d+=stub.ljust(0x80,b'\0')+blob; m.d+=bytes(-len(m.d)%2048)
    struct.pack_into('<I',m.d,0x10,EXE_END); struct.pack_into('<I',m.d,0x1c,len(m.d)-0x800)
    B=lambda a: struct.unpack_from('<I',blob,a-BLOB)[0] if BLOB<=a<BLOB+len(blob)-3 else None
    G=lambda a: B(a) if B(a) is not None else m.u32(a) if m.has(a) and m.has(a+3) else None
    bad=asm.check_load_delay(G,BLOB,sym['font_cells'])+asm.check_load_delay(G,EXE_END,EXE_END+len(stub))
    for a,n in ch:
        if code(a): bad+=asm.check_load_delay(G,a-8,a+n)
    assert not bad,[tuple(map(hex,x)) for x in bad]
    if strs and '--no-images' not in sys.argv:
        import images2; images2.apply(d,m,F)
    lba,size=F[DUMMY]; n=len(m.d)//2048; d.write(lba,bytes(m.d),sub=1); d.dirent(EXE,lba,len(m.d)); d.dirent(DUMMY,lba+n,size-n*2048)
    open(out,'wb').write(d.d); print(out,hashlib.sha1(d.d).hexdigest())
    if os.environ.get('RT4_SYM'): json.dump(sym,open(os.environ['RT4_SYM'],'w'))
    return sym
if __name__=='__main__': main(sys.argv[1],sys.argv[2],'--no-text' not in sys.argv)
