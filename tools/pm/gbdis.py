"""SM83 (Game Boy CPU) disassembler.
  python3 tools/pm/gbdis.py ROM BANK:ADDR [LEN]      (hex; linear listing)
"""
import sys
R=['b','c','d','e','h','l','[hl]','a']; RP=['bc','de','hl','sp']; RP2=['bc','de','hl','af']
CC=['nz','z','nc','c']; ALU=['add','adc','sub','sbc','and','xor','or','cp']
ROT=['rlc','rrc','rl','rr','sla','sra','swap','srl']
def one(d,o,pc):
    """-> (length, text) for the instruction at d[o], CPU address pc"""
    b=d[o]; n8=d[o+1] if o+1<len(d) else 0; n16=n8|((d[o+2] if o+2<len(d) else 0)<<8)
    x,y,z=b>>6,(b>>3)&7,b&7
    if b==0xCB:
        c=n8; x,y,z=c>>6,(c>>3)&7,c&7
        return 2,(ROT[y]+' '+R[z]) if x==0 else '%s %d,%s'%(['','bit','res','set'][x],y,R[z])
    if x==0:
        if z==0:
            if y==0:return 1,'nop'
            if y==1:return 3,'ld [$%04x],sp'%n16
            if y==2:return 2,'stop'
            t=(pc+2+(n8^0x80)-0x80)&0xffff
            return 2,('jr $%04x'%t if y==3 else 'jr %s,$%04x'%(CC[y-4],t))
        if z==1:return (1,'add hl,'+RP[y>>1]) if y&1 else (3,'ld %s,$%04x'%(RP[y>>1],n16))
        if z==2:
            m=['[bc]','[de]','[hl+]','[hl-]'][y>>1]
            return 1,('ld a,'+m if y&1 else 'ld %s,a'%m)
        if z==3:return 1,('dec ' if y&1 else 'inc ')+RP[y>>1]
        if z==4:return 1,'inc '+R[y]
        if z==5:return 1,'dec '+R[y]
        if z==6:return 2,'ld %s,$%02x'%(R[y],n8)
        return 1,['rlca','rrca','rla','rra','daa','cpl','scf','ccf'][y]
    if x==1:return 1,('halt' if b==0x76 else 'ld %s,%s'%(R[y],R[z]))
    if x==2:return 1,'%s a,%s'%(ALU[y],R[z])
    if z==0:
        if y<4:return 1,'ret '+CC[y]
        return 2,['ldh [$ff%02x],a'%n8,'add sp,$%02x'%n8,'ldh a,[$ff%02x]'%n8,'ld hl,sp+$%02x'%n8][y-4]
    if z==1:
        if not y&1:return 1,'pop '+RP2[y>>1]
        return 1,['ret','reti','jp hl','ld sp,hl'][y>>1]
    if z==2:
        if y<4:return 3,'jp %s,$%04x'%(CC[y],n16)
        return [(1,'ldh [c],a'),(3,'ld [$%04x],a'%n16),(1,'ldh a,[c]'),(3,'ld a,[$%04x]'%n16)][y-4]
    if z==3:
        if y==0:return 3,'jp $%04x'%n16
        if y==6:return 1,'di'
        if y==7:return 1,'ei'
        return 1,'db $%02x'%b
    if z==4:return (3,'call %s,$%04x'%(CC[y],n16)) if y<4 else (1,'db $%02x'%b)
    if z==5:
        if not y&1:return 1,'push '+RP2[y>>1]
        return (3,'call $%04x'%n16) if y==1 else (1,'db $%02x'%b)
    if z==6:return 2,'%s a,$%02x'%(ALU[y],n8)
    return 1,'rst $%02x'%(y*8)
def listing(d,bank,addr,length):
    o=addr if addr<0x4000 else bank*0x4000+addr-0x4000
    end=o+length; out=[]
    while o<end:
        n,t=one(d,o,addr); out.append('%02x:%04x  %-9s %s'%(bank,addr,d[o:o+n].hex(),t)); o+=n; addr+=n
    return '\n'.join(out)
if __name__=='__main__':
    d=open(sys.argv[1],'rb').read()
    for a in sys.argv[2:]:
        p=a.split(':'); print(listing(d,int(p[0],16),int(p[1],16),int(p[2],16) if len(p)>2 else 0x80)); print()
