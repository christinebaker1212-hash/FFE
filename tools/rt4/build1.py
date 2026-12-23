"""Build disc 1: python3 -I tools/rt4/build1.py SOURCE.bin OUT.bin"""
import os,sys,struct,hashlib
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import disc,pck,font,asm,patch1
SRC_SHA='56223104e92b6251f0e2f470bf22cbb8ba649481'
BLOB=0x80166ee0; BLOB_END=0x8016f400; EXE_END=0x80096900; ENTRY=0x80013eb4
EXE_LBA,PCK_LBA,DUMMY_LBA,DUMMY_SIZE=24,300,94155,27648000
OVL={'1':0x8016f400,'2':0x8016f400,'3':0x8016f400,'4':0x801a1800,'5':0x80183800,'6':0x80183800}
class Mod:
    def __init__(s,name,base,data,off=0): s.name=name; s.base=base; s.d=bytearray(data); s.off=off
    def o(s,a): return a-s.base+s.off
    def has(s,a): return s.base<=a<s.base+len(s.d)-s.off
    def get(s,a,n): return bytes(s.d[s.o(a):s.o(a)+n])
    def put(s,a,b): assert s.has(a) and s.has(a+len(b)-1),(s.name,hex(a)); s.d[s.o(a):s.o(a)+len(b)]=b
    def u32(s,a): return struct.unpack_from('<I',s.d,s.o(a))[0]
def reloc_hilo(m,lo,old,new):
    """repoint a lui/addiu (or lui/load) pair whose low half is at lo"""
    w=m.u32(lo); rs=w>>21&31; im=(old&0xffff); assert w&0xffff==im,(m.name,hex(lo))
    a=lo
    while True:
        a-=4; v=m.u32(a); assert a>lo-0xa0,(m.name,hex(lo))
        if v>>26==15 and v>>16&31==rs: break
    assert (v&0xffff)==((old+0x8000)>>16)&0xffff,(m.name,hex(lo),hex(v))
    m.put(a,struct.pack('<I',v&0xffff0000|((new+0x8000)>>16)&0xffff)); m.put(lo,struct.pack('<I',w&0xffff0000|new&0xffff))
def load(src):
    d=disc.Disc(src); assert hashlib.sha1(d.d).hexdigest()==SRC_SHA,'not the untouched Japanese disc 1'
    exe=Mod('exe',0x80010100,d.read(EXE_LBA,552960),0x800); tab=pck.table(bytes(exe.d))
    M={'exe':exe}
    for k,b in OVL.items(): s,z=tab[int(k)]; M[k]=Mod(k,b,d.read(PCK_LBA+s,z))
    return d,M,tab
