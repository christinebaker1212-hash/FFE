"""refs(code, base, targets): lui/addiu(ori) pairs giving an address, plus lui+load/store; and data words"""
import struct
def refs(b, base, lo, hi):
    out=[]; n=len(b)//4; W=struct.unpack('<%dI'%n,b[:n*4]); reg={}
    for i,w in enumerate(W):
        op=w>>26; rs=w>>21&31; rt=w>>16&31; rd=w>>11&31; im=w&0xffff; s=im-0x10000 if im&0x8000 else im; pc=base+4*i
        if lo<=w<hi and w&0xf0000000==0x80000000: out.append((pc,'data',w,None))
        if op==0xF: reg[rt]=(im<<16,pc); continue
        if op in(9,13,0x20,0x21,0x23,0x24,0x25,0x28,0x29,0x2B) and rs in reg and i-(reg[rs][1]-base)//4<40:
            v=reg[rs][0]+(im if op==13 else s)
            if lo<=v<hi: out.append((pc,{9:'addiu',13:'ori'}.get(op,'mem%X'%op),v,reg[rs][1]))
        if op in(9,13,0x20,0x21,0x23,0x24,0x25,8,10,11,12,14): 
            if rt!=rs or True: reg.pop(rt,None)
        elif op==0 and (w&0x3f) not in(8,): reg.pop(rd,None)
        elif op==3: 
            for r in list(range(1,16))+[24,25]: pass
    return out