def STUB(src,dst,n,entry):
    """copy the blob to its place, flush the instruction cache, start the game"""
    return '''
 lui a0,%d
 addiu a0,a0,%d
 lui a1,%d
 addiu a1,a1,%d
 li a2,%d
1: lw v0,0(a0)
 addiu a0,a0,4
 sw v0,0(a1)
 addiu a2,a2,-1
 bne a2,zero,1b
 addiu a1,a1,4
 li t1,0x44
 li t2,0xa0
 addiu sp,sp,-32
 sw ra,16(sp)
 jalr t2
 nop
 lw ra,16(sp)
 addiu sp,sp,32
 j 0x%x
 nop
'''%((src+0x8000)>>16,((src+0x8000)&0xffff)-0x8000,(dst+0x8000)>>16,((dst+0x8000)&0xffff)-0x8000,(n+3)//4,entry)
def title_met(d,tab):
    """left edge and advance of the 100 24x24 letters in each of the three title fonts (members 21-23)"""
    out=bytearray()
    for k in(21,22,23):
        s,z=tab[k]; t=d.read(PCK_LBA+s,z)[544:]
        for c in range(100):
            x0,y0=c%10*24,c//10*24
            ink=[x for x in range(24) if any(t[y*120+(x0+x)//2]>>4*((x0+x)&1)&15 for y in range(y0,y0+24))]
            out+=bytes([ink[0],min(24,ink[-1]-ink[0]+2)] if ink else [0,8])
    return bytes(out)
def main(src,out,strings=True):
    d,M,tab=load(src); extra=b''; asm.TITLE_MET=title_met(d,tab)
    cells,adv=font.build()
    if strings:
        import text1; extra=text1.apply(d,M,tab,asm.engine(BLOB,cells,adv)[1]['pool'])
    blob,sym=asm.engine(BLOB,cells,adv,extra)
    print('engine %d bytes, bss to %x, pool %d, free %d'%(len(blob),sym['_end'],len(extra),BLOB_END-sym['_end'])); assert sym['_end']<=BLOB_END
    if os.environ.get('RT4_SYM'): import json; json.dump(sym,open(os.environ['RT4_SYM'],'w'))
    changed=[]; orig={k:bytes(m.d) for k,m in M.items()}; ow=lambda k: (lambda a: struct.unpack_from('<I',orig[k],M[k].o(a))[0])
    for k,L in patch1.P.items():
        for a,b in asm.assemble([(x[0],x[1]) for x in L],sym) if L else []:
            M[k].put(a,b); changed.append((k,a,len(b)))
    for a in(0x801817e0,0x80181ea8,0x80182738,0x8018296c,0x801835cc): reloc_hilo(M['1'],a,0x8019e270,sym['name_codes'])
    CODE={'exe':(0x80013eb4,0x80065000)}
    for k,m in M.items():
        lo,hi=CODE.get(k,(m.base,m.base+(len(m.d)&~3)))
        b=asm.check_sites(ow(k),lo,(hi-lo)//4,[(a,n,[m.u32(a+i) for i in range(0,n,4)]) for q,a,n in changed if q==k]); assert not b,(k,b)
    # loader: the blob rides behind the executable, inside its bss, and is moved before the C runtime clears it
    stub=asm.assemble([(EXE_END,STUB(EXE_END+0x80,BLOB,len(blob),ENTRY))],{})[0][1]
    assert len(stub)<=0x80
    exe=M['exe']; exe.d+=stub.ljust(0x80,b'\0')+blob; exe.d+=bytes(-len(exe.d)%2048)
    struct.pack_into('<I',exe.d,0x10,EXE_END); struct.pack_into('<I',exe.d,0x1c,len(exe.d)-0x800)
    # every load respects the R3000 delay slot
    bad=[]
    B=lambda a: struct.unpack_from('<I',blob,a-BLOB)[0] if BLOB<=a<BLOB+len(blob)-3 else None
    bad+=[('engine',)+x for x in asm.check_load_delay(B,BLOB,sym['font_cells'])]
    G=lambda k:(lambda a: M[k].u32(a) if M[k].has(a) and M[k].has(a+3) else (B(a) if B(a) is not None else (exe.u32(a) if exe.has(a) and exe.has(a+3) else None)))
    bad+=[('stub',)+x for x in asm.check_load_delay(G('exe'),EXE_END,EXE_END+len(stub))]
    for k,a,n in changed: bad+=[(k,)+x for x in asm.check_load_delay(G(k),a-8,a+n)]
    assert not bad,[(x[0],hex(x[1]),hex(x[2]),x[3]) for x in bad]
    for k in OVL:
        s,z=tab[int(k)]; assert len(M[k].d)==z; d.write(PCK_LBA+s,bytes(M[k].d))
    if strings:
        import re,sample1,images1
        tt=re.search(r'term_text\[\]\[20\]=\{(.*?)\};',open(os.path.join(H,'engine.c')).read())[1]; terms={x:bytes((1,i+1)) for i,x in enumerate(re.findall('"(.*?)"',tt))}
        for k,f in images1.EDIT.items(): t,z=tab[k]; r=f(d.read(PCK_LBA+t,z)); assert len(r)==z; d.write(PCK_LBA+t,r)
        for c,k in sample1.CARDS.items(): s,z=tab[k]; r=sample1.card(c,d.read(PCK_LBA+s,z),terms); assert len(r)==z; d.write(PCK_LBA+s,r)
    n=len(exe.d)//2048; d.write(DUMMY_LBA,bytes(exe.d),sub=1)
    d.dirent('/SLPS_028.61;1',DUMMY_LBA,len(exe.d)); d.dirent('/DUMMY.;1',DUMMY_LBA+n,DUMMY_SIZE-n*2048)
    open(out,'wb').write(d.d); print(out,hashlib.sha1(d.d).hexdigest())
    return sym
if __name__=='__main__':
    main(sys.argv[1],sys.argv[2],'--no-text' not in sys.argv)
